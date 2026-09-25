package body Beacon.Topic is

   --  Moves a ring buffer position forward, wrapping to the start.
   function Next (I : Slot_Index) return Slot_Index is
     (if I = Slot_Index'Last then Slot_Index'First else I + 1);

   ---------------------------------------------------------------------
   --  Message_Queue
   ---------------------------------------------------------------------

   protected body Message_Queue is

      procedure Put (Msg : Message_Type; Ok : out Boolean) is
      begin
         if Size = Capacity then
            Ok := False;
            return;
         end if;

         Items (Tail) := Msg;
         Tail := Next (Tail);
         Size := Size + 1;
         Ok := True;
      end Put;

      procedure Get (Msg : out Message_Type; Ok : out Boolean) is
      begin
         if Size = 0 then
            Ok := False;
            return;
         end if;

         Msg := Items (Head);
         Head := Next (Head);
         Size := Size - 1;
         Ok := True;
      end Get;

      function Count return Natural is
      begin
         return Size;
      end Count;

   end Message_Queue;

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
      Ok : Boolean;
   begin
      if P.Target = null then
         raise Not_Attached;
      end if;

      P.Target.Queue.Put (Msg, Ok);

      if not Ok then
         raise Queue_Full;
      end if;
   end Publish;

   ---------------------------------------------------------------------
   --  Subscriber
   ---------------------------------------------------------------------

   procedure Attach (S : in out Subscriber; C : not null access Channel) is
   begin
      if S.Source /= null then
         raise Already_Attached;
      end if;
      S.Source := Channel_Ref (C);
   end Attach;

   procedure Detach (S : in out Subscriber) is
   begin
      S.Source := null;
   end Detach;

   function Is_Attached (S : Subscriber) return Boolean is
   begin
      return S.Source /= null;
   end Is_Attached;

   procedure Receive
     (S       : in out Subscriber;
      Msg     : out Message_Type;
      Success : out Boolean)
   is
   begin
      if S.Source = null then
         raise Not_Attached;
      end if;

      S.Source.Queue.Get (Msg, Success);
   end Receive;

   ---------------------------------------------------------------------
   --  Channel
   ---------------------------------------------------------------------

   function Pending (C : Channel) return Natural is
   begin
      return C.Queue.Count;
   end Pending;

end Beacon.Topic;
