# Architecture of record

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

In this repository the kernel is `core/den-core.nix`, a single function of about 820 lines. It imports nothing: the
Gen libraries and nixpkgs `lib` arrive as arguments (`harness/lib.nix`), so the same file runs against whatever Gen
revision the flake pins.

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
- **Instantiation order is a stable layer order.** When several instantiate specs publish the same output path on
  one system, Den keeps one and warns. An entity's own authored instantiation outranks a policy's re-instantiation of
  the same entity.
- **User-record demand is scope-local and lazy.** A user record's fields are validated in the scope that consumes
  them, with ordinary named errors. Fleet-wide validation is an explicit inspection, run only when asked for.
  - This differs from v1 on purpose: an invalid record no longer refuses outputs that never read the invalid field.
- **Constraints are written as policies.** Ordinary constraints run on the cheap ordered fold. The dependent policy
  machinery (gen-program) is used only where a conflict or an unknown earns its cost.
- **The engine constrains nothing in production.** Depth figures are benchmark acceptance bounds, not runtime
  limits.
- **Entry and release are separate gates.** A release requires parity with nixpkgs. Parity with Den today is open, and this
  prototype claims neither gate.

## Designed, not implemented in this prototype

- **One lazy graph for build, hasAspect and positional excludes.** The design under way serves the build, hasAspect
  queries and positional excludes from one lazy graph, using existing Gen functions. It is not implemented in
  `core/den-core.nix`.
- **Positional excludes.** These are an approved design. They are NOT implemented in `core/den-core.nix`, which
  has no exclude support, and no cell in this repository exercises them.
- **hasAspect.** `core/den-core.nix` has no hasAspect reader, and no cell here exercises one.
  - A prototype that reads hasAspect with its own reader is a comparison baseline only, to be replaced by the
    unified-graph reading. It is not this architecture.
  - The shared-graph hasAspect proof is a separate experiment, not accepted core.

## Where the prototype stands against this design

`status/PROGRESS.md` is generated from this repository's own cells and is the only status claim the repository
makes. The README lists what is and is not shown. Open design items:

- **Label spelling.** `core/den-core.nix` labels a definition `den:<class>@<path>`. The separate variant
  `core/variants/labels-k4.nix` labels it as Den today does (`<class>@<path>`), and the Den-today comparison cells check that
  variant against Den today. The two cores are not merged. Which spelling the kernel adopts is an open decision.
- **Functor-of-functor values.** In `core/den-core.nix`, a functor whose value is itself a functor passes through
  silently at the seven `isFunction` sites other than the class key.
