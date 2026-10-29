with Ada.Directories;
with Ada.Text_IO;
with Beacon;
with Beacon.Topic;

procedure Bench is

   --  Week 2: 5 runs per policy x capacity (3.0s each).
   --  Duration shorter than plan default 10s so a full sweep finishes.

   Run_Seconds    : constant Duration := 3.0;
   Consumer_Delay : constant Duration := 0.001;
   Runs_Per_Config : constant Positive := 5;

   type Sample is record
      N : Integer;
   end record;

   CSV : Ada.Text_IO.File_Type;

   function Policy_Name (P : Beacon.Overflow_Policy) return String is
   begin
      case P is
         when Beacon.Block =>
            return "Block";
         when Beacon.Drop_Oldest =>
            return "Drop_Oldest";
         when Beacon.Drop_Newest =>
            return "Drop_Newest";
         when Beacon.Reject =>
            return "Reject";
      end case;
   end Policy_Name;

   procedure Write_Header is
   begin
      Ada.Text_IO.Put_Line
        (CSV,
         "policy,capacity,consumer_delay,duration,"
         & "published,received,dropped,rejected,"
         & "blocked_time,high_water,recv_per_sec");
   end Write_Header;

   procedure Write_Row
     (Pol         : Beacon.Overflow_Policy;
      Cap         : Positive;
      Published   : Natural;
      Received    : Natural;
      Dropped     : Natural;
      Rejected    : Natural;
      Blocked     : Duration;
      High_Water  : Natural;
      Recv_Rate   : Float)
   is
      use Ada.Text_IO;
   begin
      Put (CSV, Policy_Name (Pol));
      Put (CSV, ',');
      Put (CSV, Positive'Image (Cap));
      Put (CSV, ',');
      Put (CSV, Duration'Image (Consumer_Delay));
      Put (CSV, ',');
      Put (CSV, Duration'Image (Run_Seconds));
      Put (CSV, ',');
      Put (CSV, Natural'Image (Published));
      Put (CSV, ',');
      Put (CSV, Natural'Image (Received));
      Put (CSV, ',');
      Put (CSV, Natural'Image (Dropped));
      Put (CSV, ',');
      Put (CSV, Natural'Image (Rejected));
      Put (CSV, ',');
      Put (CSV, Duration'Image (Blocked));
      Put (CSV, ',');
      Put (CSV, Natural'Image (High_Water));
      Put (CSV, ',');
      Put (CSV, Float'Image (Recv_Rate));
      New_Line (CSV);
   end Write_Row;

   generic
      Capacity : Positive;
      Policy   : Beacon.Overflow_Policy;
   procedure Run_Config;

   procedure Run_Config is
      package Topic is new Beacon.Topic
        (Message_Type => Sample,
         Capacity     => Capacity,
         Policy       => Policy);

      Chan : aliased Topic.Channel;
      Pub  : Topic.Publisher;
      Sub  : Topic.Subscriber;

      protected Gate is
         procedure Go;
         entry Wait_Go;
         procedure Request_Stop;
         function Stopping return Boolean;
         procedure Producer_Done;
         function Producer_Finished return Boolean;
      private
         Started : Boolean := False;
         Stop    : Boolean := False;
         P_Done  : Boolean := False;
      end Gate;

      protected body Gate is
         procedure Go is
         begin
            Started := True;
         end Go;

         entry Wait_Go when Started is
         begin
            null;
         end Wait_Go;

         procedure Request_Stop is
         begin
            Stop := True;
         end Request_Stop;

         function Stopping return Boolean is
         begin
            return Stop;
         end Stopping;

         procedure Producer_Done is
         begin
            P_Done := True;
         end Producer_Done;

         function Producer_Finished return Boolean is
         begin
            return P_Done;
         end Producer_Finished;
      end Gate;

      task Producer;
      task body Producer is
         N : Integer := 0;
      begin
         Gate.Wait_Go;
         while not Gate.Stopping loop
            begin
               N := N + 1;
               Pub.Publish ((N => N));
            exception
               when Topic.Queue_Full =>
                  null;
            end;
         end loop;
         Gate.Producer_Done;
      end Producer;

      task Consumer;
      task body Consumer is
         Msg : Sample;
         Got : Boolean;
      begin
         Gate.Wait_Go;
         while not Gate.Producer_Finished loop
            Sub.Receive (Msg, Got);
            if Got then
               delay Consumer_Delay;
            else
               delay 0.0005;
            end if;
         end loop;
         loop
            Sub.Receive (Msg, Got);
            exit when not Got;
         end loop;
      end Consumer;

      CS   : Topic.Channel_Stats;
      SS   : Topic.Subscriber_Stats;
      Rate : Float;
   begin
      Pub.Attach (Chan'Access);
      Sub.Attach (Chan'Access);
      Ada.Text_IO.Put_Line
        ("bench " & Policy_Name (Policy)
         & " cap=" & Positive'Image (Capacity));
      Gate.Go;
      delay Run_Seconds;
      Gate.Request_Stop;
      while not Gate.Producer_Finished loop
         delay 0.01;
      end loop;
      delay 0.1;
      CS := Topic.Stats (Chan);
      SS := Topic.Stats (Sub);
      Rate := Float (SS.Received) / Float (Run_Seconds);
      Write_Row
        (Policy, Capacity,
         CS.Published, SS.Received, SS.Dropped, CS.Rejected,
         CS.Blocked_Time, SS.High_Water, Rate);
   end Run_Config;

   procedure Run_Block_16 is new Run_Config
     (Capacity => 16, Policy => Beacon.Block);
   procedure Run_Block_64 is new Run_Config
     (Capacity => 64, Policy => Beacon.Block);
   procedure Run_Block_256 is new Run_Config
     (Capacity => 256, Policy => Beacon.Block);
   procedure Run_Block_1024 is new Run_Config
     (Capacity => 1024, Policy => Beacon.Block);

   procedure Run_Drop_Old_16 is new Run_Config
     (Capacity => 16, Policy => Beacon.Drop_Oldest);
   procedure Run_Drop_Old_64 is new Run_Config
     (Capacity => 64, Policy => Beacon.Drop_Oldest);
   procedure Run_Drop_Old_256 is new Run_Config
     (Capacity => 256, Policy => Beacon.Drop_Oldest);
   procedure Run_Drop_Old_1024 is new Run_Config
     (Capacity => 1024, Policy => Beacon.Drop_Oldest);

   procedure Run_Drop_New_16 is new Run_Config
     (Capacity => 16, Policy => Beacon.Drop_Newest);
   procedure Run_Drop_New_64 is new Run_Config
     (Capacity => 64, Policy => Beacon.Drop_Newest);
   procedure Run_Drop_New_256 is new Run_Config
     (Capacity => 256, Policy => Beacon.Drop_Newest);
   procedure Run_Drop_New_1024 is new Run_Config
     (Capacity => 1024, Policy => Beacon.Drop_Newest);

   procedure Run_Reject_16 is new Run_Config
     (Capacity => 16, Policy => Beacon.Reject);
   procedure Run_Reject_64 is new Run_Config
     (Capacity => 64, Policy => Beacon.Reject);
   procedure Run_Reject_256 is new Run_Config
     (Capacity => 256, Policy => Beacon.Reject);
   procedure Run_Reject_1024 is new Run_Config
     (Capacity => 1024, Policy => Beacon.Reject);

begin
   if not Ada.Directories.Exists ("results") then
      Ada.Directories.Create_Directory ("results");
   end if;

   Ada.Text_IO.Create
     (CSV, Ada.Text_IO.Out_File, "results/results.csv");
   Write_Header;

   for Run in 1 .. Runs_Per_Config loop
      Ada.Text_IO.Put_Line
        ("=== sweep run" & Positive'Image (Run)
         & " /" & Positive'Image (Runs_Per_Config) & " ===");

      Run_Block_16;
      Run_Block_64;
      Run_Block_256;
      Run_Block_1024;

      Run_Drop_Old_16;
      Run_Drop_Old_64;
      Run_Drop_Old_256;
      Run_Drop_Old_1024;

      Run_Drop_New_16;
      Run_Drop_New_64;
      Run_Drop_New_256;
      Run_Drop_New_1024;

      Run_Reject_16;
      Run_Reject_64;
      Run_Reject_256;
      Run_Reject_1024;
   end loop;

   Ada.Text_IO.Close (CSV);
   Ada.Text_IO.Put_Line ("Wrote results/results.csv");
end Bench;
