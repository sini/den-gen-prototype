# Den's own suite (templates/ci of denful/den), one derivation name per cell: its verdict by evaluation alone. A cell that
# expects an error is only a candidate here; harness/suite/run.zsh reads its message.
tests: let
  system = "x86_64-linux";
  nixUnitOnly = prefix:
    builtins.match ".*-nix-unit" (builtins.head (builtins.match "([^.]*).*" prefix)) != null;
  mkDrv = name: derivation {
    inherit name system;
    builder = "/bin/sh";
    args = ["-c" "echo > $out"];
  };
  go = prefix: v:
    if v ? expr && nixUnitOnly prefix then
      mkDrv ("NIXUNIT-" + builtins.replaceStrings ["." "'"] ["-" "_"] prefix)
    else if v ? expr then
      let
        hasExpected = v ? expected && !(v.expected ? undefined);
        hasExpectedError = v ? expectedError && !(v.expectedError ? undefined);
        tag =
          if hasExpected then
            if v.expr == v.expected then "PASS_EQ" else "FAIL_EQ"
          else if hasExpectedError then
            if !(builtins.tryEval (builtins.deepSeq v.expr null)).success then "PASS_ERR_TRYEVAL" else "FAIL_ERR"
          else
            "PASS_BARE";
        name = builtins.replaceStrings ["." "'"] ["-" "_"] prefix;
      in
      mkDrv "${tag}-${name}"
    else if builtins.isAttrs v then
      builtins.mapAttrs (k: go (if prefix == "" then k else "${prefix}.${k}")) v
    else
      mkDrv "SKIP";
in builtins.mapAttrs (k: go k) tests
