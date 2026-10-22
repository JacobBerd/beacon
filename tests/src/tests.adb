with Ada.Text_IO;
with Beacon.Topic;

procedure Tests is

   Failures : Natural := 0;

   procedure Fail (Msg : String) is
   begin
      Ada.Text_IO.Put_Line ("FAIL: " & Msg);
      Failures := Failures + 1;
   end Fail;

   procedure Expect (Cond : Boolean; Msg : String) is
   begin
      if not Cond then
         Fail (Msg);
      end if;
   end Expect;

   ---------------------------------------------------------------------
   --  Sprint 2: happy-path send / receive
   --  Instantiations stay in the same scope as their Channel (Ada
   --  accessibility rules for 'Access).
   ---------------------------------------------------------------------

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
      Expect (Got, "temperature Receive should succeed");
      Expect (Msg.Celsius = 21.5,
              "temperature value should be 21.5");

      Sub.Receive (Msg, Got);
      Expect (not Got, "empty temperature Receive Success False");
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
      Expect (Got, "pressure Receive should succeed");
      Expect (Msg.Pascals = 101_325.0,
              "pressure value should be 101325");

      Sub.Receive (Msg, Got);
      Expect (not Got, "empty pressure Receive Success False");
   end Test_Pressure_Send_Receive;

   ---------------------------------------------------------------------
   --  Sprint 3: lifecycle
   ---------------------------------------------------------------------

   procedure Test_Lifecycle is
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
      Expect (not Pub.Is_Attached, "pub starts detached");
      Expect (not Sub.Is_Attached, "sub starts detached");

      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);
      Expect (Pub.Is_Attached, "pub attached after Attach");
      Expect (Sub.Is_Attached, "sub attached after Attach");

      Saw := False;
      begin
         Pub.Attach (Chan'Access);
      exception
         when Temp_Topic.Already_Attached =>
            Saw := True;
      end;
      Expect (Saw, "second Pub.Attach raises Already_Attached");

      Saw := False;
      begin
         Sub.Attach (Chan'Access);
      exception
         when Temp_Topic.Already_Attached =>
            Saw := True;
      end;
      Expect (Saw, "second Sub.Attach raises Already_Attached");

      Pub.Detach;
      Sub.Detach;
      Expect (not Pub.Is_Attached, "pub detached");
      Expect (not Sub.Is_Attached, "sub detached");

      Saw := False;
      begin
         Pub.Publish ((Celsius => 1.0));
      exception
         when Temp_Topic.Not_Attached =>
            Saw := True;
      end;
      Expect (Saw, "Publish after Detach raises Not_Attached");

      Saw := False;
      begin
         Sub.Receive (Msg, Got);
      exception
         when Temp_Topic.Not_Attached =>
            Saw := True;
      end;
      Expect (Saw, "Receive after Detach raises Not_Attached");

      --  Re-attach is allowed after Detach.
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);
      Pub.Publish ((Celsius => 9.0));
      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 9.0,
              "re-attach publish/receive works");
   end Test_Lifecycle;

   ---------------------------------------------------------------------
   --  Sprint 3: late-join sees channel backlog
   ---------------------------------------------------------------------

   procedure Test_Late_Join_Backlog is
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

      --  Publish with no subscriber attached yet.
      Pub.Publish ((Celsius => 1.0));
      Pub.Publish ((Celsius => 2.0));
      Pub.Publish ((Celsius => 3.0));
      Expect (Temp_Topic.Pending (Chan) = 3,
              "three messages pending before late Attach");

      Sub.Attach (Chan'Access);

      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 1.0,
              "late join gets oldest backlog first");
      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 2.0,
              "late join gets second backlog message");
      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 3.0,
              "late join gets third backlog message");
      Sub.Receive (Msg, Got);
      Expect (not Got, "backlog drained; empty Receive");
   end Test_Late_Join_Backlog;

   ---------------------------------------------------------------------
   --  Sprint 3: at-most-once + Queue_Full
   ---------------------------------------------------------------------

   procedure Test_At_Most_Once_And_Full is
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
      Expect (Saw, "fifth Publish raises Queue_Full");
      Expect (Temp_Topic.Pending (Chan) = 4,
              "capacity messages still pending after Queue_Full");

      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 10.0,
              "first Receive gets 10 once");
      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 20.0,
              "second Receive gets 20 once");
      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 30.0,
              "third Receive gets 30 once");
      Sub.Receive (Msg, Got);
      Expect (Got and then Msg.Celsius = 40.0,
              "fourth Receive gets 40 once");
      Sub.Receive (Msg, Got);
      Expect (not Got,
              "no redelivery after successful Receives");
   end Test_At_Most_Once_And_Full;

begin
   Test_Temperature_Send_Receive;
   Test_Pressure_Send_Receive;
   Test_Lifecycle;
   Test_Late_Join_Backlog;
   Test_At_Most_Once_And_Full;

   if Failures = 0 then
      Ada.Text_IO.Put_Line ("All tests passed.");
   else
      Ada.Text_IO.Put_Line
        ("FAILED:" & Natural'Image (Failures) & " assertion(s)");
      raise Program_Error with "test failures";
   end if;
end Tests;
