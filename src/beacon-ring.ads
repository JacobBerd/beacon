--  Beacon.Ring
--  -----------
--  The bounded FIFO ring buffer behind every subscriber queue. It stores
--  Element_Type values directly (no bytes, no opaque blobs), so a topic
--  keeps its message type all the way into storage.
--
--  This package is SPARK. Proving an instance with gnatprove (see
--  prove/) shows there are no runtime errors: no index out of range, no
--  overflow, and the length never leaves 0 .. Capacity.
--
--  Not task safe on its own: Beacon.Topic wraps it in a protected object.

generic
   type Element_Type is private;
   Capacity : Positive;
package Beacon.Ring
  with SPARK_Mode => On
is

   subtype Count_Type is Natural range 0 .. Capacity;

   type Buffer is private;
   --  A new Buffer is empty.

   function Length (B : Buffer) return Count_Type;

   function Is_Empty (B : Buffer) return Boolean is (Length (B) = 0);

   function Is_Full (B : Buffer) return Boolean is
     (Length (B) = Capacity);

   procedure Clear (B : in out Buffer)
     with Post => Is_Empty (B);
   --  Discards every element.

   procedure Push (B : in out Buffer; X : Element_Type)
     with Pre  => not Is_Full (B),
          Post => Length (B) = Length (B)'Old + 1;
   --  Appends X after the newest element.

   procedure Pop (B : in out Buffer; X : out Element_Type)
     with Pre  => not Is_Empty (B),
          Post => Length (B) = Length (B)'Old - 1;
   --  Removes the oldest element into X.

   procedure Push_Drop_Oldest
     (B : in out Buffer; X : Element_Type; Dropped : out Boolean)
     with Post =>
       (if Length (B'Old) = Capacity
        then Dropped and then Length (B) = Capacity
        else not Dropped and then Length (B) = Length (B'Old) + 1);
   --  Appends X. When full, the oldest element is discarded first and
   --  Dropped is True.

private

   subtype Index is Positive range 1 .. Capacity;

   type Element_Array is array (Index) of Element_Type;

   type Buffer is record
      Items : Element_Array;
      Head  : Index      := Index'First;
      Size  : Count_Type := 0;
   end record;

   function Length (B : Buffer) return Count_Type is (B.Size);

end Beacon.Ring;
