# Policy effects

The five issue-868 declarations compare contents and preserve duplicates. The harness takes a core path so that mutants
exercise the same declarations; it defaults to `core/kernel.nix`. The Den side of the scope twins uses Den's `denTest`
and the same `requests.nix`. The five issue cases compare against the required values, not against the known losing
behaviour of the four unnamed Den cases.

## Kernel binding

Pass the declared policy names via `policyAt`, keyed by schema kind. The disk twin uses two host-owned disks and two
policies, plus a second host with a same-name disk as a leakage control. The declared disks are the native input. Den's
twin constructs its disks via the existing schema and resolve. This tests activation at those scopes, not dynamic
creation of kinds.

## Placement and outputs

The claims cases are observations of an interim. Of distinct requests of policies for one output on one system the last
stands, with a warning, unless one place holds the others (`contested` in core/kernel.nix; `refused` there refuses
them). Different systems qualify the names. A registration's name never chooses a module contribution.

Positions use the gen-rules `elementAt` clause. A consumer with no handler keeps keyed delivery's unhandled-tag refusal.
Compare `position.nix` (this directory) to `position-today.nix` using the same `placement.nix` cases. At the first
reading ten of twelve matched Den; two stayed recorded differences:

- A true `mkIf` around `mkPolicy` inside a function result delivers the raw mark and the control. Den delivers only the
  control and loses the mark silently. A false one yields only the control on both.
- A literal `__isPolicy` in a returned body fires on Den but is refused here. The explicit constructor works there. Raw
  static policy records work.

The receiver check rejects a second declared host outside the firing row. The `include.at` host twin reads the same user
name as Den.
