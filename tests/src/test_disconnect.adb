with Beacon;
with Beacon.Topic;
with Test_Support;

procedure Test_Disconnect is

   type Sample is record
      N : Integer;
   end record;

begin
   --  Mid-delivery Detach: other subscriber loses nothing.
   declare
      package Topic is new Beacon.Topic
        (Message_Type    => Sample,
         Capacity        => 32,
         Max_Subscribers => 4,
         Policy          => Beacon.Reject);

      Chan  : aliased Topic.Channel;
      Pub   : Topic.Publisher;
      Stay  : Topic.Subscriber;
      Leave : Topic.Subscriber;
      Msg   : Sample;
      Got   : Boolean;
      Saw   : Boolean := False;
   begin
      Pub.Attach (Chan'Access);
      Stay.Attach (Chan'Access);
      Leave.Attach (Chan'Access);

      for I in 1 .. 5 loop
         Pub.Publish ((N => I));
      end loop;
      Leave.Detach;

      begin
         for I in 6 .. 10 loop
            Pub.Publish ((N => I));
         end loop;
      exception
         when others =>
            Saw := True;
      end;
      Test_Support.Check (not Saw, "disconnect mid: pub no exception");

      for I in 1 .. 10 loop
         Stay.Receive (Msg, Got);
         Test_Support.Check
           (Got and then Msg.N = I, "disconnect mid: stay order");
      end loop;
   end;

   --  Block: Detach releases a publisher stuck on Put_Wait.
   declare
      package Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => 2,
         Policy       => Beacon.Block);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
      Slow : Topic.Subscriber;
      Done : Boolean := False;

      protected Sync is
         procedure Go;
         entry Wait_Go;
         procedure Set_Done;
         entry Wait_Done;
      private
         Started : Boolean := False;
         Flag    : Boolean := False;
      end Sync;

      protected body Sync is
         procedure Go is
         begin
            Started := True;
         end Go;

         entry Wait_Go when Started is
         begin
            null;
         end Wait_Go;

         procedure Set_Done is
         begin
            Flag := True;
         end Set_Done;

         entry Wait_Done when Flag is
         begin
            null;
         end Wait_Done;
      end Sync;

      task Producer;
      task body Producer is
      begin
         Sync.Wait_Go;
         Pub.Publish ((N => 1));
         Pub.Publish ((N => 2));
         Pub.Publish ((N => 3));
         Done := True;
         Sync.Set_Done;
      end Producer;
   begin
      Pub.Attach (Chan'Access);
      Slow.Attach (Chan'Access);
      Sync.Go;
      delay 0.05;
      Slow.Detach;
      Sync.Wait_Done;
      Test_Support.Check (Done, "disconnect Block: publisher released");
      Test_Support.Check
        (Topic.Stats (Chan).Blocked_Time >= 0.0,
         "disconnect Block: stats readable");
   end;
end Test_Disconnect;
