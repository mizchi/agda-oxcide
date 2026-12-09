# 0003: align filenames and deliver directly to main

Date: 2026-12-09

The owner requested aligned filenames and explicitly authorized frequent direct
pushes to `main`. Use lowercase snake_case for authored filenames, preserving
standard names such as README.md, AGENTS.md, and build-system-required names.
Implementation, interface, and Agda specification share their module basename;
tests add `_test`. Numbered decision logs use the same snake_case convention.
Upstream fixture filenames are preserved unchanged.

Use Conventional Commits, run relevant local checks, push small completed changes,
and inspect CI for the pushed revision. Direct pushes do not establish correctness
by themselves. Toolchain bootstrap and package compatibility remain separate gates.
