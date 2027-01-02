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

These are my own counts, with the Gen pin in `flake.lock` (hub `4683344e`). Den here is denful/den at `9b466200`.
Nobody else has reproduced them.

- **Den's own test suite:** 2,933 of its 3,987 cells pass on Nix, read on 2 January 2027 on this core's code, with
  every cell of the inventory read once (`harness/suite/inventory/`).
- **Three evaluators:** the cells of `harness/kernel/keys.nix` and the programs of `harness/fleet/` read the same on Nix,
  Lix and Determinate Nix. I counted Den's suite on Nix alone.
- **Two real configurations:** a standalone home, exactly as published, and one NixOS host give Den's result except for
  list order. The host runs with small changes to its configuration; one of them is that it lists the two batteries by
  which it takes what its users write for it. I compare it with the Den that it pins.
- **Size:** about 22,300 lines after `nixfmt` over the core, its batteries and the entry, without the earlier core. That is
  known to be far too much.
- **Cost:** what one more host costs no longer grows with the number of hosts, where hosts are placed by policies. One
  more policy still costs more than in Den, from 1.5 times for one that includes to 7 times for one that binds a name or
  excludes. If a policy hands over a host, a home or a scope with an exclude of its own, every host's place is read twice:
  31 % more work (thunks) for the names of 64 hosts. I expect that to go when Gen settles the policies.

**Excludes and `hasAspect` are in this core.** An exclude acts below the place it is written at: on a host, a home, a
user, a kind or the root, for the entity and all it contains; on a role, for what is reached through that role. What
another route brings stays. `hasAspect` answers from the same graph that delivers.

**Five cells of Den's suite read otherwise on purpose.** `hasAspect` says whether an aspect is in the entity's graph, not
whether content lands at the host, so an aspect that a user lists is there for his host. `host.hasAspect.forClass` asks
the other question.

- `hasaspect-lands-in-class.test-end-state-p4-user-includes`, `-p5-user-at-host`, `-p6-nested-host-key` and
  `-p9-schema-user-includes`
- `hasaspect-lands-in-class-cases.test-end-state-registry-form-unchanged-finalized-query-agrees`

Other differences kept on purpose are in `harness/accepted.json` and `harness/membership/surface.json`, and beside Den's
answer in `harness/kernel/keys/answers.json` (`core` and `den`).

**Known faults that say nothing.** The configuration evaluates, and something is missing or wrong:

- A user whom a policy gives because of another user that a policy gave is missing, with what he brings the host.
- A policy that gives a user and also brings a policy that gives one loses the second user.
- A user given by a policy that stands at another user alone has no home.
- What `den.default` brings through two policies is in no user's home.
- An exclude inside an aspect that is handed over with a host's record has no effect.
- An exclude that a given user's own aspect says takes effect in his home, and not in what his host gets from him.
- An exclude that a policy says inside a role does not reach what stands beside that role. Den's does.
- `hasAspect` is false for a changed copy of an aspect, whose content is there, as soon as another host excludes the
  original.
- A plain function of the configuration that gives a named aspect, listed twice with texts that differ only in their store
  dependency, arrives once, and the dependency can be lost. So it is in Den.
- The optional argument of a class module never sees a name that a policy gives; a required one does.
- A function inside a function of a declared aspect, where a host has several jobs, can arrive for one job alone.
- A class module of a job that was opened with a changed host reads the old record.
- A declared host that no policy placed, beside placed ones, is still heard by whoever collects attributes.

**Known faults that stop.** Den serves these, and here they end in an error:

- A class module at a user cannot take a name that a policy gives at that user: "attribute missing".
- A declared user's policy that gives a user from a name given there recurses where hosts ask `hasAspect`.
- A host that a policy invents by copying a declared record without its `id_hash` stops the evaluation.
- An aspect made of two functions, with a class written with `mkMerge`, can stop with "attribute 'host' missing".
- `provides.<name>` with a class that an aspect or a namespace declares for itself.
- A policy that brings itself is refused in some programs that Den serves.
- An exclude of a policy written in a host's `excludes` is refused by name, and so are other forms it does not support
  yet.

**How often a thing arrives:**

- Two equal calls of an aspect arrive once. Where their texts stand for different store objects both arrive, so that no
  dependency is lost; Den delivers one.
- Two equal calls with a package as argument both arrive; in Den one does.
- List order is not promised; contents are.

These lists are what I know of, not all there is: many of Den's cells fail or are refused, and `harness/open.json` names
some of the missing pieces. `meta.handleWith` is removed and refused by name.

`core/den-core.nix` is the earlier, smaller prototype core. It labels definitions `den:<class>@<path>`, and a functor of
a functor passes silently at several sites there. `status/PROGRESS.md` was generated for a source with that core: read it
for that core only.

## How to run

### Quick: one host on this core (no build)

```sh
git clone https://github.com/sini/den-gen-prototype && cd den-gen-prototype
nix --extra-experimental-features 'nix-command flakes' eval --raw \
  ./examples/minimal-flake#nixosConfigurations.igloo.config.system.build.toplevel.drvPath
```

This evaluates one host with one user through `core/kernel.nix` to a real NixOS system, and prints its derivation.

- It builds nothing.
- It needs no credentials, no extra substituters and no change to the lock.
- No minimum Nix version is promised.

### The earlier core

These read the earlier, smaller prototype core (`core/den-core.nix`), kept for history (flakes enabled):

```sh
# one host and one member: the host's values and their definition labels
nix eval .#examples.igloo.summary --json
```

Tested with Nix 2.36.0. An independent anonymous cold test ran it with Nix 2.35.6.

```sh
# the same fleet on the labels-k4 variant (Den today's label spelling)
nix eval .#examples.igloo-labels-k4.summary --json

# one cell
nix eval --json '.#cells.sites."den-core-isDen-functor"'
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
