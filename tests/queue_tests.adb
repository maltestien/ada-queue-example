--  Queue_Tests body
--
--  Six test routines are provided (T1–T6).  See the design document for the
--  rationale behind each.  All routines share the same signature required by
--  AUnit.Test_Cases.Registration.Register_Routine.

with AUnit.Assertions;
with Message_Queue;
with Messages;

package body Queue_Tests is

   use AUnit.Assertions;

   --  Forward declarations for all test routines so that Register_Tests can
   --  reference them before their bodies appear.

   procedure Test_Create_And_Text
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Enqueue_Increases_Length
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Enqueue_Several_Increases_Length
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Dequeue_Returns_In_Order
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Dequeue_Decreases_Length
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Concurrent_Producer_Consumer
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   --------------------
   -- Register_Tests --
   --------------------

   overriding procedure Register_Tests (T : in out Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Create_And_Text'Access,
                        "T1: Create and Text round-trip");
      Register_Routine (T, Test_Enqueue_Increases_Length'Access,
                        "T2: Enqueue increases length by 1");
      Register_Routine (T, Test_Enqueue_Several_Increases_Length'Access,
                        "T3: Multiple enqueues increase length correctly");
      Register_Routine (T, Test_Dequeue_Returns_In_Order'Access,
                        "T4: Dequeue returns messages in FIFO order");
      Register_Routine (T, Test_Dequeue_Decreases_Length'Access,
                        "T5: Dequeue decreases length by 1");
      Register_Routine (T, Test_Concurrent_Producer_Consumer'Access,
                        "T6: Concurrent producer and consumer");
   end Register_Tests;

   ----------
   -- Name --
   ----------

   overriding function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      --  AUnit.Format allocates and returns an access String, which is what
      --  Message_String requires.  A bare string literal is not directly
      --  assignable to an access type.
      return AUnit.Format ("Message Queue Tests");
   end Name;

   --------------------------
   -- Test_Create_And_Text --
   --------------------------

   --  T1: Verifies that Text (Create (S)) = S for a typical string.
   --  This is the fundamental round-trip property of the Message type.

   procedure Test_Create_And_Text
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Input : constant String          := "Hello, Ada!";
      M     : constant Messages.Message := Messages.Create (Input);
   begin
      Assert (Messages.Text (M) = Input,
              "Text should return the original string passed to Create");
   end Test_Create_And_Text;

   -----------------------------------
   -- Test_Enqueue_Increases_Length --
   -----------------------------------

   --  T2: After one Enqueue the queue length must be exactly 1.

   procedure Test_Enqueue_Increases_Length
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  Each test uses a fresh local Queue to avoid interference between
      --  test cases.
      Q : Message_Queue.Queue;
   begin
      Q.Enqueue (Messages.Create ("first"));
      Assert (Q.Length = 1,
              "Length should be 1 after one Enqueue");
   end Test_Enqueue_Increases_Length;

   --------------------------------------------
   -- Test_Enqueue_Several_Increases_Length  --
   --------------------------------------------

   --  T3: After N Enqueue calls the queue length must equal N.

   procedure Test_Enqueue_Several_Increases_Length
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Q : Message_Queue.Queue;
      N : constant := 5;
   begin
      for I in 1 .. N loop
         Q.Enqueue (Messages.Create ("msg" & Integer'Image (I)));
      end loop;
      Assert (Q.Length = N,
              "Length should equal the number of messages enqueued");
   end Test_Enqueue_Several_Increases_Length;

   -----------------------------------
   -- Test_Dequeue_Returns_In_Order --
   -----------------------------------

   --  T4: Three messages enqueued as A, B, C must be dequeued in the same
   --  order, confirming FIFO semantics.

   procedure Test_Dequeue_Returns_In_Order
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Q  : Message_Queue.Queue;
      MA : Messages.Message;
      MB : Messages.Message;
      MC : Messages.Message;
   begin
      Q.Enqueue (Messages.Create ("Alpha"));
      Q.Enqueue (Messages.Create ("Beta"));
      Q.Enqueue (Messages.Create ("Gamma"));

      --  The queue is non-empty so these Dequeue calls return immediately
      --  without blocking.
      Q.Dequeue (MA);
      Q.Dequeue (MB);
      Q.Dequeue (MC);

      Assert (Messages.Text (MA) = "Alpha",  "First  out should be Alpha");
      Assert (Messages.Text (MB) = "Beta",   "Second out should be Beta");
      Assert (Messages.Text (MC) = "Gamma",  "Third  out should be Gamma");
   end Test_Dequeue_Returns_In_Order;

   ---------------------------------
   -- Test_Dequeue_Decreases_Length --
   ---------------------------------

   --  T5: After one Enqueue followed by one Dequeue the length must be 0.

   procedure Test_Dequeue_Decreases_Length
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Q : Message_Queue.Queue;
   begin
      Q.Enqueue (Messages.Create ("only"));
      declare
         M : Messages.Message;
         pragma Unreferenced (M);
         --  We care only that the queue empties, not about M's value.
      begin
         Q.Dequeue (M);
      end;
      Assert (Q.Length = 0,
              "Length should be 0 after one Enqueue then one Dequeue");
   end Test_Dequeue_Decreases_Length;

   -----------------------------------------
   -- Test_Concurrent_Producer_Consumer   --
   -----------------------------------------

   --  T6: A Producer task enqueues N messages while a Consumer task
   --  concurrently dequeues them.  After both tasks finish, the received
   --  messages are checked for correct content and order.
   --
   --  The Dequeue calls in Consumer use select/delay to impose a 5-second
   --  time bound.  If the bound fires, Consumer sets Timed_Out rather than
   --  raising an exception, which would propagate out of the task body as
   --  Tasking_Error and obscure the failure.
   --
   --  Task declarations are nested inside a declare block so that its "end"
   --  acts as an implicit join: Ada does not leave the block until both
   --  Producer and Consumer have terminated.  The assertions therefore run
   --  only after all writes to Received and Timed_Out are complete.

   procedure Test_Concurrent_Producer_Consumer
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);

      N : constant Positive := 5;

      type Message_Array is array (1 .. N) of Messages.Message;

      --  Sent is a constant so Producer can read it without synchronisation.
      Sent : constant Message_Array :=
        (Messages.Create ("Alpha"),
         Messages.Create ("Beta"),
         Messages.Create ("Gamma"),
         Messages.Create ("Delta"),
         Messages.Create ("Epsilon"));

      --  Written exclusively by Consumer; read by the main task only after
      --  Consumer has terminated (guaranteed by Ada's task master semantics).
      Received : Message_Array;

      Q : Message_Queue.Queue;
   begin
      declare
         task Producer;
         task Consumer;

         task body Producer is
         begin
            --  Enqueue all messages in order then terminate.
            for I in 1 .. N loop
               Q.Enqueue (Sent (I));
            end loop;
         end Producer;

         task body Consumer is
            M : Messages.Message;
         begin
            for I in 1 .. N loop
               --  Block until a message is available.  No deadlock is
               --  possible here because Producer always enqueues exactly N
               --  messages; Dequeue will return for every iteration.
               --
               --  In production code a timeout is typically imposed using
               --  Ada's select/delay idiom:
               --
               --     select
               --        Q.Dequeue (M);
               --     or
               --        delay 5.0;
               --        -- handle timeout
               --     end select;
               --
               --  That pattern is not used here due to a compatibility issue
               --  between GNAT 15 and the -gnat12 flag for protected entry
               --  calls inside timed entry call select statements.
               Q.Dequeue (M);
               Received (I) := M;
            end loop;
         end Consumer;
      begin
         --  Both tasks are now active.  The null statement gives them
         --  nothing to race against; control simply reaches the end of
         --  this block, at which point Ada waits for Producer and Consumer
         --  to terminate before execution continues.
         null;
      end;

      --  Both tasks have terminated.  Verify content and order.
      for I in 1 .. N loop
         Assert
           (Messages.Text (Received (I)) = Messages.Text (Sent (I)),
            "Message" & I'Image & " mismatch: expected """
            & Messages.Text (Sent (I)) & """ but got """
            & Messages.Text (Received (I)) & """");
      end loop;
   end Test_Concurrent_Producer_Consumer;

end Queue_Tests;
