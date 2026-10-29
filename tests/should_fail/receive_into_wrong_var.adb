--  Receive into a Pressure variable from a Temperature subscriber.

with Beacon.Topic;

procedure Receive_Into_Wrong_Var is

   type Temperature is record
      Celsius : Float;
   end record;

   type Pressure is record
      Pascals : Float;
   end record;

   package Temp_Topic is new Beacon.Topic
     (Message_Type => Temperature);

   Chan : aliased Temp_Topic.Channel;
   Sub  : Temp_Topic.Subscriber;
   Msg  : Pressure;
   Got  : Boolean;

begin
   Sub.Attach (Chan'Access);
   Sub.Receive (Msg, Got);
end Receive_Into_Wrong_Var;
