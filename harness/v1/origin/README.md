# Admission controls

Use Den 614dec5e templates/ci with admitroads.nix and captures.nix in modules/, roadfile.nix and other-reg at the test flake root, and the input roadsource.url set to path:./other-reg. Override den alone. The 54 expressions in tests.admitroads cover open, deny and allow. Force each result deeply within tryEval and render a caught refusal as REF. Compare against the Den614dec5e column of roads.tsv. The `before` column is the earlier, failing revision of this core.

The native target for each evaluator is Den on Nix. In particular, Lix's identity mapAttrs copy is a separate policy here. The different-file arm must always run its own function. In captures.nix the different-name loop refuses on a closed list, and the open foreign body must give "foreign". The closed foreign arm is a known failure. Den refuses but the two closures from one helper at one name share their visible evidence.

The local two-declaration control lives beside this directory in declared-admission.nix. Both claims of the ambiguous name must refuse with both paths. This differs from Den. Formals.nix records why, including a throwing body that recognition must leave alone.
