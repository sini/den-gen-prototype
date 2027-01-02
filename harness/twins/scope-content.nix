{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      {
        den,
        igloo,
        config,
        ...
      }:
      let
        p = den.lib.policy;
        mark = x: p.include { nixos.boot.kernelParams = [ "scope-${x}" ]; };
        sameBody = { job, ... }: [ (mark job.name) ];
        read = mode == "read";
        wait = { ready, ... }: [
          (mark "bound")
          (p.include { nixos.environment.etc.scope.text = ready; })
        ];
        default = [
          den.policies.wait
          den.policies.bind
          den.policies.launch
        ];
        extra =
          if mode == "twice" then
            [
              den.policies.left
              den.policies.right
            ]
          else
            [
              den.policies.left
              den.policies.left
            ];
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.hosts.x86_64-linux.other = { };
        den.schema.job.isEntity = true;
        den.schema.job.includes = [ ({ job, ... }: { nixos.environment.etc.job.text = job.payload; }) ];
        den.policies = {
          inherit wait;
          left = sameBody;
          right = sameBody;
          bind = { host, ... }: [ (p.resolve { ready = throw "SCOPE-BINDING"; }) ];
          launch = { host, ... }: [
            (p.resolve.to "job" {
              job = {
                name = "local";
                payload = throw "SCOPE-RECORD";
              };
            })
          ];
          missing = { absent, ... }: throw "SCOPE-ABSENT";
          bad = { host, ... }: throw "SCOPE-SIBLING";
        };
        den.aspects.igloo.includes = default ++ extra ++ [ den.policies.missing ];
        den.aspects.other.includes = [ den.policies.bad ];
        expr =
          if read then
            igloo.environment.etc.scope.text
          else if mode == "record" then
            igloo.environment.etc.job.text
          else if mode == "sibling" then
            config.flake.nixosConfigurations.other.config.boot.kernelParams
          else
            lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "scope-") igloo.boot.kernelParams);
      }
      // (
        if
          builtins.elem mode [
            "read"
            "record"
            "sibling"
          ]
        then
          {
            expectedError = {
              type = "ThrownError";
              msg =
                if read then
                  "SCOPE-BINDING"
                else if mode == "record" then
                  "SCOPE-RECORD"
                else
                  "SCOPE-SIBLING";
            };
          }
        else
          {
            expected = [
              "scope-bound"
              "scope-local"
            ]
            ++ lib.optional (mode == "twice") "scope-local";
          }
      )
    );
in
{
  flake.tests.scopeContent = lib.genAttrs [ "once" "twice" "read" "record" "sibling" ] test;
}
