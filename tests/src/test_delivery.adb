with Beacon.Topic;
with Test_Support;

procedure Test_Delivery is

   type Temperature is record
      Celsius : Float;
   end record;

   package Temp_Topic is new Beacon.Topic
     (Message_Type => Temperature,
      Capacity     => 4);

   Chan : aliased Temp_Topic.Channel;
   Pub  : Temp_Topic.Publisher;
   Sub  : Temp_Topic.Subscriber;
   Msg  : Temperature;
   Got  : Boolean;
   Saw  : Boolean;

begin
   Pub.Attach (Chan'Access);
   Sub.Attach (Chan'Access);

   Pub.Publish ((Celsius => 10.0));
   Pub.Publish ((Celsius => 20.0));
   Pub.Publish ((Celsius => 30.0));
   Pub.Publish ((Celsius => 40.0));

   Saw := False;
   begin
      Pub.Publish ((Celsius => 50.0));
   exception
      when Temp_Topic.Queue_Full =>
         Saw := True;
   end;
   Test_Support.Check (Saw, "fifth Publish raises Queue_Full");
   Test_Support.Check
     (Temp_Topic.Pending (Chan) = 4,
      "capacity messages still pending after Queue_Full");

   Sub.Receive (Msg, Got);
   Test_Support.Check
     (Got and then Msg.Celsius = 10.0, "first Receive gets 10 once");
   Sub.Receive (Msg, Got);
   Test_Support.Check
     (Got and then Msg.Celsius = 20.0, "second Receive gets 20 once");
   Sub.Receive (Msg, Got);
   Test_Support.Check
     (Got and then Msg.Celsius = 30.0, "third Receive gets 30 once");
   Sub.Receive (Msg, Got);
   Test_Support.Check
     (Got and then Msg.Celsius = 40.0, "fourth Receive gets 40 once");
   Sub.Receive (Msg, Got);
   Test_Support.Check
     (not Got, "no redelivery after successful Receives");
end Test_Delivery;
