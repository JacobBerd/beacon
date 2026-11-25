with Ada.Real_Time;

package body Beacon.Topic is

   use type Ada.Real_Time.Time;

   ---------------------------------------------------------------------
   --  Bounded_Queue
   ---------------------------------------------------------------------

   protected body Bounded_Queue is

      procedure Check_Invariant is
      begin
         pragma Assert (Ring.Length (Buf) <= Capacity);
         pragma Assert (High_Water <= Capacity);
         pragma Assert (if Closed then Ring.Is_Empty (Buf));
      end Check_Invariant;

      procedure Note_Enqueue is
      begin
         Delivered := Delivered + 1;
         if Ring.Length (Buf) > High_Water then
            High_Water := Ring.Length (Buf);
         end if;
         Check_Invariant;
      end Note_Enqueue;

      procedure Enqueue (Msg : Message_Type) is
      begin
         Ring.Push (Buf, Msg);
         Note_Enqueue;
      end Enqueue;

      entry Put_Wait (Msg : Message_Type)
        when not Ring.Is_Full (Buf) or else Closed
      is
      begin
         if Closed then
            return;
         end if;
         Enqueue (Msg);
      end Put_Wait;

      procedure Put_Drop_Oldest (Msg : Message_Type) is
      begin
         if Closed then
            Dropped := Dropped + 1;
            return;
         end if;
         declare
            Lost : Boolean;
         begin
            Ring.Push_Drop_Oldest (Buf, Msg, Lost);
            if Lost then
               Dropped := Dropped + 1;
            end if;
         end;
         Note_Enqueue;
      end Put_Drop_Oldest;

      procedure Put_Drop_Newest
        (Msg : Message_Type; Accepted : out Boolean)
      is
      begin
         if Closed then
            Accepted := False;
            Dropped := Dropped + 1;
            return;
         end if;
         if Ring.Is_Full (Buf) then
            Accepted := False;
            Dropped := Dropped + 1;
            return;
         end if;
         Enqueue (Msg);
         Accepted := True;
      end Put_Drop_Newest;

      procedure Put_Reject
        (Msg : Message_Type; Accepted : out Boolean)
      is
      begin
         if Closed or else Ring.Is_Full (Buf) then
            Accepted := False;
            return;
         end if;
         Enqueue (Msg);
         Accepted := True;
      end Put_Reject;

      procedure Get (Msg : out Message_Type; Ok : out Boolean) is
      begin
         if Ring.Is_Empty (Buf) then
            Ok := False;
            return;
         end if;
         Ring.Pop (Buf, Msg);
         Received := Received + 1;
         Ok := True;
         Check_Invariant;
      end Get;

      procedure Close is
      begin
         Dropped := Dropped + Ring.Length (Buf);
         Ring.Clear (Buf);
         Closed := True;
         Check_Invariant;
      end Close;

      procedure Reset is
      begin
         Ring.Clear (Buf);
         Closed := False;
         Delivered := 0;
         Received := 0;
         Dropped := 0;
         High_Water := 0;
      end Reset;

      function Length return Natural is
      begin
         return Ring.Length (Buf);
      end Length;

      function Get_Stats return Subscriber_Stats is
      begin
         return
           (Delivered  => Delivered,
            Received   => Received,
            Dropped    => Dropped,
            High_Water => High_Water);
      end Get_Stats;

   end Bounded_Queue;

   ---------------------------------------------------------------------
   --  Registry
   ---------------------------------------------------------------------

   protected body Registry is

      procedure Register (Idx : out Natural; Ok : out Boolean) is
      begin
         for I in Slot_Id loop
            if not Used (I) then
               Used (I) := True;
               Alive := Alive + 1;
               Idx := Natural (I);
               Ok := True;
               return;
            end if;
         end loop;
         Idx := 0;
         Ok := False;
      end Register;

      procedure Unregister (Idx : Slot_Id) is
      begin
         if Used (Idx) then
            Used (Idx) := False;
            Alive := Alive - 1;
         end if;
      end Unregister;

      function Subscriber_Count return Natural is
      begin
         return Alive;
      end Subscriber_Count;

      function Is_Active (Idx : Slot_Id) return Boolean is
      begin
         return Used (Idx);
      end Is_Active;

      procedure Snapshot
        (Active : out Slot_Flags; Count : out Natural)
      is
      begin
         Active := Used;
         Count := Alive;
      end Snapshot;

   end Registry;

   ---------------------------------------------------------------------
   --  Channel_Counters
   ---------------------------------------------------------------------

   protected body Channel_Counters is

      procedure Note_Published is
      begin
         Data.Published := Data.Published + 1;
      end Note_Published;

      procedure Note_Rejected is
      begin
         Data.Rejected := Data.Rejected + 1;
      end Note_Rejected;

      procedure Add_Blocked (D : Duration) is
      begin
         Data.Blocked_Time := Data.Blocked_Time + D;
      end Add_Blocked;

      function Get return Channel_Stats is
      begin
         return Data;
      end Get;

   end Channel_Counters;

   ---------------------------------------------------------------------
   --  Deliver one message to one slot under Policy
   ---------------------------------------------------------------------

   procedure Deliver_One
     (Q       : in out Bounded_Queue;
      Msg     : Message_Type;
      Accepted : out Boolean;
      Waited  : out Duration)
   is
      Start, Stop : Ada.Real_Time.Time;
      Ok          : Boolean;
   begin
      Waited := 0.0;
      case Policy is
         when Block =>
            Start := Ada.Real_Time.Clock;
            Q.Put_Wait (Msg);
            Stop := Ada.Real_Time.Clock;
            Waited := Ada.Real_Time.To_Duration (Stop - Start);
            Accepted := True;
         when Drop_Oldest =>
            Q.Put_Drop_Oldest (Msg);
            Accepted := True;
         when Drop_Newest =>
            Q.Put_Drop_Newest (Msg, Ok);
            Accepted := Ok;
         when Reject =>
            Q.Put_Reject (Msg, Ok);
            Accepted := Ok;
      end case;
   end Deliver_One;

   ---------------------------------------------------------------------
   --  Publisher
   ---------------------------------------------------------------------

   procedure Attach (P : in out Publisher; C : not null access Channel) is
   begin
      if P.Target /= null then
         raise Already_Attached;
      end if;
      P.Target := Channel_Ref (C);
   end Attach;

   procedure Detach (P : in out Publisher) is
   begin
      P.Target := null;
   end Detach;

   function Is_Attached (P : Publisher) return Boolean is
   begin
      return P.Target /= null;
   end Is_Attached;

   procedure Publish (P : in out Publisher; Msg : Message_Type) is
      Active   : Slot_Flags;
      N        : Natural;
      Accepted : Boolean;
      Waited   : Duration;
      Any_Fail : Boolean := False;
   begin
      if P.Target = null then
         raise Not_Attached;
      end if;

      P.Target.Reg.Snapshot (Active, N);

      if N = 0 then
         P.Target.Holding.Put_Reject (Msg, Accepted);
         if not Accepted then
            P.Target.Counts.Note_Rejected;
            raise Queue_Full;
         end if;
         P.Target.Counts.Note_Published;
         return;
      end if;

      for I in Slot_Id loop
         if Active (I) then
            Deliver_One
              (P.Target.Slots (I), Msg, Accepted, Waited);
            if Waited > 0.0 then
               P.Target.Counts.Add_Blocked (Waited);
            end if;
            if not Accepted then
               Any_Fail := True;
            end if;
         end if;
      end loop;

      P.Target.Counts.Note_Published;

      if Any_Fail and then Policy = Reject then
         P.Target.Counts.Note_Rejected;
         raise Queue_Full;
      end if;
   end Publish;

   ---------------------------------------------------------------------
   --  Subscriber
   ---------------------------------------------------------------------

   procedure Attach (S : in out Subscriber; C : not null access Channel) is
      Idx : Natural;
      Ok  : Boolean;
      Msg : Message_Type;
      Got : Boolean;
   begin
      if S.Source /= null then
         raise Already_Attached;
      end if;

      C.Reg.Register (Idx, Ok);
      if not Ok then
         raise Constraint_Error with "Max_Subscribers reached";
      end if;

      C.Slots (Slot_Id (Idx)).Reset;

      --  Move holding backlog into this subscriber's queue.
      loop
         C.Holding.Get (Msg, Got);
         exit when not Got;
         C.Slots (Slot_Id (Idx)).Put_Reject (Msg, Ok);
         if not Ok then
            --  Should not happen: same Capacity, empty target.
            exit;
         end if;
      end loop;

      S.Source := Channel_Ref (C);
      S.Slot := Idx;
   end Attach;

   procedure Detach (S : in out Subscriber) is
   begin
      if S.Source = null or else S.Slot = 0 then
         S.Source := null;
         S.Slot := 0;
         return;
      end if;

      S.Source.Slots (Slot_Id (S.Slot)).Close;
      S.Source.Reg.Unregister (Slot_Id (S.Slot));
      S.Source := null;
      S.Slot := 0;
   end Detach;

   overriding procedure Finalize (S : in out Subscriber) is
   begin
      Detach (S);
   end Finalize;

   function Is_Attached (S : Subscriber) return Boolean is
   begin
      return S.Source /= null and then S.Slot /= 0;
   end Is_Attached;

   procedure Receive
     (S       : in out Subscriber;
      Msg     : out Message_Type;
      Success : out Boolean)
   is
   begin
      if S.Source = null or else S.Slot = 0 then
         raise Not_Attached;
      end if;
      S.Source.Slots (Slot_Id (S.Slot)).Get (Msg, Success);
   end Receive;

   ---------------------------------------------------------------------
   --  Channel queries
   ---------------------------------------------------------------------

   function Pending (C : Channel) return Natural is
      Total : Natural := C.Holding.Length;
   begin
      for I in Slot_Id loop
         if C.Reg.Is_Active (I) then
            Total := Total + C.Slots (I).Length;
         end if;
      end loop;
      return Total;
   end Pending;

   function Subscriber_Count (C : Channel) return Natural is
   begin
      return C.Reg.Subscriber_Count;
   end Subscriber_Count;

   function Stats (Chan : Channel) return Channel_Stats is
   begin
      return Chan.Counts.Get;
   end Stats;

   function Stats (S : Subscriber) return Subscriber_Stats is
   begin
      if S.Source = null or else S.Slot = 0 then
         return (others => <>);
      end if;
      return S.Source.Slots (Slot_Id (S.Slot)).Get_Stats;
   end Stats;

end Beacon.Topic;
