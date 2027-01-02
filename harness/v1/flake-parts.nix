# Evaluate with the same flake-parts-modules template and Den input overridden in each arm.
{ outputs }:
let
  packages = outputs.packages.x86_64-linux;
in {
  host = outputs.nixosConfigurations.igloo.config.system.build.toplevel.drvPath;
  packages = builtins.mapAttrs (_: v: v.drvPath) packages;
}
