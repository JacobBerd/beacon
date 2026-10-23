with Beacon;
with Beacon.Topic;
with Test_Support;

procedure Test_Type_Safety is

   procedure Test_Temperature_Send_Receive is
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
   begin
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);

      Pub.Publish ((Celsius => 21.5));
      Sub.Receive (Msg, Got);
      Test_Support.Check (Got, "temperature Receive should succeed");
      Test_Support.Check
        (Msg.Celsius = 21.5, "temperature value should be 21.5");

      Sub.Receive (Msg, Got);
      Test_Support.Check
        (not Got, "empty temperature Receive Success False");
   end Test_Temperature_Send_Receive;

   procedure Test_Pressure_Send_Receive is
      type Pressure is record
         Pascals : Float;
      end record;

      package Press_Topic is new Beacon.Topic
        (Message_Type => Pressure,
         Capacity     => 4);

      Chan : aliased Press_Topic.Channel;
      Pub  : Press_Topic.Publisher;
      Sub  : Press_Topic.Subscriber;
      Msg  : Pressure;
      Got  : Boolean;
   begin
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);

      Pub.Publish ((Pascals => 101_325.0));
      Sub.Receive (Msg, Got);
      Test_Support.Check (Got, "pressure Receive should succeed");
      Test_Support.Check
        (Msg.Pascals = 101_325.0, "pressure value should be 101325");

      Sub.Receive (Msg, Got);
      Test_Support.Check
        (not Got, "empty pressure Receive Success False");
   end Test_Pressure_Send_Receive;

   procedure Test_Four_Policy_Smoke is
      type Sample is record
         N : Integer;
      end record;

      package Block_Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => 4,
         Policy       => Beacon.Block);

      package Drop_Old_Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => 4,
         Policy       => Beacon.Drop_Oldest);

      package Drop_New_Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => 4,
         Policy       => Beacon.Drop_Newest);

      package Reject_Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => 4,
         Policy       => Beacon.Reject);

      Chan_B : aliased Block_Topic.Channel;
      Pub_B  : Block_Topic.Publisher;
      Sub_B  : Block_Topic.Subscriber;

      Chan_O : aliased Drop_Old_Topic.Channel;
      Pub_O  : Drop_Old_Topic.Publisher;
      Sub_O  : Drop_Old_Topic.Subscriber;

      Chan_N : aliased Drop_New_Topic.Channel;
      Pub_N  : Drop_New_Topic.Publisher;
      Sub_N  : Drop_New_Topic.Subscriber;

      Chan_R : aliased Reject_Topic.Channel;
      Pub_R  : Reject_Topic.Publisher;
      Sub_R  : Reject_Topic.Subscriber;
   begin
      Pub_B.Attach (Chan_B'Access);
      Sub_B.Attach (Chan_B'Access);
      Test_Support.Check
        (Pub_B.Is_Attached and then Sub_B.Is_Attached,
         "Block policy attach");

      Pub_O.Attach (Chan_O'Access);
      Sub_O.Attach (Chan_O'Access);
      Test_Support.Check
        (Pub_O.Is_Attached and then Sub_O.Is_Attached,
         "Drop_Oldest policy attach");

      Pub_N.Attach (Chan_N'Access);
      Sub_N.Attach (Chan_N'Access);
      Test_Support.Check
        (Pub_N.Is_Attached and then Sub_N.Is_Attached,
         "Drop_Newest policy attach");

      Pub_R.Attach (Chan_R'Access);
      Sub_R.Attach (Chan_R'Access);
      Test_Support.Check
        (Pub_R.Is_Attached and then Sub_R.Is_Attached,
         "Reject policy attach");
   end Test_Four_Policy_Smoke;

begin
   Test_Temperature_Send_Receive;
   Test_Pressure_Send_Receive;
   Test_Four_Policy_Smoke;
end Test_Type_Safety;
