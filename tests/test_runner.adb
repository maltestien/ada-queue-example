--  Test_Runner
--
--  Main procedure for the AUnit test suite.  Assembles the suite, runs it
--  through the text reporter, and exits with a non-zero status if any test
--  fails, so that the result is visible to CI tools and shell scripts.

with Ada.Command_Line;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Suites;
with Queue_Tests;
use type AUnit.Status;
--  Make "/=" directly visible for the AUnit.Status comparison below.
--  GNAT 15 requires explicit visibility of operators on private types.

procedure Test_Runner is

   --  Build the suite by adding each test case object.
   --  New_Suite returns a heap-allocated suite; Add_Test transfers ownership.
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      AUnit.Test_Suites.Add_Test (S, new Queue_Tests.Test);
      return S;
   end Suite;

   --  Instantiate the generic test runner with our suite function.
   function Run is new AUnit.Run.Test_Runner_With_Status (Suite);

   Reporter : AUnit.Reporter.Text.Text_Reporter;
   Result   : AUnit.Status;

begin
   Result := Run (Reporter);

   --  Propagate failure to the shell so that "gprbuild && ./bin/test_runner"
   --  returns a non-zero exit code when tests fail.
   if Result /= AUnit.Success then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Test_Runner;
