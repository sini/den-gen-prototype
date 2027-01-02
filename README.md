# den-gen-prototype

> **EXPERIMENTAL.** This is a feasibility prototype of Den built as a native Gen program. It is not Den, not a
> release, and not integrated into Den or any Gen library. I claim no parity with Den today.

[Den](https://github.com/denful/den) today runs on its nix-effects kernel. This repository tries the same
configuration surface on [Gen](https://github.com/sini/gen) instead. Every Gen input is pinned to a public revision.

## What it is for

This is a proof of a construction, not the final one. Agents wrote all of it, and it has had no formal human
architecture review. I use it to look for the best architecture for Den on Gen, and to find out how that behaves, what
it costs and where the gaps are.

I will most likely not ship it as Den's next version, but use it as a reference implementation for the actual Den
rewrite. That work starts with a human-led architecture review, which may take this design as it is, in part, or choose
another.

## What is here

| path | what |
|---|---|
| `core/kernel.nix` and `core/` | the core: Den's entities, aspects, policies, excludes and `hasAspect` on Gen |
| `batteries/` | Den's batteries, one module each |
| `entry.nix`, `den-lib.nix`, `default.nix` | the surface a configuration imports, and `den.lib` |
| `core/den-core.nix`, `core/history/`, `core/variants/` | the earlier, smaller prototype core and its variants, kept for their cells |
| `harness/` | cells, seeded mutants, Den-today twins and scorers; `harness/suite/` runs Den's own test suite on this core |
| `examples/` | a synthetic host on the earlier core, and example flakes on `core/kernel.nix` |
| `fixtures/` | an acceptance fixture, a Den test module (`NOTICE`) |
| `status/` | the contract table and an older progress report |
| `docs/ARCHITECTURE.md` | the design, and what the core does |

## Where it stands

These are my own counts, with the Gen pin in `flake.lock` (hub `4683344e`, gen-aspects `6a17c217`). Nobody else has
reproduced them, and nobody has given this version an independent reading.

- **Den's own test suite:** 2,963 of 4,099 cells pass on Nix, read on 2 January 2027 on this core's code. The code here
  is four small commits after that count.
- **Size:** about 15,500 lines over all code files of the core and its batteries. That is known to be too much.
- **Cost:** with hosts placed by policies, the cost still grows with the number of hosts. A repair is built and being
  merged.
- **Two real configurations:** a standalone home, exactly as published, and one NixOS host, with small workarounds,
  give Den's result except for list order.

**Known faults and limits:**

- Many of Den's cells fail or are refused. `harness/open.json` names some of the missing pieces; it is not a complete
  list. Differences kept on purpose are in `harness/accepted.json` and `harness/membership/surface.json`.
- Some unsupported forms are refused by name, mostly excludes on a role, a user or an aspect written in place.
- A cell that reads another value than Den's, with no error, is possible and some are known.
- `examples.entry` does not evaluate: a class written in a namespace reads back wrapped.
- A class that an aspect declares for itself is not known, and nothing says so.
- An exclude that names the result of a call takes nothing, and nothing says so.
- An exclude of an aspect does not take its nested aspect when that is named `settings`, nor an edited copy of a nested
  aspect, and nothing says so.
- List order is not promised; contents are.
- `meta.handleWith` is removed and refused by name.
- The earlier core (`core/den-core.nix`) labels definitions `den:<class>@<path>`, and a functor of a functor passes
  silently at several sites there.

`status/PROGRESS.md` was generated for an older source, whose core was `core/den-core.nix`. Read it for that core only.

## How to run

### Quick: the example (no build)

```sh
git clone https://github.com/sini/den-gen-prototype && cd den-gen-prototype
nix --extra-experimental-features 'nix-command flakes' eval .#examples.igloo.summary --json
```

This evaluates one host and one member through the earlier core (`core/den-core.nix`) to a real NixOS system. It
prints the host's values and their definition labels.

- It builds nothing.
- It needs no credentials, no extra substituters and no change to the lock.
- Tested with Nix 2.36.0. An independent anonymous cold test ran it with Nix 2.35.6. No minimum version is promised.

Other quick reads (these assume flakes are enabled):

```sh
# the same fleet on the labels-k4 variant (Den today's label spelling)
nix eval .#examples.igloo-labels-k4.summary --json

# one cell
nix eval --json '.#cells.sites."den-core-isDen-functor"'
```

An example flake on `core/kernel.nix` (one host, one user):

```sh
nix eval --raw ./examples/minimal-flake#nixosConfigurations.igloo.config.system.build.toplevel.drvPath
```

### Optional: the progress report (may compile two Nix implementations)

The generator covers the cells of the earlier core. I have not run it on this revision.

```sh
nix run .#progress
```

This regenerates `status/PROGRESS.md`. It runs every cell under three evaluators, built from the pinned gen-harness
(`.#evaluators`): Nix 2.36.0, Lix 2.96.0 and Determinate Nix 3.24.3.

**Cold cost.**
- Lix 2.96.0 and Determinate Nix 3.24.3 are not on cache.nixos.org, and this flake declares no `nixConfig`. On the
  default substituters, a cold run therefore compiles both implementations from source.
- Estimate, not measured: from tens of minutes to over an hour, depending on the machine.

To avoid compiling, choose one of these:

- **Opt in to the projects' own caches.** These are the caches the pinned gen-harness's CI uses. Add them yourself
  to your nix.conf (as a trusted user):

  ```
  extra-substituters = https://cache.lix.systems https://install.determinate.systems
  extra-trusted-public-keys = cache.lix.systems:aBnZUw8zA7H35Cz2RyKFVs3H4PlGTLawyY5KRbvJR8o= cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM= cache.flakehub.com-4:Asi8qIv291s0aYLyH6IOnr5Kf6+OF14WVjkE6t3xMio=
  ```

  These values are quoted from gen-harness's `.github/workflows/evaluators.yml` at the pinned revision. Whether each
  cache holds these exact builds was not checked here.
- **Use evaluators you already have.** Set `DGP_EVALUATORS` to a directory holding `nix/`, `lix/` and `determinate/`,
  each with `bin/nix` and `nix.conf`.

**What the run fetches.** The pinned public inputs (Gen, gen-harness, nixpkgs, Den), and Den's own test inputs for
the Den-today comparison.

**Exit codes.**
- 0: every cell, control and seeded mutant reads as expected under all three evaluators.
- 1: any of them reads otherwise.
- 2: anything could not be measured.

**What the report records.** The measured source, the input revisions and the evaluator versions, and nothing that
varies between runs. The measured source is the last test-relevant commit, so report-only commits (the report itself,
README, docs, LICENSE, fixtures/NOTICE) do not change it. Regenerating at that commit gives the same report.

## License

This repository is MIT licensed (`LICENSE`), except for what follows other projects:

- Parts are adapted from Den, under the Apache License 2.0 (`fixtures/LICENSE-den`). `NOTICE` lists them.
- Parts are adapted from Gen (MIT); Gen's notice is in `LICENSE`.
