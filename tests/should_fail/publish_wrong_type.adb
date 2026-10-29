--  Publish a Pressure value into a Temperature topic — must not compile.

with Beacon.Topic;

procedure Publish_Wrong_Type is

   type Temperature is record
      Celsius : Float;
   end record;

   type Pressure is record
      Pascals : Float;
   end record;

   package Temp_Topic is new Beacon.Topic
     (Message_Type => Temperature);

   Chan : aliased Temp_Topic.Channel;
   Pub  : Temp_Topic.Publisher;
   Bad  : Pressure := (Pascals => 1.0);

begin
   Pub.Attach (Chan'Access);
   Pub.Publish (Bad);
end Publish_Wrong_Type;
