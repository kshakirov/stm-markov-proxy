# ADR-0013: Embedded Ruby Runtime

**Status:** Proposed — FFI smoke test completed; execution model remains unvalidated  
**Date:** 2026-12-23  
**Type:** Architecture and research decision

## 1. Context

The project needs application-specific computation without moving transport or
proxy composition into a general-purpose runtime. Ruby MRI is being evaluated
as an embedded application-logic component hosted by the Haskell proxy.

The initial isolated experiment has demonstrated direct Haskell FFI calls into
Ruby MRI: VM initialization, protected script loading, Ruby String creation from
a Haskell ByteString, and invocation through `rb_funcallv`. This validates only
the narrow FFI path; it does not validate concurrency, lifecycle under load,
garbage-collection ownership, or the proposed pipeline integration.

## 2. Decision

Haskell remains responsible for transport, HTTP processing, concurrency,
resource management, and composition. Ruby is an application-logic runtime
embedded in the same process and is not responsible for network I/O.

The intended component path is:

```text
Input → Wirth → Ruby → Output
```

The Ruby component exchanges byte-oriented data with the existing Payload,
Tape, and RSR model. The first integration will pass request bytes as Ruby
Strings; it will not introduce a general HTTP object model.

## 3. Ruby VM and execution model

- One Ruby MRI VM is initialized per proxy process.
- Ruby scripts are loaded during runtime initialization, not once per request.
- All Ruby C API calls are serialized on one dedicated bound native Haskell
  thread. This is the selected model for the next experiment, not a measured or
  production-validated result.
- Ruby exceptions must be caught at the Ruby C API boundary and reported to
  Haskell. Ruby non-local jumps must not cross an unprotected FFI call.
- Transport and preferred input/output operations remain in Haskell. Ruby
  callbacks and asynchronous Ruby execution are deferred.

## 4. FFI boundary and ownership

Keep the Ruby C API behind a small Haskell module. Prefer direct Haskell FFI
imports; add a C adapter only if the C API's callback or exception ABI makes a
safe direct binding impractical.

ByteString input is copied into a Ruby String by the current `rb_str_new`
experiment. Before retaining Ruby `VALUE`s across calls, define how they are
rooted against Ruby GC and when they are released. Do not assume a raw
word-sized `VALUE` held only by Haskell is a GC root.

## 5. Experimental evidence

The isolated `ruby-ffi-lab` has demonstrated:

- Ruby MRI initialization and cleanup;
- script loading via `rb_load_protect`;
- construction of a Ruby String from a Haskell ByteString;
- a Ruby method call via `rb_funcallv`.

The next test must validate exception reporting and execution on the proposed
bound thread. No proxy pipeline integration or performance claim is implied.

## 6. Consequences and open questions

- The VM becomes process-wide state and is not initialized per connection.
- A single bound thread serializes Ruby execution; throughput and queueing cost
  are unknown and must be measured only after the basic component works.
- Ruby `VALUE` rooting, exception conversion, VM shutdown ordering, and handling
  of a failed initialization need concrete contracts.
- FFI and ByteString-to-Ruby copying costs remain unmeasured.
- Ruby Fibers, callbacks into Haskell, asynchronous execution, and multiple Ruby
  VMs remain out of scope.

## 7. Follow-up work

1. Isolate and manage the embedded Ruby VM and validate the bound-thread and
   exception-handling model.
2. Integrate Ruby as a proxy pipeline component using the existing automaton
   state and data model.

**Build the proxy, don't configure the proxy.**
