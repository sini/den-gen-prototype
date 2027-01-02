{ denTest, lib, ... }:
let
  test =
    label:
    let
      mode = lib.removeSuffix "Reverse" label;
    in
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
      in
      {
        den.systems = (if lib.hasSuffix "Reverse" label then lib.reverseList else lib.id) [
          "x86_64-linux"
          "aarch64-linux"
        ];
        den.hosts.x86_64-linux.igloo = { };
        den.hosts.aarch64-linux.iceberg = { };
        den.schema.environment.isEntity = true;
        den.schema.host.parent = "environment";
        den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
        den.schema.flake-system.includes = [ den.policies.create ];
        den.policies.create =
          { system, ... }:
          lib.optional (system == "aarch64-linux" && mode != "none") (
            if mode == "throwing" then
              throw "FOREIGN-SYSTEM"
            else
              p.resolve.to "environment" { environment.name = "foreign"; }
          );
        den.schema.environment.includes = [ den.policies.publish ];
        den.policies.publish =
          { environment, ... }:
          let
            host = den.hosts.x86_64-linux.igloo;
          in
          [
            (p.resolve.to "host" { inherit host; })
            (p.instantiate host)
          ];
        expr = config.flake.nixosConfigurations ? igloo;
      }
      // (
        if mode == "publish" then
          { expected = true; }
        else
          {
            expectedError = {
              type = "EvalError";
              msg = "nixosConfigurations";
            };
          }
      )
    );
in
{
  flake.tests.foreignSystem = lib.genAttrs [
    "none"
    "publish"
    "throwing"
    "noneReverse"
    "publishReverse"
    "throwingReverse"
  ] test;
}
