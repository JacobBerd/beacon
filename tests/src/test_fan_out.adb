with Beacon;
with Beacon.Topic;
with Test_Support;

procedure Test_Fan_Out is

   --  Correct: with N subscribers and M messages under Reject and
   --  enough capacity, every subscriber receives all M in order.

   type Sample is record
      N : Integer;
   end record;

   package Topic is new Beacon.Topic
     (Message_Type    => Sample,
      Capacity        => 32,
      Max_Subscribers => 4,
      Policy          => Beacon.Reject);

   Chan  : aliased Topic.Channel;
   Pub   : Topic.Publisher;
   Sub_1 : Topic.Subscriber;
   Sub_2 : Topic.Subscriber;
   Sub_3 : Topic.Subscriber;
   Msg   : Sample;
   Got   : Boolean;

begin
   Pub.Attach (Chan'Access);
   Sub_1.Attach (Chan'Access);
   Sub_2.Attach (Chan'Access);
   Sub_3.Attach (Chan'Access);

   for I in 1 .. 10 loop
      Pub.Publish ((N => I));
   end loop;

   for I in 1 .. 10 loop
      Sub_1.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.N = I, "fan-out sub1 order");
      Sub_2.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.N = I, "fan-out sub2 order");
      Sub_3.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.N = I, "fan-out sub3 order");
   end loop;

   Sub_1.Receive (Msg, Got);
   Test_Support.Check (not Got, "fan-out sub1 drained");
   Sub_2.Receive (Msg, Got);
   Test_Support.Check (not Got, "fan-out sub2 drained");
   Sub_3.Receive (Msg, Got);
   Test_Support.Check (not Got, "fan-out sub3 drained");
end Test_Fan_Out;
