--  Messages body
--
--  Both subprograms delegate directly to Ada.Strings.Unbounded.  The value
--  of this package lies in its type, not its implementation.

with Ada.Strings.Unbounded;

package body Messages is

   ------------
   -- Create --
   ------------

   function Create (Text : String) return Message is
   begin
      --  Wrap the caller's String in an Unbounded_String so that Message
      --  can hold content of any length without a fixed size constraint.
      return (Content => Ada.Strings.Unbounded.To_Unbounded_String (Text));
   end Create;

   ----------
   -- Text --
   ----------

   function Text (M : Message) return String is
   begin
      --  Convert back to a plain String for the caller.  The result will
      --  always be non-empty because Create's precondition ensures that
      --  no Message can carry an empty string.
      return Ada.Strings.Unbounded.To_String (M.Content);
   end Text;

end Messages;
