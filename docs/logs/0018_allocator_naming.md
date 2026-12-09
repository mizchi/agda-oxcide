# 0018: name the byte allocator explicitly

Date: 2026-12-09

The owner found `bump` unclear and requested `allocator`, with `alloc` also
acceptable. Choose the descriptive `allocator` consistently for the directory,
implementation, interface, Agda model, test, public module, diagnostics, and current
module documentation. Retain the existing implementation and behavior; do not add
a legacy alias before any public API has been released. Earlier decision logs
retain their historical names and measurements.
