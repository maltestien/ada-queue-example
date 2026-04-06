--  Message_Queue body
--
--  Each protected subprogram delegates to Ada.Containers.Doubly_Linked_Lists.
--  The concurrency safety comes from the protected type itself, not from
--  anything in this body.

package body Message_Queue is

   protected body Queue is

      -------------
      -- Enqueue --
      -------------

      procedure Enqueue (Item : in Messages.Message) is
      begin
         --  Append to the back; no guard needed as the queue is unbounded.
         Container.Append (Item);
      end Enqueue;

      -------------
      -- Dequeue --
      -------------

      entry Dequeue (Item : out Messages.Message)
        when not Container.Is_Empty is
      begin
         --  Guard suspends the caller until at least one message is present
         --  so no sentinel is needed or returned.
         --
         --  First_Element retrieves the front value; Delete_First removes it.
         --  Two separate calls are used because the container has no combined
         --  "pop front" operation.
         Item := Container.First_Element;
         Container.Delete_First;
      end Dequeue;

      ------------
      -- Length --
      ------------

      function Length return Natural is
      begin
         --  Delegate to the container.  The conversion to Natural is safe
         --  because Count_Type cannot exceed Natural'Last on any supported
         --  GNAT platform.
         return Natural (Container.Length);
      end Length;

   end Queue;

end Message_Queue;
