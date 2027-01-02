{ denTest, lib, ... }:
let
  test =
    label:
    let
      mode = lib.removeSuffix "Reverse" label;
    in
    denTest (
      {
        den,
        config,
        igloo,
        ...
      }:
      let
        p = den.lib.policy;
        bad = if mode == "own" then "x86_64-linux" else "aarch64-linux";
      in
      {
        den.systems = (if lib.hasSuffix "Reverse" label then lib.reverseList else lib.id) [
          "x86_64-linux"
          "aarch64-linux"
        ];
        den.hosts.x86_64-linux.igloo = { };
        den.hosts.aarch64-linux.iceberg = { };
        den.schema.environment.isEntity = true;
        den.schema.flake-system.includes = [ den.policies.open ];
        den.policies.open =
          { system, ... }:
          if system == bad && mode != "safe" then
            throw "SYSTEM-${system}"
          else
            [ (p.resolve.to "environment" { environment.name = "prod-${system}"; }) ];
        den.aspects.igloo.nixos.networking.hostName = "read-igloo";
        den.aspects.iceberg.nixos.networking.hostName = "read-iceberg";
        expr =
          if mode == "get" then
            config.flake.nixosConfigurations.iceberg.config.networking.hostName
          else
            igloo.networking.hostName;
      }
      // ({ expected = if mode == "get" then "read-iceberg" else "read-igloo"; })
    );
in
{
  flake.tests.crossSystem = lib.genAttrs [
    "safe"
    "other"
    "get"
    "own"
    "safeReverse"
    "otherReverse"
    "getReverse"
    "ownReverse"
  ] test;
}
