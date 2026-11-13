--  Instances of Beacon.Ring for gnatprove. SPARK proves generics through
--  their instances, so this covers the smallest capacity, the default
--  topic capacity, and the largest possible capacity (where any
--  intermediate overflow in the index arithmetic would show up).

with Beacon.Ring;

package Ring_Proofs
  with SPARK_Mode => On
is

   type Reading is record
      Value : Integer;
      Valid : Boolean;
   end record;

   package Ring_One is new Beacon.Ring
     (Element_Type => Reading, Capacity => 1);

   package Ring_Default is new Beacon.Ring
     (Element_Type => Reading, Capacity => 16);

   package Ring_Max is new Beacon.Ring
     (Element_Type => Integer, Capacity => Positive'Last);

end Ring_Proofs;
