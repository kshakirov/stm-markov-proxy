---
number: 14
state: OPEN
state_reason: 
author: kshakirov
created_at: 2026-12-23T21:08:34Z
updated_at: 2026-12-23T21:08:34Z
closed_at: 
url: https://github.com/kshakirov/stm-markov-proxy/issues/14
labels: []
assignees: []
milestone: 
---

# #14 — Integrate Ruby as a proxy pipeline component

## Goal

Add a Ruby component to the existing specialized proxy composition:

`Input → Wirth → Ruby → Output`

## Scope

- Define the component contract using the existing Payload, Tape, and RSR model.
- Pass recognized HTTP data to Ruby as bytes, without introducing a general HTTP object model.
- Return the Ruby method result to Haskell for the next component.
- Keep transport and socket I/O in Haskell; Ruby performs application-specific computation only.
- Add a small end-to-end experiment proving the transformed result reaches output.

## Acceptance criteria

- A Ruby method receives data from a real HTTP request, applies a simple transformation, and returns bytes to Haskell.
- Existing automaton composition remains intact.
- Ruby code does not own or manipulate transport connections.

## Dependency

Depends on the embedded Ruby VM lifecycle and FFI boundary described in ADR-0013.

## Terms introduced

- **Ruby Pipeline Component**: a proxy primitive that delegates application-specific computation to embedded Ruby MRI while transport and composition remain in Haskell.

