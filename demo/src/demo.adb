--  Beacon demo: three typed sensor topics, a fast dashboard, and a slow
--  logger that disconnects halfway. Everything is an Ada task in one
--  process. Runs for a fixed time and needs no input.
--
--  The exit status is non-zero if an alarm was lost or the dashboard
--  stopped receiving after the logger left. Script: docs/demo-script.md.

with Ada.Command_Line;
with Ada.Real_Time;
with Ada.Text_IO;
with Beacon;
with Beacon.Topic;

procedure Demo is

   use Ada.Real_Time;
   use Ada.Text_IO;

   Run_Seconds   : constant := 10;
   Leave_Seconds : constant := 5;
   Alarm_Burst   : constant := 6;

   type Temperature is record
      Celsius : Float;
   end record;

   type Pressure is record
      Kilopascals : Float;
   end record;

   type Severity is (Info, Warning, Critical);

   type Alarm is record
      Code  : Positive;
      Level : Severity;
   end record;

   --  Only the latest reading matters: drop the oldest when full.
   package Temp_Topic is new Beacon.Topic
     (Message_Type => Temperature,
      Capacity     => 8,
      Policy       => Beacon.Drop_Oldest);

   --  The sensor is told (Queue_Full) when a reading did not fit.
   package Press_Topic is new Beacon.Topic
     (Message_Type => Pressure,
      Capacity     => 8,
      Policy       => Beacon.Reject);

   --  No alarm may be lost: the sensor waits for room.
   package Alarm_Topic is new Beacon.Topic
     (Message_Type => Alarm,
      Capacity     => 4,
      Policy       => Beacon.Block);

   Temp_Chan  : aliased Temp_Topic.Channel;
   Press_Chan : aliased Press_Topic.Channel;
   Alarm_Chan : aliased Alarm_Topic.Channel;

   Start    : constant Time := Clock + Milliseconds (300);
   Stop_At  : constant Time := Start + Seconds (Run_Seconds);
   Leave_At : constant Time := Start + Seconds (Leave_Seconds);

   type Reader is (Dashboard, Logger);
   type Topic_Name is (Temp, Press, Alarms);
   type Count_Table is array (Reader, Topic_Name) of Natural;

   --  Counters the reader tasks report, so the main task can print them.
   protected Board is
      procedure Subscriber_Ready;
      entry Wait_Ready;
      procedure Got (R : Reader; T : Topic_Name);
      procedure Set_Last_Temp (C : Float);
      procedure Set_Logger_Lost (N : Natural);
      procedure Logger_Left (Left : Natural);
      procedure Sensor_Done;
      procedure Task_Failed;
      function Count (R : Reader; T : Topic_Name) return Natural;
      function Last_Temp return Float;
      function Logger_Lost return Natural;
      function Logger_Gone return Boolean;
      function Logger_Unread return Natural;
      function Dash_Temp_At_Leave return Natural;
      function Sensors_Finished return Boolean;
      function Any_Failed return Boolean;
   private
      Ready      : Natural     := 0;
      Counts     : Count_Table := (others => (others => 0));
      Temp_Now   : Float       := 0.0;
      Lost       : Natural     := 0;
      Gone       : Boolean     := False;
      Unread     : Natural     := 0;
      Dash_Leave : Natural     := 0;
      Done       : Natural     := 0;
      Failed     : Boolean     := False;
   end Board;

   protected body Board is

      procedure Subscriber_Ready is
      begin
         Ready := Ready + 1;
      end Subscriber_Ready;

      entry Wait_Ready when Ready = 2 is
      begin
         null;
      end Wait_Ready;

      procedure Got (R : Reader; T : Topic_Name) is
      begin
         Counts (R, T) := Counts (R, T) + 1;
      end Got;

      procedure Set_Last_Temp (C : Float) is
      begin
         Temp_Now := C;
      end Set_Last_Temp;

      procedure Set_Logger_Lost (N : Natural) is
      begin
         Lost := N;
      end Set_Logger_Lost;

      procedure Logger_Left (Left : Natural) is
      begin
         Unread := Left;
         Gone := True;
         Dash_Leave := Counts (Dashboard, Temp);
      end Logger_Left;

      procedure Sensor_Done is
      begin
         Done := Done + 1;
      end Sensor_Done;

      procedure Task_Failed is
      begin
         Failed := True;
      end Task_Failed;

      function Count (R : Reader; T : Topic_Name) return Natural is
        (Counts (R, T));
      function Last_Temp return Float is (Temp_Now);
      function Logger_Lost return Natural is (Lost);
      function Logger_Gone return Boolean is (Gone);
      function Logger_Unread return Natural is (Unread);
      function Dash_Temp_At_Leave return Natural is (Dash_Leave);
      function Sensors_Finished return Boolean is (Done = 3);
      function Any_Failed return Boolean is (Failed);

   end Board;

   ---------------------------------------------------------------------
   --  Formatting helpers
   ---------------------------------------------------------------------

   function Img (N : Natural) return String is
      S : constant String := Natural'Image (N);
   begin
      return S (S'First + 1 .. S'Last);
   end Img;

   function Two_Digits (N : Natural) return String is
     (if N < 10 then "0" & Img (N) else Img (N));

   function Secs (D : Duration) return String is
      Hundredths : constant Natural := Natural (D * 100);
   begin
      return Img (Hundredths / 100) & "."
        & Two_Digits (Hundredths mod 100) & "s";
   end Secs;

   function Celsius (C : Float) return String is
      Tenths : constant Natural := Natural (C * 10.0);
   begin
      return Img (Tenths / 10) & "." & Img (Tenths mod 10) & "C";
   end Celsius;

   procedure Print_Status (T : Natural) is
      TS : constant Temp_Topic.Channel_Stats :=
        Temp_Topic.Stats (Temp_Chan);
      PS : constant Press_Topic.Channel_Stats :=
        Press_Topic.Stats (Press_Chan);
      AS : constant Alarm_Topic.Channel_Stats :=
        Alarm_Topic.Stats (Alarm_Chan);
   begin
      Put_Line
        ("[" & Two_Digits (T) & "s] "
         & "T pub=" & Img (TS.Published)
         & " dash=" & Img (Board.Count (Dashboard, Temp))
         & " log=" & Img (Board.Count (Logger, Temp))
         & " lost=" & Img (Board.Logger_Lost)
         & " last=" & Celsius (Board.Last_Temp)
         & " | P pub=" & Img (PS.Published)
         & " rej=" & Img (PS.Rejected)
         & " | A pub=" & Img (AS.Published)
         & " dash=" & Img (Board.Count (Dashboard, Alarms))
         & " log=" & Img (Board.Count (Logger, Alarms))
         & " wait=" & Secs (AS.Blocked_Time)
         & " | logger "
         & (if Board.Logger_Gone then "GONE" else "on"));
   end Print_Status;

begin
   Put_Line ("Beacon demo: typed topics, one process, Ada tasks.");
   Put_Line ("  T = Temperature  (Drop_Oldest, capacity 8, 50/s)");
   Put_Line ("  P = Pressure     (Reject,      capacity 8, 20/s)");
   Put_Line ("  A = Alarm        (Block,       capacity 4, bursts of"
             & Integer'Image (Alarm_Burst) & ")");
   Put_Line ("  dashboard reads everything at once; logger reads one"
             & " message per topic every 0.25 s");
   Put_Line ("  logger leaves at" & Integer'Image (Leave_Seconds)
             & " s by going out of scope (no Detach call)");
   New_Line;

   declare

      task Temp_Sensor;
      task Press_Sensor;
      task Alarm_Sensor;
      task Dashboard_Reader;
      task Logger_Reader;

      task body Temp_Sensor is
         Pub  : Temp_Topic.Publisher;
         Next : Time;
         N    : Natural := 0;
      begin
         Pub.Attach (Temp_Chan'Access);
         Board.Wait_Ready;
         Next := Start;
         while Next < Stop_At loop
            delay until Next;
            Pub.Publish ((Celsius => 20.0 + Float (N mod 50) / 10.0));
            N := N + 1;
            Next := Next + Milliseconds (20);
         end loop;
         Board.Sensor_Done;
      exception
         when others =>
            Board.Task_Failed;
            Board.Sensor_Done;
      end Temp_Sensor;

      task body Press_Sensor is
         Pub  : Press_Topic.Publisher;
         Next : Time;
         N    : Natural := 0;
      begin
         Pub.Attach (Press_Chan'Access);
         Board.Wait_Ready;
         Next := Start;
         while Next < Stop_At loop
            delay until Next;
            begin
               Pub.Publish
                 ((Kilopascals => 101.0 + Float (N mod 7) / 10.0));
            exception
               when Press_Topic.Queue_Full =>
                  --  Counted in Stats (Press_Chan).Rejected.
                  null;
            end;
            N := N + 1;
            Next := Next + Milliseconds (50);
         end loop;
         Board.Sensor_Done;
      exception
         when others =>
            Board.Task_Failed;
            Board.Sensor_Done;
      end Press_Sensor;

      task body Alarm_Sensor is
         Pub  : Alarm_Topic.Publisher;
         Next : Time;
         Code : Positive := 1;
      begin
         Pub.Attach (Alarm_Chan'Access);
         Board.Wait_Ready;
         Next := Start + Milliseconds (500);
         while Next < Stop_At loop
            delay until Next;
            for I in 1 .. Alarm_Burst loop
               Pub.Publish
                 ((Code  => Code,
                   Level => (if I = 1 then Info
                             elsif I = Alarm_Burst then Critical
                             else Warning)));
               Code := Code + 1;
            end loop;
            Next := Next + Milliseconds (2500);
         end loop;
         Board.Sensor_Done;
      exception
         when others =>
            Board.Task_Failed;
            Board.Sensor_Done;
      end Alarm_Sensor;

      task body Dashboard_Reader is
         T_Sub     : Temp_Topic.Subscriber;
         P_Sub     : Press_Topic.Subscriber;
         A_Sub     : Alarm_Topic.Subscriber;
         T         : Temperature;
         P         : Pressure;
         A         : Alarm;
         Got       : Boolean;
         Finishing : Boolean;
      begin
         T_Sub.Attach (Temp_Chan'Access);
         P_Sub.Attach (Press_Chan'Access);
         A_Sub.Attach (Alarm_Chan'Access);
         Board.Subscriber_Ready;
         loop
            Finishing := Board.Sensors_Finished;
            loop
               T_Sub.Receive (T, Got);
               exit when not Got;
               Board.Got (Dashboard, Temp);
               Board.Set_Last_Temp (T.Celsius);
            end loop;
            loop
               P_Sub.Receive (P, Got);
               exit when not Got;
               Board.Got (Dashboard, Press);
            end loop;
            loop
               A_Sub.Receive (A, Got);
               exit when not Got;
               Board.Got (Dashboard, Alarms);
            end loop;
            exit when Finishing;
            delay 0.005;
         end loop;
      exception
         when others =>
            Board.Task_Failed;
      end Dashboard_Reader;

      task body Logger_Reader is
         Unread : Natural := 0;
      begin
         declare
            T_Sub : Temp_Topic.Subscriber;
            P_Sub : Press_Topic.Subscriber;
            A_Sub : Alarm_Topic.Subscriber;
            T     : Temperature;
            P     : Pressure;
            A     : Alarm;
            Got   : Boolean;

            function Left_In_Queue return Natural is
               TS : constant Temp_Topic.Subscriber_Stats :=
                 Temp_Topic.Stats (T_Sub);
               PS : constant Press_Topic.Subscriber_Stats :=
                 Press_Topic.Stats (P_Sub);
               AS : constant Alarm_Topic.Subscriber_Stats :=
                 Alarm_Topic.Stats (A_Sub);
            begin
               return (TS.Delivered - TS.Received - TS.Dropped)
                 + (PS.Delivered - PS.Received - PS.Dropped)
                 + (AS.Delivered - AS.Received - AS.Dropped);
            end Left_In_Queue;
         begin
            T_Sub.Attach (Temp_Chan'Access);
            P_Sub.Attach (Press_Chan'Access);
            A_Sub.Attach (Alarm_Chan'Access);
            Board.Subscriber_Ready;
            while Clock < Leave_At loop
               delay 0.25;
               T_Sub.Receive (T, Got);
               if Got then
                  Board.Got (Logger, Temp);
               end if;
               P_Sub.Receive (P, Got);
               if Got then
                  Board.Got (Logger, Press);
               end if;
               A_Sub.Receive (A, Got);
               if Got then
                  Board.Got (Logger, Alarms);
               end if;
               Board.Set_Logger_Lost (Temp_Topic.Stats (T_Sub).Dropped);
            end loop;
            Unread := Left_In_Queue;
         end;
         --  The three subscribers were finalized at "end;" above: each
         --  detached itself and closed its queue, releasing the alarm
         --  sensor if it was blocked on the logger's full queue.
         Board.Logger_Left (Unread);
      exception
         when others =>
            Board.Task_Failed;
      end Logger_Reader;

   begin
      delay until Start;
      for T in 1 .. Run_Seconds loop
         delay until Start + Seconds (T);
         Print_Status (T);
      end loop;
   end;

   New_Line;
   Put_Line ("Logger left with" & Natural'Image (Board.Logger_Unread)
             & " unread messages (discarded, counted as Dropped).");

   declare
      AS        : constant Alarm_Topic.Channel_Stats :=
        Alarm_Topic.Stats (Alarm_Chan);
      Alarm_Ok  : constant Boolean :=
        Board.Count (Dashboard, Alarms) = AS.Published;
      Kept_On   : constant Boolean :=
        Board.Count (Dashboard, Temp) > Board.Dash_Temp_At_Leave;
      Tasks_Ok  : constant Boolean := not Board.Any_Failed;
   begin
      Put_Line
        ((if Alarm_Ok then "PASS" else "FAIL")
         & ": no alarm lost (Block): published"
         & Natural'Image (AS.Published) & ", dashboard received"
         & Natural'Image (Board.Count (Dashboard, Alarms)));
      Put_Line
        ((if Kept_On then "PASS" else "FAIL")
         & ": dashboard kept receiving after the logger left ("
         & Img (Board.Dash_Temp_At_Leave) & " -> "
         & Img (Board.Count (Dashboard, Temp)) & " temperature readings)");
      Put_Line
        ((if Tasks_Ok then "PASS" else "FAIL")
         & ": no task ended with an exception");
      if not (Alarm_Ok and then Kept_On and then Tasks_Ok) then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end;
end Demo;
