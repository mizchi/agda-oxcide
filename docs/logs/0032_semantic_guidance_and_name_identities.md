# 0032: reuse checked type guidance and canonical name identities

Date: 2026-12-09

Expose opaque expected-type cursors from the type checker. Preparing a root validates
its annotation once; entering a dependent function instantiates its semantic
codomain with a fresh neutral local. Elaborators and proof assistance can inspect
binder visibility without copying a normalizer or fully quoting a type. Only a
closed root cursor can publish a definition, after checking its body. Cursors
retain their originating type checker and consume the same request budget.

Expose owner-checked dense indices on interned symbols. Assign an index only
after a successful insertion; hits preserve it. Resolution can use these indices
for direct global slots and canonical local-name comparisons, avoiding another
string-keyed hash table. Existing exact-equality and resource policies remain.
The interner identity model already covers fresh insertion and canonical hits;
new executable tests also reject a foreign owner. The type checker model remains scoped
as documented in decision 0030; these cursors are not a new proof of refinement.
