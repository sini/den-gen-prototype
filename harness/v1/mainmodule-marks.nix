# Copy both mainmodule-marks files into templates/ci/modules/native-twins/.
# Compare each side separately to the captured Den 614dec5e marks.
{ denTest, lib, ... }:
let
  original =
    (import ../deadbugs/mainmodule-matches-host.nix { inherit denTest lib; })
    .flake.tests.mainmodule-matches-host;
  marks = builtins.fromJSON (builtins.readFile ./mainmodule-marks.json);
in
{
  flake.tests.mainmodule-values = lib.mapAttrs (name: expected: {
    expr = {
      main = original.${name}.expr;
      built = original.${name}.expected;
    };
    expected = {
      main = expected;
      built = expected;
    };
  }) marks;
}
