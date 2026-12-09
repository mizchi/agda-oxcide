#!/bin/sh
set -eu

oxcaml=oxcaml-compiler.5.4.0-ox9
dune=dune.3.22.2+ox
ocamlformat=ocamlformat.0.29.0+ox

if ! opam switch list --short >/dev/null 2>&1; then
    opam init --bare --no-setup --yes
fi
if [ ! -f _opam/.opam-switch/switch-config ]; then
    opam switch create . --yes --no-switch --assume-depexts --packages="$oxcaml" \
        --repos=ox=git+https://github.com/oxcaml/opam-repository.git,default
fi
opam install --switch=. --yes --assume-depexts "$oxcaml" "$dune" "$ocamlformat"
