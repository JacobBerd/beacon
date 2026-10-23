with Ada.Command_Line;
with Ada.Text_IO;

package body Test_Support is

   Failures : Natural := 0;

   procedure Check (Condition : Boolean; Name : String) is
   begin
      if not Condition then
         Ada.Text_IO.Put_Line ("FAIL: " & Name);
         Failures := Failures + 1;
      end if;
   end Check;

   procedure Summary is
   begin
      if Failures = 0 then
         Ada.Text_IO.Put_Line ("All tests passed.");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
      else
         Ada.Text_IO.Put_Line
           ("FAILED:" & Natural'Image (Failures) & " assertion(s)");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end Summary;

   function Failure_Count return Natural is
   begin
      return Failures;
   end Failure_Count;

end Test_Support;
