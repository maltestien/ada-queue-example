# Ada Blocking Queue — Teaching Example

A small, self-contained Ada 2012 project demonstrating how to build a
concurrency-safe, blocking FIFO queue using Ada's protected types and entry
guards. The emphasis is on clarity and correct design rather than performance
or generality.

## What it demonstrates

### Separation of concerns via distinct packages

The project is split into two packages with a clean dependency direction:

- **`Messages`** owns and defines the `Message` type. Clients construct and
  inspect messages only through `Create` and `Text`; the internal
  representation is hidden.
- **`Message_Queue`** owns the `Queue` protected type. It depends on
  `Messages` and contains no business logic — it is purely a
  concurrency-safe container.

### Opaque types for compile-time safety

`Message` is a private record. A bare `String` cannot be passed where a
`Message` is expected; the compiler rejects the mistake before the program
runs. The non-empty string invariant is captured once, in `Create`'s
precondition, rather than being a convention every caller must remember.

### Blocking `Dequeue` — no sentinel values

`Dequeue` is a protected **entry**, not a procedure. Ada's entry guard
mechanism suspends the calling task automatically whenever the queue is
empty and resumes it as soon as a message becomes available. The caller
never receives a meaningless empty result and never needs to poll or check a
success flag.

```ada
Q : Message_Queue.Queue;

--  Producer task:
Q.Enqueue (Messages.Create ("hello"));

--  Consumer task (blocks until a message is present):
declare
   M : Messages.Message;
begin
   Q.Dequeue (M);
   Ada.Text_IO.Put_Line (Messages.Text (M));
end;
```

### Ada 2012 contracts

Preconditions and postconditions are expressed as `Pre` and `Post` aspects
directly on the subprogram declarations in the specification. With assertion
checking enabled (`-gnata`) the compiler enforces them at runtime during
testing.

### AUnit test suite

Six test cases exercise the queue from single-threaded correctness through
to a concurrent producer/consumer scenario (T6), where an Ada task enqueues
five messages while a second task dequeues them, with assertions that verify
content and order after both tasks have terminated.

## Project layout

```
src/
  messages.ads / .adb          Message type
  message_queue.ads / .adb     Queue protected type
tests/
  queue_tests.ads / .adb       AUnit test suite (T1–T6)
  test_runner.adb              Main procedure for the suite
  queue_tests.gpr              GPR project for the test executable
queue_example.gpr              Root GPR project (library sources)
alire.toml                     ALIRE manifest — declares aunit dependency
```

## Prerequisites

- [ALIRE](https://alire.ada.dev) (`alr`) — manages the Ada toolchain and
  the AUnit dependency automatically; no other installation is required.

## Building and running the tests

```sh
LIBRARY_PATH=/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/usr/lib \
  alr run test_runner
```

> **macOS note:** The `LIBRARY_PATH` prefix is required because the
> ALIRE-managed GNAT toolchain does not automatically locate Apple's system
> library stubs. It is only needed at build time; the resulting binary runs
> without it.

Expected output:

```
OK Message Queue Tests : T1: Create and Text round-trip
OK Message Queue Tests : T2: Enqueue increases length by 1
OK Message Queue Tests : T3: Multiple enqueues increase length correctly
OK Message Queue Tests : T4: Dequeue returns messages in FIFO order
OK Message Queue Tests : T5: Dequeue decreases length by 1
OK Message Queue Tests : T6: Concurrent producer and consumer

Total Tests Run:   6
Successful Tests:  6
Failed Assertions: 0
Unexpected Errors: 0
```

## Intentional omissions

The following are natural extensions but are left out to keep the focus on
the core concurrency and typing concepts:

| Feature | Reason excluded |
|---------|-----------------|
| Non-blocking `Try_Dequeue` | Would require an optional return type |
| Bounded variant | A capacity limit is a separate concern |
| Generic element type | Would shift focus away from concurrency |
| Graceful shutdown / poison pill | Left as an exercise |
