--  Queue_Tests
--
--  AUnit test case covering the Messages and Message_Queue packages.
--  Each test routine is self-contained and uses its own local Queue instance
--  so that tests are fully independent of one another.

with AUnit;
with AUnit.Test_Cases;

package Queue_Tests is

   --  Single test case grouping all queue-related routines.
   type Test is new AUnit.Test_Cases.Test_Case with null record;

   --  Register every test routine with the AUnit framework.
   --  Called automatically by AUnit before the suite is run.
   overriding procedure Register_Tests (T : in out Test);

   --  Return a human-readable label for this test case group.
   overriding function Name (T : Test) return AUnit.Message_String;

end Queue_Tests;
