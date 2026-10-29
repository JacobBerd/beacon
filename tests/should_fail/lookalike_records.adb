--  Two records with identical fields are still different types.

with Beacon.Topic;

procedure Lookalike_Records is

   type Temp_A is record
      Value : Float;
   end record;

   type Temp_B is record
      Value : Float;
   end record;

   package Topic_A is new Beacon.Topic (Message_Type => Temp_A);
   package Topic_B is new Beacon.Topic (Message_Type => Temp_B);

   Chan_A : aliased Topic_A.Channel;
   Sub_B  : Topic_B.Subscriber;

begin
   Sub_B.Attach (Chan_A'Access);
end Lookalike_Records;
