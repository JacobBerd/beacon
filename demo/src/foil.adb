--  The stringly-typed foil: a tiny broker where a topic is a name and a
--  message is a string. It makes the same mistake as
--  tests/should_fail/subscriber_wrong_type.adb (a pressure subscriber
--  and an alarm subscriber on the temperature topic). Nothing stops it
--  until the program runs, and then it either reads wrong data silently
--  or raises Constraint_Error.
--
--  Exit status is 0 when both runtime failures were seen, because
--  showing them is the point of this program.

with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

procedure Foil is

   use Ada.Strings.Unbounded;
   use Ada.Text_IO;

   --  The whole "broker": topic name -> latest payload, all text.
   package Bus is
      procedure Publish (Topic : String; Payload : String);
      function Receive (Topic : String) return String;
   end Bus;

   package body Bus is

      Max_Topics : constant := 8;

      type Entry_Type is record
         Name    : Unbounded_String;
         Payload : Unbounded_String;
      end record;

      Table : array (1 .. Max_Topics) of Entry_Type;
      Used  : Natural := 0;

      procedure Publish (Topic : String; Payload : String) is
      begin
         for I in 1 .. Used loop
            if Table (I).Name = Topic then
               Table (I).Payload := To_Unbounded_String (Payload);
               return;
            end if;
         end loop;
         Used := Used + 1;
         Table (Used) :=
           (Name    => To_Unbounded_String (Topic),
            Payload => To_Unbounded_String (Payload));
      end Publish;

      function Receive (Topic : String) return String is
      begin
         for I in 1 .. Used loop
            if Table (I).Name = Topic then
               return To_String (Table (I).Payload);
            end if;
         end loop;
         return "";
      end Receive;

   end Bus;

   --  "key=value" -> "value"
   function Value_Of (Payload : String) return String is
      Eq : constant Natural := Ada.Strings.Fixed.Index (Payload, "=");
   begin
      return Payload (Eq + 1 .. Payload'Last);
   end Value_Of;

   Wrong_Data_Seen : Boolean := False;
   Crash_Seen      : Boolean := False;

begin
   Put_Line ("Stringly-typed foil: topics are names, messages are text.");
   New_Line;

   --  The temperature sensor publishes "celsius=21.5".
   Bus.Publish ("sensors/temperature", "celsius=21.5");
   Put_Line ("temperature sensor published celsius=21.5 on"
             & " sensors/temperature");

   --  Mistake 1: a pressure gauge subscribed to the wrong topic. The
   --  text parses as a number, so it silently reads 21.5 kPa.
   declare
      Kilopascals : constant Float :=
        Float'Value (Value_Of (Bus.Receive ("sensors/temperature")));
   begin
      Put_Line ("pressure gauge read" & Float'Image (Kilopascals)
                & " kPa  <-- WRONG DATA, no error raised");
      Wrong_Data_Seen := True;
   end;

   --  Mistake 2: an alarm panel on the same topic expects an alarm code.
   declare
      Code : Positive;
   begin
      Code := Positive'Value (Value_Of (Bus.Receive
                                          ("sensors/temperature")));
      Put_Line ("alarm panel read code" & Positive'Image (Code));
   exception
      when Constraint_Error =>
         Put_Line ("alarm panel: RUNTIME FAILURE, Constraint_Error"
                   & " decoding ""21.5"" as an alarm code");
         Crash_Seen := True;
   end;

   New_Line;
   Put_Line ("Beacon: the same mistakes do not compile. See");
   Put_Line ("  tests/should_fail/subscriber_wrong_type.adb");
   Put_Line ("  tests/should_fail/receive_into_wrong_var.adb");
   Put_Line ("  (run tests/should_fail/check_should_fail.ps1 or .sh)");

   if not (Wrong_Data_Seen and then Crash_Seen) then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Foil;
