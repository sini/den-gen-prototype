# Architecture of record

> This describes an experimental reference implementation, written by agents and not yet reviewed by people for its
> architecture. It is no commitment of Den. See the README, "What it is for".

This is the design the prototype follows. It states the design and the approved compatibility rulings by their
content. What the prototype has and has not shown is in the README and in `status/PROGRESS.md`; nothing here is a
measurement.

## Den v2 is a native Gen program

Den v2 is itself a Gen program. Its composition root declares Den's domain directly through Gen's published
libraries: hosts, users, memberships, classes, settings, aspects, policy facts, constraints, and the selection of
terminals and outputs. Gen is a set of composable libraries, not a service that Den wraps.

- There is no mandatory adapter: no adapter directory, adapter repository, translation framework, parallel solver or
  second composition engine.
- Ordinary internal Den helpers are extracted only where concrete repetition calls for them.
- Product-specific policy stays in Den and does not move into Gen.

| Den obligation | Expressed through |
|---|---|
| entities, registries, typed fields and defaults | gen-schema instance registries and schema options; gen-merge typed options |
| occurrence addresses and scoped bindings | gen-scope strata and declared identifiers; gen-identity for content identity |
| aspect vocabulary and include positions | gen-aspects aspect schema and key semantics; gen-rules defunctionalization and application |
| dependent policies, suppression and constraints | gen-program bodies, instance declarations and resolution |
| receiver selection, class delivery, forwarding | gen-aspects instances; gen-delivery `project`, `forward`, `realize` |
| authored module bindings and terminals | gen-bind; Den supplies the class and its evaluator |
| output composition | projected class and node results, at Den's usual flake output paths |

## A thin kernel

- Den's core kernel targets at most about 2,000 lines of readable source. That count excludes batteries, tests,
  examples, documentation and generated output.
- A battery (user-aspects, define-user, and the rest) is its own module. Battery-specific logic does not go into
  the kernel, and no generic adapter framework is built to stay inside the bound.
- If a responsibility cannot be expressed through Gen within the bound, it is named with its reason. The kernel does
  not grow silently.

In this repository the kernel is `core/kernel.nix`, with the other files of `core/` and `batteries/`. It imports the
Gen hub's libraries and nixpkgs `lib` as arguments. `entry.nix` is the surface a configuration imports. Together the
code is about 22,300 lines after `nixfmt`, far over the target above; that is known and not solved. `core/den-core.nix` is the earlier
prototype core of about 820 lines; its cells are kept.

## What the core does

One graph per fleet: entities (`core/kinds.nix`) and aspects (gen-aspects) are nodes, containment and `includes` are
edges. In the order of `core/kernel.nix`:

1. **Declarations** are read raw: settings, classes and attributes.
2. **Entities** come from the registries: hosts, homes, users and declared kinds.
3. **Batteries, Den's own aspects and policy rows** are loaded; raw aspects are rewritten before they are loaded, without
   reading an aspect's value to decide what to load.
4. **The instance relation** says what each entity includes: what it reaches, what it accepts from its users, what it
   gives, what is excluded, and what `hasAspect` answers.
5. **Delivery** projects that graph per entity into class modules; content that crosses to another entity is a declared
   route or forward.
6. **Realization** hands each entity's modules to the module system once, and publishes outputs.

Rules the code keeps: the names of a record's attributes must not need the graph (only values such as `hasAspect` and
`settings` may), and nothing that builds the projection may read a policy's effects.

## One graph

- **One engine and one graph.** A single universal graph evaluator (gen-scope) carries resolution. There is one
  node notion; kinds are declared data, and every derived view is a named query result over the same graph.
- **Dependence is derived.** A dependence fact is derived from the declarations unless derivation is proven
  impossible, and a consumed query observes only the declarations it reaches.
- **Bindings are reified relations, and identity is structural.** Identity comes from one structural mint, never a
  joined string. A Den entity's coordinate is a Den-owned structural value (kind, system and name carried as
  structure), alongside Gen's occurrence distinctness.
- **Cycles follow one law.** A cycle is either stratified or refused by name.

## Component boundaries

- **The boundary is the evaluation, not the repository.** A sibling library at a different pin is a foreign
  evaluation.
- **A boundary is the node's fail-closed floor.** It is a structural mark compiled into every query. Queries
  narrow and never widen.
- **Two class concepts.** The delivery class (where content is realized) and the share class (how content is
  shared) are distinct.
- **Gen does not prescribe terminology.** A framework brings its own vocabulary map, adapter and witness patterns.
  Den's vocabulary (aspects, hosts, homes, batteries) is Den's.
- **Oracles belong to the ci module.** A library's test graph is separate from its dependency graph.

## Approved compatibility rulings, by content

- **Den today is a rebuttable presumption.** Den today's observable behaviour is the default for Den v2's delivered value.
  A divergence is classified on evidence, and a divergence classified as a v1 defect must pass a gate.
- **The v1 contract is kept, with one removal.** Den v2 preserves Den today's observable contract, except for the
  approved removal of `meta.handleWith`. nix-effects is removed entirely.
- **Positional authority belongs to the substrate; priority belongs to the module system.** Ordering by position
  is the substrate's. `mkDefault`, `mkForce` and the rest of the priority algebra are the module system's, resolved
  where the contributor is.
- **Own-class content is always delivered in pre-order.** This uses the existing Gen routes and an internal role.
  There is no reserved public class name, so a user class named like the internal role still works.
- **Home model.** A home-scoped registry user, plus a membership per host.
- **Shared-role Home Manager content is delivered by receiver inclusion.** v1's occurrence, order and provenance
  are kept, and content is not copied per user.
- **One target, one build** (core/targets.nix). What `policy.instantiate` asks for is a target, apart from the output it is published at.
  An entity with the builder and the `pkgs` it was registered with is one target, whoever asks and under however many names; a request with a
  builder of its own, or for no entity, is its policy's. One policy reached at several places asks once, and is applied in the highest of them.
  Where its header names what only some of them bind (`job ? null`), it asks for two things.
  Gen joins what the askers bring and calls the builder once. Who asks for a host from below it, from its job, its user or an isolated scope,
  brings what stands at his place into that one build, so the host's own output has it too. Who asks from above, or from another host, adds nothing.
  - Two targets at one output, two hosts as well, are refused by name when that output is read, and never when outputs are listed. Den keeps the last by name.
  - Where each of them gives a part, each says so at its request: `contributionType = lib.types.lazyAttrsOf lib.types.raw;`, or the type the
    part has. Gen's types fold the parts. Without it a result is one finished thing, whatever it looks like.
  - Two systems share one output as `<name>@<system>` only where the requests say their systems.
  - What builds an entity everywhere is set at the entity. A policy that replaces it builds something else, and needs an `intoAttr` of its own.
  - A policy that takes its scope whole (`c:`, `args@`) is applied where it stands highest: what its builder reads of a lower scope is not read.
    Name it in the header, or give the parts a type.
  - A policy that places an entity and hands over a changed record (`resolve.to "host" { host = h // { … }; }`, and so a home, a user or a kind of
    your own) says more of that entity: all that stands there reads it, the registry does not. Two policies may change unlike fields; one field with two values is refused where it is read. Other `users` are refused.
  - A `pkgs` whose package was replaced through `mapAttrs` inside it cannot be told from the entity's own; merge with `//`, or set it at the home.
- **User-record demand is scope-local and lazy.** A user record's fields are validated in the scope that consumes
  them, with ordinary named errors. Fleet-wide validation is an explicit inspection, run only when asked for.
  - This differs from v1 on purpose: an invalid record no longer refuses outputs that never read the invalid field.
- **Constraints are written as policies.** Ordinary constraints run on the cheap ordered fold. The dependent policy
  machinery (gen-program) is used only where a conflict or an unknown earns its cost.
- **The engine constrains nothing in production.** Depth figures are benchmark acceptance bounds, not runtime
  limits.
- **Entry and release are separate gates.** A release requires parity with nixpkgs. Parity with Den today is open, and this
  prototype claims neither gate.

## When two things that policies bring are one

The declaration is the identity: the provider prefix and the path a policy or an aspect is declared at, and the name it bears. One
declaration arrives once at each entity, by however many roads; a policy written in place is known by its place. Another path, prefix
or name is another one, and both arrive. No content and no function is compared, so two values of one origin, path and name are one
whatever they hold (a changed copy that kept its name, the same declaration of a second evaluation): where two of
them meet at one entity the first reached stays, and nothing says so. An entity that reached one of them has that one. The way out is a name of its own (`den.aspects.b // { name = "bb"; }`) or another provider prefix. `core/same.nix`
decides it, `harness/kernel/same.nix` and `harness/twins/same.nix` show it.

What a call of an aspect gives is known by the aspect and what it was called with (`core/occurrence.nix`). Equal calls are
one thing, listed or brought by a policy, and an exclude of one takes its equals. A text says what it says, whatever store
object it stands for; but in delivery two calls are one only where they stand for the same store objects, and otherwise
both arrive, so none that a content needs is lost. A call with an argument that Gen's identity cannot read, a function or
an entity, is one of its own.

### One settled graph

Policies can create scopes, place hosts and give users, so the core reads twice: a first graph finds what they create, and
one settled graph holds all of it, for every host. What was read of a host in the first is taken over, unless a policy
brings something that may ask for a user it gave, or the two graphs do not read one tree: an exclude that a policy hands
over is known only after the first, and puts an aspect behind a condition for everybody who holds it.

### Guest identity and demand

A guest without an explicit identity occupies one position under its parent, named by its kind and name.
A creator is a policy declaration and an item in its firing. Reaching that item along two paths still gives
one creator. When two creators meet at one position, the kernel compares their records only when the position
is read. Equal inert records join their contributions. Different records or closures raise an error naming
the creators. Item numbers start at zero.

An explicit `id_hash` declares that records bearing it are one. The first record reached stays and the kernel
does not compare their contents. Omit the hash to use the position rule, or give distinct identities distinct hashes.

A guest's aspect may declare policies and provide content to others. Reading its head is necessary to discover
those effects. A throw in the whole aspect stops its own parent while a sibling host still serves. A throw in
a class or slot stays dormant until that content is read.

## Where the prototype stands against this design

`core/kernel.nix` implements excludes by position and `hasAspect`. An exclude or a position it does not support yet is
refused by name. Open items:

- **Cost.** A further host costs the same however many there are, also where policies place them. A further policy costs
  more than in Den. An exclude that a policy hands over with a host, a home or a scope makes the core read every host's
  place twice (`sameTree`).
- **Two engines.** The core settles itself which policies and excludes stand (`core/decide.nix`). Gen's own settlement is
  meant to take that over.
- **Size.** The kernel is far over its target.
- **Coverage.** It does not pass all of Den's test suite; see the README.
- **Label spelling** and **functor-of-functor values** are open in the earlier core (`core/den-core.nix`): it labels a
  definition `den:<class>@<path>` where Den today writes `<class>@<path>`.
- Hosts whose policies query one another through registry closures in a ring meet the evaluator's own infinite
  recursion, as in Den.
