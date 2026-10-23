with Beacon;
with Beacon.Topic;
with Test_Support;

procedure Test_Slow_Consumer is

   type Sample is record
      N : Integer;
   end record;

   M : constant := 20;
   C : constant := 4;

begin
   declare
      package Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => C,
         Policy       => Beacon.Block);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
      Sub  : Topic.Subscriber;

      protected Sync is
         procedure Set_Ready;
         entry Wait_Ready;
         procedure Note_P_Done;
         procedure Note_C_Done;
         entry Wait_All_Done;
      private
         Ready          : Boolean := False;
         P_Done, C_Done : Boolean := False;
      end Sync;

      protected body Sync is
         procedure Set_Ready is
         begin
            Ready := True;
         end Set_Ready;

         entry Wait_Ready when Ready is
         begin
            null;
         end Wait_Ready;

         procedure Note_P_Done is
         begin
            P_Done := True;
         end Note_P_Done;

         procedure Note_C_Done is
         begin
            C_Done := True;
         end Note_C_Done;

         entry Wait_All_Done when P_Done and C_Done is
         begin
            null;
         end Wait_All_Done;
      end Sync;

      task Producer;
      task body Producer is
      begin
         Sync.Wait_Ready;
         for I in 1 .. M loop
            Pub.Publish ((N => I));
         end loop;
         Sync.Note_P_Done;
      end Producer;

      task Consumer;
      task body Consumer is
         Msg  : Sample;
         Got  : Boolean;
         Last : Integer := 0;
      begin
         Sync.Wait_Ready;
         for I in 1 .. M loop
            loop
               Sub.Receive (Msg, Got);
               exit when Got;
               delay 0.005;
            end loop;
            Test_Support.Check
              (Msg.N = Last + 1, "Block receive order");
            Last := Msg.N;
            delay 0.02;
         end loop;
         Sync.Note_C_Done;
      end Consumer;
   begin
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);
      Sync.Set_Ready;
      Sync.Wait_All_Done;
      Test_Support.Check
        (Topic.Stats (Sub).Received = M, "Block received all");
      Test_Support.Check
        (Topic.Stats (Sub).Dropped = 0, "Block dropped none");
      Test_Support.Check
        (Topic.Stats (Chan).Blocked_Time > 0.0,
         "Block blocked_time > 0");
   end;

   declare
      package Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => C,
         Policy       => Beacon.Drop_Oldest);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
      Sub  : Topic.Subscriber;
      Msg  : Sample;
      Got  : Boolean;
      SS   : Topic.Subscriber_Stats;
   begin
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);

      for I in 1 .. M loop
         Pub.Publish ((N => I));
      end loop;

      SS := Topic.Stats (Sub);
      Test_Support.Check
        (SS.Dropped = M - C, "Drop_Oldest dropped count");

      for Expect in M - C + 1 .. M loop
         Sub.Receive (Msg, Got);
         Test_Support.Check
           (Got and then Msg.N = Expect, "Drop_Oldest newest kept");
      end loop;
      Sub.Receive (Msg, Got);
      Test_Support.Check (not Got, "Drop_Oldest drained");
   end;

   declare
      package Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => C,
         Policy       => Beacon.Drop_Newest);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
      Sub  : Topic.Subscriber;
      Msg  : Sample;
      Got  : Boolean;
      SS   : Topic.Subscriber_Stats;
   begin
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);

      for I in 1 .. M loop
         Pub.Publish ((N => I));
      end loop;

      SS := Topic.Stats (Sub);
      Test_Support.Check
        (SS.Dropped = M - C, "Drop_Newest dropped count");

      for Expect in 1 .. C loop
         Sub.Receive (Msg, Got);
         Test_Support.Check
           (Got and then Msg.N = Expect, "Drop_Newest first kept");
      end loop;
      Sub.Receive (Msg, Got);
      Test_Support.Check (not Got, "Drop_Newest drained");
   end;

   declare
      package Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => C,
         Policy       => Beacon.Reject);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
      Sub  : Topic.Subscriber;
      Saw  : Boolean := False;
      CS   : Topic.Channel_Stats;
   begin
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);

      for I in 1 .. C loop
         Pub.Publish ((N => I));
      end loop;

      begin
         Pub.Publish ((N => C + 1));
      exception
         when Topic.Queue_Full =>
            Saw := True;
      end;
      Test_Support.Check (Saw, "Reject raises Queue_Full");
      CS := Topic.Stats (Chan);
      Test_Support.Check (CS.Rejected >= 1, "Reject rejected count");
   end;
end Test_Slow_Consumer;
