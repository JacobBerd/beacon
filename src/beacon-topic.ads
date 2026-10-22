--  Beacon.Topic
--  ------------
--  A typed publish-subscribe topic. Each instantiation is tied to exactly
--  one message type, so a publisher and subscriber can only talk to each
--  other when they share that type. Mixing two instantiations is a
--  compile error, not a runtime surprise.
--
--  Status : Sprint 2–3 (in-process, no registry)
--  Delivery: at-most-once. Late Attach keeps the channel backlog;
--  Receive drains remaining FIFO messages (not a per-subscriber copy).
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
--  If Person 2 creates a second instantiation, say Pressure_Topic, then
--  Sub_From_Temp.Attach (Pressure_Chan'Access) will not compile, since
--  Temp_Topic.Subscriber and Pressure_Topic.Channel are unrelated types.
--
generic
   type Message_Type is private;
   --  Any definite, non-limited type: records, enums, numbers, and so on.

   Capacity : Positive := 16;
   --  How many unread messages a channel holds before Publish fails.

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

   type Subscriber is tagged limited private;
   --  Reads messages out of one channel.

   ---------------------------------------------------------------------
   --  Errors
   ---------------------------------------------------------------------

   Not_Attached : exception;
   --  Raised by Publish or Receive on an endpoint with no channel.

   Already_Attached : exception;
   --  Raised by Attach when the endpoint is still connected elsewhere.
   --  Call Detach first.

   Queue_Full : exception;
   --  Raised by Publish when the channel already holds Capacity messages.
   --  Interim back-pressure: return error (see docs/delivery-guarantee.md).

   ---------------------------------------------------------------------
   --  Publisher lifecycle and use
   ---------------------------------------------------------------------

   procedure Attach (P : in out Publisher; C : not null access Channel)
     with Post => Is_Attached (P);

   procedure Detach (P : in out Publisher)
     with Post => not Is_Attached (P);
   --  Safe to call on a publisher that is not attached.

   function Is_Attached (P : Publisher) return Boolean;

   procedure Publish (P : in out Publisher; Msg : Message_Type);
   --  Places a copy of Msg on the channel.
   --  Raises Not_Attached or Queue_Full.

   ---------------------------------------------------------------------
   --  Subscriber lifecycle and use
   ---------------------------------------------------------------------

   procedure Attach (S : in out Subscriber; C : not null access Channel)
     with Post => Is_Attached (S);
   --  Does not clear the channel queue. A late join may Receive any
   --  messages still pending (channel backlog).

   procedure Detach (S : in out Subscriber)
     with Post => not Is_Attached (S);
   --  Safe to call on a subscriber that is not attached.

   function Is_Attached (S : Subscriber) return Boolean;

   procedure Receive
     (S       : in out Subscriber;
      Msg     : out Message_Type;
      Success : out Boolean);
   --  Takes the oldest waiting message, if there is one.
   --  Does not block. Success is False when the channel is empty, and
   --  Msg should be ignored in that case. Raises Not_Attached.

   function Pending (C : Channel) return Natural;
   --  Number of unread messages. Mostly for tests and debugging.

private

   subtype Slot_Index is Positive range 1 .. Capacity;
   type Message_Array is array (Slot_Index) of Message_Type;

   --  Ring buffer wrapped in a protected type, so a publisher and a
   --  subscriber running in different tasks can share it safely.
   protected type Message_Queue is
      procedure Put (Msg : Message_Type; Ok : out Boolean);
      procedure Get (Msg : out Message_Type; Ok : out Boolean);
      function Count return Natural;
   private
      Items : Message_Array;
      Head  : Slot_Index := Slot_Index'First;
      Tail  : Slot_Index := Slot_Index'First;
      Size  : Natural    := 0;
   end Message_Queue;

   type Channel is limited record
      Queue : Message_Queue;
   end record;

   type Channel_Ref is access all Channel;

   type Publisher is tagged limited record
      Target : Channel_Ref := null;
   end record;

   type Subscriber is tagged limited record
      Source : Channel_Ref := null;
   end record;

end Beacon.Topic;
