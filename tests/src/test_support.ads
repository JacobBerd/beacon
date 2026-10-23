package Test_Support is

   procedure Check (Condition : Boolean; Name : String);
   --  Records a failure when Condition is False.

   procedure Summary;
   --  Prints totals and sets Failure exit status if any Check failed.

   function Failure_Count return Natural;

end Test_Support;
