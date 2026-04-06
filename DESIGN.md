# Design: Multi-Task Blocking Queue in Ada 2012

## 1. Purpose

An unbounded, blocking FIFO queue for passing messages between Ada tasks.
Intended as a teaching example demonstrating:

- Separation of concerns via distinct packages
- Strong typing with a named, opaque `Message` type
- Blocking concurrency via protected entry guards (no sentinel values)
- Contract-based programming with Ada 2012 `Pre` and `Post` aspects
- Thorough inline documentation explaining both *what* and *why*
- A unit test suite illustrating correct usage of the queue

---

## 2. Package Structure

### 2.1 `Messages`

Owns and defines the `Message` type. Clients construct and inspect messages
only through the provided subprograms; the internal representation is hidden.

**Specification (`messages.ads`)**

```ada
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
```

**Body (`messages.adb`)**

Straightforward: `Create` wraps `To_Unbounded_String`; `Text` calls
`To_String`. Each subprogram body should open with a brief comment
explaining what it does, for consistency — even when the logic is trivial.
The value of this package is in its type, not its logic.

**Why a distinct type?**
A bare `String` could be passed anywhere. `Message` can only flow through
code that explicitly uses the `Messages` package. The compiler enforces this;
no runtime check is needed.

---

### 2.2 `Message_Queue`

Defines a protected type `Queue`. Depends on `Messages`. Contains no
business logic — it is purely a concurrency-safe container.

**Specification (`message_queue.ads`)**

```ada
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
```

**Body (`message_queue.adb`)**

Each subprogram body should open with a one-line comment. The entry guard
and the reason for it must be stated explicitly.

| Subprogram  | Guard / Notes |
|-------------|---------------|
| `Enqueue`   | No guard. Appends `Item` to the back of `Container`. Comment: *"Append to back; no guard needed as the queue is unbounded."* |
| `Dequeue`   | Guard: `when not Container.Is_Empty`. Removes and returns the front element via `First_Element` then `Delete_First`. Comment: *"Guard suspends the caller until at least one message is present — no sentinel is needed or returned."* |
| `Length`    | Returns `Natural (Container.Length)`. Comment: *"Delegate to the container; conversion to Natural is safe as Count_Type cannot exceed Natural'Last on any supported platform."* |

---

## 3. Key Design Decisions

### 3.1 Blocking `Dequeue` — no sentinel values

`Dequeue` is an **entry**, not a procedure. Ada's entry guard mechanism
suspends the calling task in the protected object's queue until at least one
message is present. The caller never receives a meaningless empty string or
needs to inspect a success flag. An absent value is simply never delivered.

This is the primary expression of the "avoid sentinel values" principle.

### 3.2 Opaque `Message` type

Making `Message` private with explicit constructor/accessor functions means:

- A raw `String` cannot be passed where a `Message` is expected.
- The internal representation (`Unbounded_String`) can change without
  affecting any client.
- The non-empty invariant (enforced by `Create`'s precondition) is a
  property of the type, not a convention callers must remember.

### 3.3 `Ada.Containers.Doubly_Linked_Lists` for storage

Idiomatic Ada 2012. Provides unbounded growth, O(1) enqueue and dequeue,
and is free of manual access-type management. Students are not distracted
by linked-list pointer arithmetic.

### 3.4 Ada 2012 aspects for contracts

Preconditions and postconditions are expressed as `Pre` and `Post` aspects
directly on the subprogram declarations in the specification. This keeps
contracts visible at the call site and allows the compiler (with
`-gnata` or `pragma Assertion_Policy (Check)`) to enforce them at runtime
during testing.

---

## 4. Documentation Style

All source files must be thoroughly commented. The goal is that a reader
unfamiliar with the codebase can understand not just *what* each piece of
code does but *why* it was written that way. Apply the following rules
consistently:

**Package specifications**
- A file-level block comment (before the `package` keyword) explains the
  package's responsibility, its rationale, and a short usage example.
- Every public subprogram carries a comment stating its purpose, its
  blocking/non-blocking behaviour where relevant, and any non-obvious
  consequence of calling it.
- Aspect clauses (`Pre`, `Post`) are *not* a substitute for prose comments;
  both should be present where the logic warrants explanation.

**Package bodies**
- Each subprogram body opens with a single-line comment summarising what it
  does (even when the logic is trivial — consistency matters more than
  avoiding the obvious).
- Non-trivial implementation choices (e.g., why `Delete_First` rather than
  a cursor-based removal) are explained inline at the point of use.

**Private sections**
- Each private field is commented with its role and, where relevant, why
  that particular type or container was chosen.

**What to avoid**
- Comments that merely restate the code (`-- increment X` above `X := X + 1`).
- Abbreviations or jargon that intermediate students may not know.

---

## 5. Test Suite

### 5.1 Framework

Use **AUnit** (the standard Ada unit test framework, shipped with GNAT).
A single test suite package `Queue_Tests` is sufficient; no sub-suites are
needed for an example of this size.

Assertions are enabled for all test builds (`-gnata`), so `Pre`/`Post`
violations are caught alongside explicit AUnit assertions.

### 5.2 File Layout

```
tests/
  queue_tests.ads       -- Test suite and test case type declarations
  queue_tests.adb       -- Test case bodies
  test_runner.adb       -- Main procedure: assembles and runs the suite
```

### 5.3 Test Isolation

Each test case must declare its own local `Queue` instance. Sharing a single
queue across test cases would cause order-dependent failures (e.g., messages
left in the queue by T3 would corrupt the length assertions in T4). AUnit
test cases are ordinary Ada subprograms, so declaring a local `Q : Queue`
at the start of each test body is sufficient.

### 5.4 Test Cases

The suite should cover the following scenarios. 100% coverage is not
required; the emphasis is on illustrating correct usage.

| # | Name | What it tests |
|---|------|---------------|
| T1 | `Test_Create_And_Text` | `Messages.Create` followed by `Messages.Text` round-trips the original string unchanged. |
| T2 | `Test_Enqueue_Increases_Length` | After one `Enqueue`, `Queue.Length` equals 1. |
| T3 | `Test_Enqueue_Several_Increases_Length` | After N enqueues, `Queue.Length` equals N. |
| T4 | `Test_Dequeue_Returns_In_Order` | Three messages enqueued in order A, B, C are dequeued in the same order (FIFO). |
| T5 | `Test_Dequeue_Decreases_Length` | After enqueue then dequeue, `Queue.Length` returns to 0. |
| T6 | `Test_Concurrent_Producer_Consumer` | A producer task enqueues N messages; a consumer task dequeues all N; both complete without deadlock; the consumer receives every message in order. Each `Dequeue` call uses a `select`/`delay` guard to fail the test cleanly rather than hang indefinitely. |

### 5.5 Notes on T6 (Concurrent Test)

T6 is the most instructive test. Suggested structure:

- Declare a shared `Queue` instance at the test scope.
- Declare a `Producer` task type that enqueues a fixed sequence of messages
  and then terminates.
- Declare a `Consumer` task type that dequeues the same number of messages
  into an array using the `select`/`delay` pattern below, and then terminates.
- After both tasks have terminated (the test body falls through past the task
  declarations), assert that the received array matches the sent sequence in
  order.

**`select`/`delay` pattern for each `Dequeue` in the consumer:**

```ada
select
   Q.Dequeue (M);
or
   delay 5.0;
   AUnit.Assertions.Assert
     (False, "Dequeue timed out after 5 s — possible deadlock");
end select;
```

This has two teaching benefits. First, it prevents the test suite from
hanging indefinitely if there is a bug in the queue. Second, it introduces
the `select`/`delay` idiom, which is a natural and idiomatic Ada pattern for
imposing time bounds on blocking operations.

This structure also demonstrates that `Dequeue`'s blocking entry guard is the
*only* synchronisation mechanism needed between producer and consumer — no
additional semaphores or polling loops are required.

### 5.6 What Is Intentionally Not Tested

- Empty-string rejection via `Create`'s precondition — GNAT's assertion
  mechanism handles this; a dedicated AUnit test would just duplicate it.
- Behaviour under extremely high message volumes — out of scope for a
  teaching example.

---

## 6. Build System and VS Code Integration

### 6.1 Toolchain Prerequisites

- **GNAT** (any recent GNAT Community or GNAT Pro release supporting Ada 2012)
- **gprbuild** (ships with GNAT)
- **AUnit** (ships with GNAT Community; also available via `apt install libgnatunit-dev` on Debian/Ubuntu)
- **VS Code** with the **Ada & SPARK** extension (identifier: `adacore.ada`)

### 6.2 GPR Project Files

Two GPR files are required: one for the library sources and one for the
tests.  The test project depends on the library project so that the test
sources can `with` the production packages directly.

**`queue_example.gpr`** (root — library sources only)

```ada
--  Main project file.  Reference this file in VS Code settings so that
--  the Ada language server indexes the src/ directory correctly.
project Queue_Example is

   for Source_Dirs use ("src");
   for Object_Dir  use "obj/main";

   package Compiler is
      --  -gnat12  : enforce Ada 2012 standard
      --  -gnata   : enable assertion checking (Pre/Post aspects)
      --  -gnatwa  : enable all warnings
      for Default_Switches ("Ada") use ("-gnat12", "-gnata", "-gnatwa");
   end Compiler;

end Queue_Example;
```

**`tests/queue_tests.gpr`** (test executable)

```ada
--  Test project.  Build with: gprbuild -P tests/queue_tests.gpr
--  Run with:                  bin/test_runner
with "aunit";
with "../queue_example.gpr";

project Queue_Tests is

   for Source_Dirs use (".");
   for Object_Dir  use "../obj/tests";
   for Exec_Dir    use "../bin";
   for Main        use ("test_runner.adb");

   package Compiler is
      for Default_Switches ("Ada") use ("-gnat12", "-gnata", "-gnatwa");
   end Compiler;

end Queue_Tests;
```

### 6.3 VS Code Configuration

Two files configure the VS Code experience.

**`.vscode/settings.json`** — tells the Ada language server which project
file to use for IntelliSense, navigation, and error highlighting:

```json
{
   "ada.projectFile": "queue_example.gpr"
}
```

**`.vscode/tasks.json`** — defines build and test tasks accessible via
**Terminal → Run Task** or the default build shortcut (**Ctrl+Shift+B** /
**Cmd+Shift+B**):

```json
{
   "version": "2.0.0",
   "tasks": [
      {
         "label": "Build library",
         "type": "shell",
         "command": "gprbuild -P queue_example.gpr",
         "group": { "kind": "build", "isDefault": true },
         "problemMatcher": "$ada"
      },
      {
         "label": "Build and run tests",
         "type": "shell",
         "command": "gprbuild -P tests/queue_tests.gpr && ./bin/test_runner",
         "group": "test",
         "problemMatcher": "$ada"
      }
   ]
}
```

The `$ada` problem matcher causes compiler errors and warnings to appear in
the VS Code **Problems** panel with clickable source locations.

### 6.4 File Layout

```
.vscode/
  settings.json         -- Ada language server project file pointer
  tasks.json            -- Build and test tasks for VS Code
src/
  messages.ads          -- Message type specification
  messages.adb          -- Message type body
  message_queue.ads     -- Queue protected type specification
  message_queue.adb     -- Queue protected type body
tests/
  queue_tests.ads       -- AUnit test suite declaration
  queue_tests.adb       -- AUnit test case bodies
  test_runner.adb       -- Main procedure for the test suite
  queue_tests.gpr       -- GPR project file for the test suite
queue_example.gpr       -- Root GPR project file
```

---

## 7. Out of Scope

| Feature | Reason excluded |
|---------|-----------------|
| Non-blocking `Try_Dequeue` | Would require an optional return type; adds complexity beyond the teaching goal |
| Bounded variant | Caller is responsible for production rate; a capacity limit is a separate concern |
| Generic element type | Excluded to keep focus on concurrency and typing, not generic programming |
| Graceful shutdown / poison pill | A natural extension exercise to set students |
