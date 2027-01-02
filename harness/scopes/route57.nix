{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, config, ... }:
      let
        from =
          if
            builtins.elem mode [
              "other"
              "safe"
            ]
          then
            "second"
          else
            "igloo";
      in
      {
        den.hosts.x86_64-linux = {
          igloo = { };
          second = { };
        };
        den.classes.parcel.description = "custom";
        imports = lib.optional (mode != "empty") { den.aspects.igloo.parcel.allowedTCPPorts = [ 4111 ]; };
        den.aspects.igloo.nixos.networking.firewall.allowedTCPPorts =
          if mode == "force" then lib.mkForce [ 1111 ] else [ 1111 ];
        den.aspects.second.nixos.networking.firewall.allowedTCPPorts = [ 3111 ];
        den.aspects.remote.parcel.allowedTCPPorts = [ 9111 ];
        den.policies.r = { host, ... }: [
          (den.lib.policy.route (
            {
              fromClass = "parcel";
              intoClass =
                if
                  builtins.elem mode [
                    "bad"
                    "safe"
                  ]
                then
                  "missing"
                else
                  "nixos";
              intoPath = [
                "networking"
                "firewall"
              ];
            }
            // lib.optionalAttrs (builtins.elem mode [
              "other"
              "external"
              "empty"
            ]) { sourceAspect = den.aspects.remote; }
          ))
        ];
        den.aspects.igloo.includes = [ den.policies.r ];
        expr =
          lib.sort builtins.lessThan
            config.flake.nixosConfigurations.${from}.config.networking.firewall.allowedTCPPorts;
      }
      // (
        if mode == "bad" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "route from parcel to missing has no such receiver";
            };
          }
        else
          {
            expected =
              if from == "second" then
                [ 3111 ]
              else if
                builtins.elem mode [
                  "force"
                  "empty"
                ]
              then
                [ 1111 ]
              else
                [
                  1111
                  4111
                ];
          }
      )
    );
in
{
  flake.tests.route57 = lib.genAttrs [
    "add"
    "force"
    "external"
    "empty"
    "other"
    "bad"
    "safe"
  ] test;
}
