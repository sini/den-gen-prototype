{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
        say = label: builtins.trace ("ONCE-" + label);
        enter =
          tag: system:
          say tag [
            (p.resolve.to "environment" {
              environment = {
                name = "prod";
                marker = if mode == "clash" then tag else "same";
              };
            })
          ];
        mark = label: p.include { nixos.boot.kernelParams = [ "seen-${label}" ]; };
        read =
          name:
          builtins.filter (lib.hasPrefix "seen-")
            config.flake.nixosConfigurations.${name}.config.boot.kernelParams;
      in
      {
        den.systems = [ "x86_64-linux" ];
        den.hosts.x86_64-linux = {
          igloo = { };
          iceberg = { };
        };
        den.schema.environment.isEntity = true;
        den.schema.host.parent = "environment";
        den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
        den.schema.flake-system.includes = [
          den.policies.left
          den.policies.right
        ]
        ++ lib.optional (mode == "roads") den.policies.left;
        den.policies.left = { system, ... }: enter "left" system;
        den.policies.right = { system, ... }: enter "right" system;
        den.schema.environment.includes = [
          den.policies.publish
          den.policies.optional
        ]
        ++ lib.optional (mode == "roads") den.policies.optional;
        den.policies.publish =
          { environment, ... }:
          say "publish" (
            lib.concatMap (host: [
              (p.resolve.to "host" { inherit host; })
              (p.instantiate host)
            ]) (builtins.attrValues den.hosts.x86_64-linux)
          );
        den.policies.optional =
          {
            environment,
            host ? null,
            ...
          }:
          say "optional" [ (mark "env") ];
        den.schema.host.includes = [ den.policies.local ];
        den.policies.local = { host, ... }: say "local-${host.name}" [ (mark host.name) ];
        expr =
          if mode == "support" then
            map (f: builtins.length f.supports) (
              builtins.filter (f: f.kind == "environment") den.core.graph.discovery.all
            )
          else if mode == "one" then
            read "igloo"
          else
            [
              (read "igloo")
              (read "iceberg")
            ];
      }
      // (
        if mode == "clash" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "two different records";
            };
          }
        else
          {
            expected =
              if mode == "support" then
                [ 2 ]
              else if mode == "one" then
                [ "seen-igloo" ]
              else
                [
                  [ "seen-igloo" ]
                  [ "seen-iceberg" ]
                ];
          }
      )
    );
in
{
  flake.tests.fire = lib.genAttrs [ "one" "both" "support" "clash" "roads" ] test;
}
