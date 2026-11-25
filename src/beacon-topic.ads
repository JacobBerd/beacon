--  Beacon.Topic
--  ------------
--  A typed publish-subscribe topic. Each instantiation is tied to exactly
--  one message type, so a publisher and subscriber can only talk to each
--  other when they share that type. Mixing two instantiations is a
--  compile error, not a runtime surprise.
--
--  Delivery: at-most-once. Fan-out: each attached subscriber gets a copy.
--  Late join with zero subscribers: holding queue transfers into the first
--  Attach (docs/decisions.md). Block may head-of-line block the publisher.
--  Subscriber is limited controlled: leaving scope calls Detach (no type
--  erasure; unread messages count as Dropped). Queue storage is the
--  SPARK-proved Beacon.Ring.
--  Design writeup: docs/design.md.
--
--  Example:
--
--     type Temperature is record
--        Celsius : Float;
--     end record;
--
--     package Temp_Topic is new Beacon.Topic (Message_Type => Temperature);
--
--     Chan : aliased Temp_Topic.Channel;
--     Pub  : Temp_Topic.Publisher;
--     Sub  : Temp_Topic.Subscriber;
--     ...
--     Pub.Attach (Chan'Access);
--     Sub.Attach (Chan'Access);
--     Pub.Publish ((Celsius => 21.5));
--     Sub.Receive (Msg, Got_One);
--
with Ada.Finalization;
with Beacon.Ring;

generic
   type Message_Type is private;
   --  Any definite, non-limited type: records, enums, numbers, and so on.

   Capacity : Positive := 16;
   --  Bound on unread messages per subscriber queue (and holding).

   Max_Subscribers : Positive := 8;
   --  Upper bound on concurrent subscriber Attach.

   Policy : Overflow_Policy := Reject;
   --  How Publish behaves when a subscriber queue is full.

package Beacon.Topic is

   ---------------------------------------------------------------------
   --  Types
   ---------------------------------------------------------------------

   type Channel is limited private;
   --  The topic itself: the place messages travel through.
   --  Declare it "aliased" and make sure it lives at least as long as
   --  every publisher and subscriber attached to it.

   type Publisher is tagged limited private;
   --  Sends messages into one channel.

   type Subscriber is new Ada.Finalization.Limited_Controlled with private;
   --  Reads messages out of one channel. Finalize calls Detach when the
   --  object leaves scope (or a containing task ends).

   type Subscriber_Stats is record
      Delivered  : Natural := 0;
      Received   : Natural := 0;
      Dropped    : Natural := 0;
      High_Water : Natural := 0;
   end record;

   type Channel_Stats is record
      Published    : Natural  := 0;
      Rejected     : Natural  := 0;
      Blocked_Time : Duration := 0.0;
   end record;

   ---------------------------------------------------------------------
   --  Errors
   ---------------------------------------------------------------------

   Not_Attached : exception;
   --  Raised by Publish or Receive on an endpoint with no channel.

   Already_Attached : exception;
   --  Raised by Attach when the endpoint is still connected elsewhere.
   --  Call Detach first.

   Queue_Full : exception;
   --  Raised by Publish when Policy is Reject and a queue is full, or
   --  when the holding queue is full with no subscribers.

   ---------------------------------------------------------------------
   --  Publisher lifecycle and use
   ---------------------------------------------------------------------

   procedure Attach (P : in out Publisher; C : not null access Channel)
     with Post => Is_Attached (P);
   --  Connects P to C. Raises Already_Attached if P is connected.

   procedure Detach (P : in out Publisher)
     with Post => not Is_Attached (P);
   --  Safe to call on a publisher that is not attached. Never raises.

   function Is_Attached (P : Publisher) return Boolean;
   --  True while P is connected to a channel. Never raises.

   procedure Publish (P : in out Publisher; Msg : Message_Type);
   --  Copies Msg to every attached subscriber queue (Policy applies).
   --  With no subscribers, stores on the channel holding queue.
   --  Raises Not_Attached or Queue_Full.

   ---------------------------------------------------------------------
   --  Subscriber lifecycle and use
   ---------------------------------------------------------------------

   procedure Attach (S : in out Subscriber; C : not null access Channel)
     with Post => Is_Attached (S);
   --  Allocates a personal queue. If the holding backlog is non-empty,
   --  it is moved into this queue (first joiner). Raises
   --  Already_Attached if S is connected, or Constraint_Error when
   --  Max_Subscribers are already attached.

   procedure Detach (S : in out Subscriber)
     with Post => not Is_Attached (S);
   --  Closes the personal queue (unread messages count as Dropped),
   --  releases a publisher blocked on it, and frees the slot. Safe if
   --  detached. Never raises.

   function Is_Attached (S : Subscriber) return Boolean;
   --  True while S holds a queue on a channel. Never raises.

   procedure Receive
     (S       : in out Subscriber;
      Msg     : out Message_Type;
      Success : out Boolean);
   --  Takes the oldest waiting message from this subscriber's queue.
   --  Does not block. Success is False when empty. Raises Not_Attached.

   function Pending (C : Channel) return Natural;
   --  Holding length plus unread counts on all active subscriber queues.
   --  Never raises.

   function Subscriber_Count (C : Channel) return Natural;
   --  Number of subscribers currently attached to C
   --  (0 .. Max_Subscribers). Never raises.

   function Stats (Chan : Channel) return Channel_Stats;
   --  Snapshot of the channel counters. Never raises.

   function Stats (S : Subscriber) return Subscriber_Stats;
   --  Snapshot of this subscriber's queue counters. Zeros if S is not
   --  attached. Never raises.

private

   package Ring is new Beacon.Ring
     (Element_Type => Message_Type, Capacity => Capacity);
   --  Typed storage for each queue: Message_Type values, never bytes.

   subtype Slot_Id is Positive range 1 .. Max_Subscribers;
   type Slot_Flags is array (Slot_Id) of Boolean;

   protected type Bounded_Queue is
      entry Put_Wait (Msg : Message_Type);
      procedure Put_Drop_Oldest (Msg : Message_Type);
      procedure Put_Drop_Newest
        (Msg : Message_Type; Accepted : out Boolean);
      procedure Put_Reject
        (Msg : Message_Type; Accepted : out Boolean);
      procedure Get (Msg : out Message_Type; Ok : out Boolean);
      procedure Close;
      procedure Reset;
      function Length return Natural;
      function Get_Stats return Subscriber_Stats;
   private
      Buf        : Ring.Buffer;
      Closed     : Boolean := False;
      Delivered  : Natural := 0;
      Received   : Natural := 0;
      Dropped    : Natural := 0;
      High_Water : Natural := 0;
   end Bounded_Queue;

   type Queue_Array is array (Slot_Id) of Bounded_Queue;

   protected type Registry is
      procedure Register (Idx : out Natural; Ok : out Boolean);
      procedure Unregister (Idx : Slot_Id);
      function Subscriber_Count return Natural;
      function Is_Active (Idx : Slot_Id) return Boolean;
      procedure Snapshot
        (Active : out Slot_Flags; Count : out Natural);
   private
      Used  : Slot_Flags := (others => False);
      Alive : Natural    := 0;
   end Registry;

   protected type Channel_Counters is
      procedure Note_Published;
      procedure Note_Rejected;
      procedure Add_Blocked (D : Duration);
      function Get return Channel_Stats;
   private
      Data : Channel_Stats;
   end Channel_Counters;

   type Channel is limited record
      Holding : Bounded_Queue;
      Slots   : Queue_Array;
      Reg     : Registry;
      Counts  : Channel_Counters;
   end record;

   type Channel_Ref is access all Channel;

   type Publisher is tagged limited record
      Target : Channel_Ref := null;
   end record;

   type Subscriber is new Ada.Finalization.Limited_Controlled with record
      Source : Channel_Ref := null;
      Slot   : Natural     := 0;
   end record;

   overriding procedure Finalize (S : in out Subscriber);

end Beacon.Topic;
