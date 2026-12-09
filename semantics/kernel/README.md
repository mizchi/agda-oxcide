# Dependent checking kernel

Check a predicative dependent function calculus with explicit/implicit Pi types,
lambda abstraction, application, de Bruijn variables, and previously checked
globals. Universes are stratified and noncumulative. Bidirectional checking
separates inferable terms from lambdas that require an expected function type.

Opaque expected-type cursors let elaborators and proof assistance inspect
visibility and open dependent codomains using the same semantic closures. Only
the original closed root can publish a definition after its body is checked.

Evaluation uses shared closures and environments. Conversion compares semantic
values, including function eta, without generating text or eagerly normalizing
the whole module. Global lookup reads already checked semantic values. A global
is published only after annotation formation, body checking, and evaluation
succeed. Self and forward references are unavailable; recursive definitions need
a future termination checker. No postulates or trusted unchecked globals exist.

Reduction, checking, conversion, and quotation share request fuel and depth
limits. Global count is also bounded. These limits are not a preemptive timeout
or a bound on total resident memory. Normalization first checks its input.

The safe specification establishes dependent identity examples and a universe
successor law. It does not prove the OxCaml checker sound, complete, or equivalent
to Agda. Data, records, metas, universe polymorphism, cubical primitives, and the
rest of Agda are not implemented in this kernel slice. Those features must not be
silently accepted by a surface service.
