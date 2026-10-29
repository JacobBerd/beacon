with Beacon;
with Beacon.Topic;
with Test_Support;

procedure Test_Auto_Detach is

   type Sample is record
      N : Integer;
   end record;

begin
   --  Scope end detaches; remaining subscriber still receives.
   declare
      package Topic is new Beacon.Topic
        (Message_Type    => Sample,
         Capacity        => 8,
         Max_Subscribers => 4,
         Policy          => Beacon.Reject);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
      Keep : Topic.Subscriber;
      Msg  : Sample;
      Got  : Boolean;
   begin
      Pub.Attach (Chan'Access);
      Keep.Attach (Chan'Access);

      declare
         Temp : Topic.Subscriber;
      begin
         Temp.Attach (Chan'Access);
         Pub.Publish ((N => 1));
         Test_Support.Check
           (Topic.Pending (Chan) = 2,
            "auto-detach both queues have msg");
      end;

      Pub.Publish ((N => 2));
      Keep.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.N = 1, "auto-detach keep got first");
      Keep.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.N = 2, "auto-detach keep got second");
   end;

   --  Block: full subscriber leaves scope; publisher must not hang.
   declare
      package Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => 2,
         Policy       => Beacon.Block);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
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
         Pub.Publish ((N => 10));
         Pub.Publish ((N => 20));
         Pub.Publish ((N => 30));
         Done := True;
         Sync.Set_Done;
      end Producer;
   begin
      Pub.Attach (Chan'Access);
      declare
         Temp : Topic.Subscriber;
      begin
         Temp.Attach (Chan'Access);
         Sync.Go;
         delay 0.05;
      end;
      Sync.Wait_Done;
      Test_Support.Check (Done, "auto-detach unblocks Block publisher");
   end;
end Test_Auto_Detach;
