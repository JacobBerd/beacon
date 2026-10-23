with Beacon;
with Beacon.Topic;
with Test_Support;

procedure Test_Stats is

   type Sample is record
      N : Integer;
   end record;

   package Topic is new Beacon.Topic
     (Message_Type => Sample,
      Capacity     => 8,
      Policy       => Beacon.Reject);

   Chan : aliased Topic.Channel;
   Pub  : Topic.Publisher;
   Sub  : Topic.Subscriber;
   Msg  : Sample;
   Got  : Boolean;
   CS   : Topic.Channel_Stats;
   SS   : Topic.Subscriber_Stats;

begin
   Pub.Attach (Chan'Access);
   Sub.Attach (Chan'Access);

   for I in 1 .. 5 loop
      Pub.Publish ((N => I));
   end loop;

   CS := Topic.Stats (Chan);
   SS := Topic.Stats (Sub);
   Test_Support.Check (CS.Published = 5, "stats published 5");
   Test_Support.Check (SS.Delivered = 5, "stats delivered 5");
   Test_Support.Check (SS.Received = 0, "stats received 0 before");

   for I in 1 .. 5 loop
      Sub.Receive (Msg, Got);
      Test_Support.Check (Got and then Msg.N = I, "stats recv order");
   end loop;

   SS := Topic.Stats (Sub);
   Test_Support.Check (SS.Received = 5, "stats received 5");
   Test_Support.Check (SS.Dropped = 0, "stats dropped 0");
   Test_Support.Check (SS.High_Water >= 1, "stats high_water");
end Test_Stats;
