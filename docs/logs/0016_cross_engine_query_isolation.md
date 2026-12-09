# 0016: reject hidden cross-engine access during query evaluation

Date: 2026-12-09

A review found that the original reentrancy check inspected only the addressed
engine's active-reader stack. A callback could capture a second engine and use
its top-level getter or setter without recording a dependency in the first engine.
The documented purity contract excluded this pattern, but the infrastructure can
and should reject it directly.

Guard top-level reads and input mutation with standard-library `Domain.Safe.TLS`
state. Use OxCaml's mode-safe, thread/fiber-local API rather than adding a shared
global flag or using the legacy unsafe Domain API. Restore the guard
after both normal and exceptional returns. Readers remain scoped to their engine
and active evaluation. This does not prove that arbitrary callback code is pure.

Add tests for captured cross-engine reads/writes, unchanged rejected inputs, and
context restoration after errors. Extend allocation measurement to 100,000 cached
query reads so the guard cannot silently add a per-read heap allocation.
Also evaluate an independent engine in a freshly spawned domain while the first
engine is evaluating, to catch accidental use of process-global reentrancy state.
Treat `unsafe_multidomain` alerts as native build errors. The one-domain isolation
test explicitly uses the safe spawn primitive without a production domain pool.
