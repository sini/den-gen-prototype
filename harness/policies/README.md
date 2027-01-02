# Policy cells: one decision at every place

`cells/` are modules for Den's own test fixture (`denTest`); each is read by delivery and by a question the host's module asks
(`x-has-*`), or by a sheet built from the place. `witnesses.tsv` holds the one right answer of each, with its ground.
`cells/cp.nix` says who has what on two hosts with three users: the findings, the seven differences from Den (Den's answer beside ours,
as `den`), rings, and what an exclude can name wherever one is said (`apart`: each host and home read by itself, so a refusal on one shows
what the others have). `cells/sys.nix` reads what no host's module shows: the packages of two systems, and sheets
built below a host. `cells/homes.nix`: what functions in a list give to
homes without a host. `cells/named.nix`: a scope that bears an aspect's name. `cells/target.nix`: what is asked to be
built from several places, and custom results by their types, with Den's answer beside each of ours. `cells/record.nix`: who reads
a host's record that a policy hands over changed, and
`cells/handed.nix` the same of a user, a home and a declared kind. `cells/meet.nix`: who asks from a host's function of its users, and from opened
scopes, at a host that was handed over changed too. `cells/provides.nix`: what a
host provides to its users by a function, with and without names. `programs/unnamed.nix` is the case everything rests on, on Gen alone: a rule without a name, inside what a rule brings.

- `score.py <readings.jsonl>` compares, and says NOT MEASURED for a cell that was not read.
- `count.zsh <tree>` counts how often policies and aspect functions are applied, and reads the headers of `unit.nix`.
- `builds.zsh <fixture flake> <tree>` counts how often a builder runs: once for one target. The mutant `again` shows only here.
- `mutants.py <copy of core/> <mutant>` takes one duty away (gen-program's model, what it supplies, gen-aspects' cuts, its readings, ...).
  Each turns cells red. `open` (what is open above is unknown below) shows only where a user is read without his host: the four `ring-user` cells.
- One rule for excludes (core/decide.nix): what an exclude in force names and Gen's walk cannot leave out is looked for by the reading itself; what nothing could find is refused by name; what was written in place is told of.
