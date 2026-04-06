--  Message_Queue
--
--  Provides Queue, a protected type implementing an unbounded, blocking FIFO
--  queue of Message values safe for concurrent use by multiple Ada tasks.
--
--  Concurrency model
--  -----------------
--  Ada protected types serialise all operations: at most one task executes
--  inside the protected object at any moment.  Enqueue and Length are
--  ordinary protected subprograms (procedure and function respectively) and
--  complete without waiting.  Dequeue is a protected entry: the calling task
--  is suspended by the runtime whenever the queue is empty and resumes
--  automatically once a message becomes available.  No polling is required
--  and no sentinel value is ever returned.
--
--  Usage example
--  -------------
--     Q : Message_Queue.Queue;
--     --  Shared between tasks; declare at library level or pass by access.
--
--     --  Producer task:
--     Q.Enqueue (Messages.Create ("hello"));
--
--     --  Consumer task:
--     declare
--        M : Messages.Message;
--     begin
--        Q.Dequeue (M);          --  blocks until a message is present
--        Ada.Text_IO.Put_Line (Messages.Text (M));
--     end;

with Ada.Containers.Doubly_Linked_Lists;
with Messages;
use type Messages.Message;
--  Make the predefined "=" for Message directly visible so that the
--  Doubly_Linked_Lists instantiation below can use it as its "=" formal.
--  GNAT 15 enforces this visibility requirement strictly; earlier releases
--  accepted the implicit use of the default equality.

package Message_Queue is

   --  Instantiate the list container for Message elements.
   --
   --  The instantiation must appear here in the specification (not in the
   --  body) because the private section of Queue references Message_Lists.List
   --  directly.  Ada requires every name used in a specification to be visible
   --  within that specification.
   --
   --  The "=" formal parameter of Doubly_Linked_Lists is satisfied
   --  automatically by the predefined component-wise equality that Ada
   --  generates for the Message record type.  No explicit "=" needs to be
   --  provided.
   package Message_Lists is new Ada.Containers.Doubly_Linked_Lists
     (Element_Type => Messages.Message);

   --  A concurrency-safe, unbounded FIFO queue of Message values.
   --  Multiple tasks may call Enqueue and Dequeue concurrently without
   --  external synchronisation.
   protected type Queue is

      --  Append Item to the back of the queue.
      --  This operation never blocks: the queue is unbounded and Enqueue
      --  always succeeds immediately.
      procedure Enqueue (Item : in Messages.Message)
        with Post => Length = Length'Old + 1;

      --  Remove and return the front element of the queue.
      --  The calling task is suspended until the queue is non-empty.
      --  Because Dequeue only returns when a value is genuinely available,
      --  callers never need to handle a "no message" case.
      entry Dequeue (Item : out Messages.Message)
        with Post => Length = Length'Old - 1;

      --  Return the number of messages currently in the queue.
      function Length return Natural;

   private

      --  Doubly_Linked_Lists gives O(1) append (Append) and O(1) removal
      --  from the front (Delete_First), which are exactly the operations
      --  needed for a FIFO queue.  Using an Ada.Containers type avoids
      --  manual access-type management and the associated risk of leaks.
      Container : Message_Lists.List;

   end Queue;

end Message_Queue;
