{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        send = p.mkPolicy "send" (_: [
          (p.route {
            fromClass = "nixos";
            intoClass = "nixos";
            appendToParent = true;
            path = [ "slot" ];
            reinstantiate = true;
            guard = _: mode != "closed";
          })
        ]);
        guest = {
          name = "sable";
          class = "nixos";
          users = { };
          aspect.nixos.marker = throw "DEMAND-GUEST";
        };
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.schema.guest = {
          isEntity = true;
          parent = "host";
          isolated = true;
        };
        den.schema.host.includes = [ den.policies.open ];
        den.policies.open =
          { host, ... }:
          lib.optional (mode != "refuse") (p.resolve.to.withIncludes "guest" [ send ] { inherit guest; });
        den.aspects.igloo.nixos = {
          options.slot = lib.mkOption {
            type = lib.types.deferredModule;
            default = { };
          };
          config.boot.kernelParams = [ "kept" ];
        };
        expr =
          if mode == "unread" then
            builtins.elem "kept" igloo.boot.kernelParams
          else
            (lib.evalModules {
              modules = [
                igloo.slot
                {
                  options.marker = lib.mkOption {
                    type = lib.types.str;
                    default = "empty";
                  };
                }
              ];
            }).config.marker;
      }
      // (
        if mode == "read" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "DEMAND-GUEST";
            };
          }
        else
          { expected = if mode == "unread" then true else "empty"; }
      )
    );
in
{
  flake.tests.demand = lib.genAttrs [ "unread" "refuse" "closed" "read" ] test;
}
