package Beacon is

   --  Compile-time overflow behaviour for Beacon.Topic instantiations.
   type Overflow_Policy is
     (Block,
      --  Publisher waits until there is room.
      Drop_Oldest,
      --  Oldest queued message is discarded.
      Drop_Newest,
      --  The new message is discarded.
      Reject);
      --  Publish raises Queue_Full (default; Sprint 2-3 behaviour).

end Beacon;
