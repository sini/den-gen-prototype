{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
        reverse = lib.hasSuffix "Reverse" mode;
        duplicate = lib.hasPrefix "duplicate" mode;
        foreign = lib.hasPrefix "foreign" mode;
        broken = lib.hasPrefix "missing" mode;
        get = lib.hasPrefix "direct" mode;
        only =
          if foreign || broken then
            [ "aarch64-linux" ]
          else
            [
              "x86_64-linux"
              "aarch64-linux"
            ];
      in
      {
        den.systems = (if reverse then lib.reverseList else lib.id) [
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
          lib.optional (builtins.elem system only) (
            p.resolve.to "environment" { environment.name = system; }
          );
        den.schema.environment.includes = [ den.policies.publish ];
        den.policies.publish =
          { environment, ... }:
          let
            host = den.hosts.x86_64-linux.igloo;
          in
          if environment.name == "aarch64-linux" && !(duplicate || foreign) then
            throw "UNREAD-ARM"
          else
            [
              (p.resolve.to "host" { inherit host; })
              (p.instantiate host)
            ];
        den.aspects.igloo.nixos.networking.hostName = "known-igloo";
        den.aspects.iceberg.nixos.networking.hostName = throw "HOST-BODY";
        expr =
          if get then
            (builtins.length
              (lib.findFirst (
                x: x.kind == "environment" && x.name == "aarch64-linux"
              ) null den.core.graph.discovery.all).fired
            )
          else
            config.flake.nixosConfigurations.igloo.config.networking.hostName;
      }
      // (
        if get || broken || duplicate then
          {
            expectedError = {
              type = if broken then "EvalError" else "ThrownError";
              msg =
                if broken then
                  "nixosConfigurations"
                else if get then
                  "UNREAD-ARM"
                else
                  "two scopes deliver igloo";
            };
          }
        else
          { expected = "known-igloo"; }
      )
    );
in
{
  flake.tests.placement = lib.genAttrs [
    "two"
    "twoReverse"
    "duplicate"
    "duplicateReverse"
    "foreign"
    "foreignReverse"
    "missing"
    "missingReverse"
    "direct"
    "directReverse"
  ] test;
}
