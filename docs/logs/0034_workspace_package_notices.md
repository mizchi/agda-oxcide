# 0034: install license notices once per workspace package

Date: 2026-12-09

A full install-target build exposed duplicate LICENSE rules after multiple
components joined each syntax/semantics package. Component-level notice rules
were correct for independent utility packages but collide for public sublibraries
of one package. Move the MIT notice installation to each package root, once per
package. Keep colocated proof installation with each component.

Verify the complete `@all` build, including install targets, alongside native
and source-check tests. Targeted executable builds alone do not cover package
installation rules. The license remains MIT and the original notice is retained;
no third-party notice policy or fixture provenance changes.
