--  Messages
--
--  Defines the Message type used throughout the queue system.
--
--  Rationale for a distinct type
--  ------------------------------
--  A bare String could be passed to any subprogram that accepts a String.
--  By wrapping the content in a private record, the compiler rejects any
--  attempt to use a raw String where a Message is expected.  This catches
--  misuse at compile time rather than at runtime.
--
--  The non-empty invariant is expressed as a Pre aspect on Create and
--  reflected in the Post aspect on Text.  Callers and maintainers can read
--  the contract directly from the specification without consulting the body.

with Ada.Strings.Unbounded;

package Messages is

   --  An opaque message value.  The internal representation is hidden;
   --  clients interact with Message exclusively via Create and Text.
   type Message is private;

   --  Construct a Message from a plain String.
   --  Precondition: Text must be non-empty.  An empty string has no
   --  meaningful content and would undermine the type's invariant.
   function Create (Text : String) return Message
     with Pre => Text'Length > 0;

   --  Return the string content of a Message.
   --  Postcondition mirrors the Create precondition: a well-formed Message
   --  always carries a non-empty string.
   function Text (M : Message) return String
     with Post => Text'Result'Length > 0;

private

   --  Unbounded_String is used internally so that Message values can hold
   --  strings of arbitrary length without requiring callers to know or fix
   --  a maximum size.  This detail is intentionally hidden from clients.
   type Message is record
      Content : Ada.Strings.Unbounded.Unbounded_String;
   end record;

end Messages;
