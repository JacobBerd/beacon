--  Type-mismatch compile-fail sample.
--  This file is NOT part of the normal tests build.
--  Mixing Temperature and Pressure topic types must not compile.
--
--  Verify from tests/:
--    alr exec -- gprbuild -P should_fail/should_fail.gpr
--  Expect a compile error (incompatible Channel / Subscriber types).

with Beacon.Topic;

procedure Mismatch is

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
   --  Pressure subscriber cannot attach to a Temperature channel.
   Sub.Attach (Temp_Chan'Access);
end Mismatch;
