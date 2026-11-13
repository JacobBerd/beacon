package body Beacon.Ring
  with SPARK_Mode => On
is

   function Next (I : Index) return Index is ((I mod Capacity) + 1);

   --  Slot just after the newest element. Written so that no
   --  intermediate value can exceed Capacity, even for huge capacities.
   function Tail (B : Buffer) return Index is
     (if B.Size <= Capacity - B.Head
      then B.Head + B.Size
      else B.Size - (Capacity - B.Head))
     with Pre => B.Size < Capacity;

   procedure Clear (B : in out Buffer) is
   begin
      B.Head := Index'First;
      B.Size := 0;
   end Clear;

   procedure Push (B : in out Buffer; X : Element_Type) is
   begin
      B.Items (Tail (B)) := X;
      B.Size := B.Size + 1;
   end Push;

   procedure Pop (B : in out Buffer; X : out Element_Type) is
   begin
      X := B.Items (B.Head);
      B.Head := Next (B.Head);
      B.Size := B.Size - 1;
   end Pop;

   procedure Push_Drop_Oldest
     (B : in out Buffer; X : Element_Type; Dropped : out Boolean)
   is
   begin
      Dropped := B.Size = Capacity;
      if Dropped then
         B.Head := Next (B.Head);
         B.Size := B.Size - 1;
      end if;
      Push (B, X);
   end Push_Drop_Oldest;

end Beacon.Ring;
