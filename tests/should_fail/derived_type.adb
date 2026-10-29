--  type Celsius is new Float is not the same as Float for topics.

with Beacon.Topic;

procedure Derived_Type is

   type Celsius is new Float;

   package Float_Topic is new Beacon.Topic (Message_Type => Float);
   package Cels_Topic is new Beacon.Topic (Message_Type => Celsius);

   Chan : aliased Float_Topic.Channel;
   Sub  : Cels_Topic.Subscriber;

begin
   Sub.Attach (Chan'Access);
end Derived_Type;
