---
number: 13
state: OPEN
state_reason: 
author: kshakirov
created_at: 2026-12-23T21:08:33Z
updated_at: 2026-12-23T21:08:33Z
closed_at: 
url: https://github.com/kshakirov/stm-markov-proxy/issues/13
labels: []
assignees: []
milestone: 
---

# #13 — Isolate and manage the embedded Ruby VM

## Goal

Move the working Haskell–Ruby FFI experiment behind a small, isolated Haskell module and define one safe lifecycle for the embedded Ruby VM.

## Scope

- Encapsulate Ruby initialization, script loading, method invocation, and cleanup in a dedicated module.
- Initialize one Ruby VM per proxy process and load scripts once.
- Route all Ruby C API calls through one dedicated bound native Haskell thread. This is the proposed model in ADR-0013 and still needs validation.
- Protect Ruby operations that can raise exceptions and return errors to Haskell instead of allowing Ruby longjmp to cross the FFI boundary.
- Define Ruby VALUE ownership and GC/lifetime rules for values retained between calls.

## Acceptance criteria

- The VM is initialized and cleaned up exactly once per process.
- Ruby calls are serialized on the bound thread.
- A Ruby exception is reported to Haskell without crashing the process.
- Ruby C API details remain isolated from pipeline components.

## Terms introduced

- **Embedded Ruby VM**: Ruby MRI initialized and used inside the Haskell proxy process through the Ruby C API.

