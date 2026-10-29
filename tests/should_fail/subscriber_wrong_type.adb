--  Pressure subscriber on Temperature channel — must not compile.

with Beacon.Topic;

procedure Subscriber_Wrong_Type is

   type Temperature is record
      Celsius : Float;
   end record;

   type Pressure is record
      Pascals : Float;
   end record;

   package Temp_Topic is new Beacon.Topic
     (Message_Type => Temperature);

   package Press_Topic is new Beacon.Topic
     (Message_Type => Pressure);

   Temp_Chan : aliased Temp_Topic.Channel;
   Sub       : Press_Topic.Subscriber;

begin
   Sub.Attach (Temp_Chan'Access);
end Subscriber_Wrong_Type;
