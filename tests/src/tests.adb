with Test_Auto_Detach;
with Test_Delivery;
with Test_Disconnect;
with Test_Fan_Out;
with Test_Lifecycle;
with Test_Slow_Consumer;
with Test_Stats;
with Test_Support;
with Test_Type_Safety;

procedure Tests is
begin
   Test_Type_Safety;
   Test_Delivery;
   Test_Lifecycle;
   Test_Fan_Out;
   Test_Slow_Consumer;
   Test_Stats;
   Test_Auto_Detach;
   Test_Disconnect;
   Test_Support.Summary;
end Tests;
