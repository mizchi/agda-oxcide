#!/usr/bin/env python3
"""Developer checks. This script is not part of the distributed agx runtime."""

import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def run(arguments, *, expected=0):
    result = subprocess.run(arguments, cwd=ROOT, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
    if result.returncode != expected:
        raise RuntimeError(f"{arguments!r} exited {result.returncode}, expected {expected}\n"
                           + result.stdout)
    return result.stdout


def fixture_manifest():
    manifest = json.loads((ROOT / "tests/_fixtures/manifest.json").read_text())
    if manifest["schema"] != 1 or not manifest["fixtures"]:
        raise RuntimeError("empty or unsupported fixture manifest")
    return manifest["fixtures"]


def fixtures():
    for fixture in fixture_manifest():
        path = ROOT / fixture["path"]
        actual = run(["git", "-C", str(path), "rev-parse", "HEAD"]).strip()
        if actual != fixture["revision"]:
            raise RuntimeError(f"fixture revision mismatch: {fixture['name']}")
        gitlink = run(["git", "ls-files", "--stage", "--", fixture["path"]]).split()
        if len(gitlink) < 3 or gitlink[:2] != ["160000", actual]:
            raise RuntimeError(f"fixture gitlink mismatch: {fixture['name']}")
        if run(["git", "-C", str(path), "diff", "HEAD", "--"]).strip():
            raise RuntimeError(f"modified tracked fixture: {fixture['name']}")
        if run(["git", "-C", str(path), "ls-files", "--others", "--exclude-standard"]).strip():
            raise RuntimeError(f"untracked fixture input: {fixture['name']}")
        for notice, digest in fixture["notices"].items():
            if hashlib.sha256((path / notice).read_bytes()).hexdigest() != digest:
                raise RuntimeError(f"fixture notice changed: {fixture['name']}/{notice}")
        for entrypoint in fixture["entrypoints"]:
            if not (path / entrypoint).is_file():
                raise RuntimeError(f"missing fixture entrypoint: {entrypoint}")
        # Each explicit per-file exception must have a retained notice entry.
        for source in path.rglob("*.agda"):
            content = source.read_text()
            if "SPDX-License-Identifier:" in content:
                name = source.relative_to(path).as_posix()
                if name not in fixture["notices"]:
                    raise RuntimeError(f"unreviewed file-level license: {source}")
        print(f"fixtures: {fixture['name']} revision and notices verified")


def proofs(agda):
    implementations = sorted((ROOT / "src").rglob("*.ml"))
    specifications = sorted((ROOT / "src").rglob("*.agda"))
    if not implementations or not specifications:
        raise RuntimeError("no implementations or proofs discovered")
    for implementation in implementations:
        if not implementation.with_suffix(".agda").is_file():
            raise RuntimeError(f"missing colocated specification: {implementation}")
        if not (ROOT / "tests" / (implementation.stem + "_test.ml")).is_file():
            raise RuntimeError(f"missing module tests: {implementation}")
    for specification in specifications:
        if "--safe" not in specification.read_text():
            raise RuntimeError(f"specification does not declare --safe: {specification}")
        output = run([agda, "--no-libraries", "--ignore-interfaces", "--safe", "--without-K",
                      "-i", str(specification.parent), str(specification)])
        print(output, end="")
    print(f"proofs: {len(specifications)} safe specifications checked; refinement claims remain scoped")


def native():
    help_text = run(["ocamlopt", "-help"])
    if "-extension-universe" not in help_text:
        raise RuntimeError("native checks require OxCaml; use nix develop")
    print("OxCaml " + run(["ocamlopt", "-version"]).strip())
    print(run(["dune", "runtest", "--force"]), end="")


def oracle(agda):
    version = run([agda, "--numeric-version"]).strip()
    for fixture in fixture_manifest():
        if version != fixture["oracle_version"]:
            raise RuntimeError(f"oracle version {version}, expected {fixture['oracle_version']}")
        includes = [argument for path in fixture["include"] for argument in ("-i", path)]
        for entrypoint in fixture["entrypoints"]:
            target = str(Path(fixture["path"]) / entrypoint)
            print(run([agda, "--no-libraries", *fixture["flags"], *includes, target]), end="")
            print(f"oracle: {target} accepted (not an agx compatibility result)")
    owned = "tests/_fixtures/owned"
    print(run([agda, "--no-libraries", "-i", owned, f"{owned}/identity.agda"]), end="")
    rejected = run([agda, "--no-libraries", "-i", owned, f"{owned}/wrong_type.agda"], expected=42)
    if "Bool !=< Nat" not in rejected:
        raise RuntimeError("negative fixture did not fail for the expected type mismatch\n" + rejected)
    print("oracle: owned identity accepted; wrong_type rejected for the expected reason")


def naming():
    for directory in ("src", "tests", "scripts", "docs"):
        for path in (ROOT / directory).rglob("*"):
            if not path.is_file() or "git" in path.relative_to(ROOT).parts:
                continue
            if path.name in ("README.md", "dune") or path.suffix == ".agdai":
                continue
            if not re.fullmatch(r"[a-z0-9_]+(?:\.[a-z0-9_]+)*", path.name):
                raise RuntimeError(f"unaligned filename: {path}")
    print("naming: authored filenames aligned")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("check", choices=("all", "native", "proofs", "fixtures", "oracle", "naming"))
    parser.add_argument("--agda", default="agda")
    arguments = parser.parse_args()
    actions = {"native": native, "proofs": lambda: proofs(arguments.agda),
               "fixtures": fixtures, "oracle": lambda: oracle(arguments.agda), "naming": naming}
    try:
        for name in ("naming", "fixtures", "proofs", "native") if arguments.check == "all" else (arguments.check,):
            actions[name]()
    except (RuntimeError, OSError, KeyError, ValueError) as error:
        print(f"check failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
