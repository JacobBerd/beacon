with Beacon.Topic;
with Test_Support;

procedure Test_Lifecycle is

   procedure Test_Join_Leave is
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
      Test_Support.Check (not Pub.Is_Attached, "pub starts detached");
      Test_Support.Check (not Sub.Is_Attached, "sub starts detached");

      Test_Support.Check
        (Temp_Topic.Subscriber_Count (Chan) = 0,
         "no subscribers before Attach");

      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);
      Test_Support.Check (Pub.Is_Attached, "pub attached after Attach");
      Test_Support.Check (Sub.Is_Attached, "sub attached after Attach");
      Test_Support.Check
        (Temp_Topic.Subscriber_Count (Chan) = 1,
         "one subscriber after Attach");

      Saw := False;
      begin
         Pub.Attach (Chan'Access);
      exception
         when Temp_Topic.Already_Attached =>
            Saw := True;
      end;
      Test_Support.Check
        (Saw, "second Pub.Attach raises Already_Attached");

      Saw := False;
      begin
         Sub.Attach (Chan'Access);
      exception
         when Temp_Topic.Already_Attached =>
            Saw := True;
      end;
      Test_Support.Check
        (Saw, "second Sub.Attach raises Already_Attached");

      Pub.Detach;
      Sub.Detach;
      Test_Support.Check (not Pub.Is_Attached, "pub detached");
      Test_Support.Check (not Sub.Is_Attached, "sub detached");
      Test_Support.Check
        (Temp_Topic.Subscriber_Count (Chan) = 0,
         "no subscribers after Detach");

      Saw := False;
      begin
         Pub.Publish ((Celsius => 1.0));
      exception
         when Temp_Topic.Not_Attached =>
            Saw := True;
      end;
      Test_Support.Check
        (Saw, "Publish after Detach raises Not_Attached");

      Saw := False;
      begin
         Sub.Receive (Msg, Got);
      exception
         when Temp_Topic.Not_Attached =>
            Saw := True;
      end;
      Test_Support.Check
        (Saw, "Receive after Detach raises Not_Attached");

      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);
      Pub.Publish ((Celsius => 9.0));
      Sub.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.Celsius = 9.0,
         "re-attach publish/receive works");
   end Test_Join_Leave;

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

      Pub.Publish ((Celsius => 1.0));
      Pub.Publish ((Celsius => 2.0));
      Pub.Publish ((Celsius => 3.0));
      Test_Support.Check
        (Temp_Topic.Pending (Chan) = 3,
         "three messages pending before late Attach");

      Sub.Attach (Chan'Access);

      Sub.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.Celsius = 1.0,
         "late join gets oldest backlog first");
      Sub.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.Celsius = 2.0,
         "late join gets second backlog message");
      Sub.Receive (Msg, Got);
      Test_Support.Check
        (Got and then Msg.Celsius = 3.0,
         "late join gets third backlog message");
      Sub.Receive (Msg, Got);
      Test_Support.Check (not Got, "backlog drained; empty Receive");
   end Test_Late_Join_Backlog;

begin
   Test_Join_Leave;
   Test_Late_Join_Backlog;
end Test_Lifecycle;
