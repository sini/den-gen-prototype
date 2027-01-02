{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        child = lib.hasPrefix "child" mode;
        allowed = lib.hasSuffix "Open" mode;
        send = p.mkPolicy "send" (_: [
          (p.route {
            fromClass = if child then "nixos" else "parcel";
            intoClass = "nixos";
            path = [ "slot" ];
            reinstantiate = true;
            appendToParent = child;
            guard = _: allowed;
          })
        ]);
        guest = {
          name = "sable";
          class = "nixos";
          users = { };
          aspect.nixos.marker = "child";
        };
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.classes.parcel.description = "local";
        den.schema.guest = {
          isEntity = true;
          parent = "host";
        };
        den.schema.host.includes = [ (if child then den.policies.open else send) ];
        den.policies.open = _: [
          (p.resolve.to.withIncludes "guest" (lib.optional (mode != "childNoRoute") send) { inherit guest; })
        ];
        den.aspects.igloo = {
          nixos = {
            options.slot = lib.mkOption {
              type = lib.types.deferredModule;
              default = { };
            };
            options.marker = lib.mkOption {
              type = lib.types.str;
              default = "parent";
            };
          };
          parcel.marker = "host";
        };
        expr =
          if mode == "childNoRoute" then
            igloo.marker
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
        expected =
          if mode == "childNoRoute" then
            "child"
          else if !allowed then
            "empty"
          else if child then
            "child"
          else
            "host";
      }
    );
in
{
  flake.tests.childRoute = lib.genAttrs [
    "childOpen"
    "childClosed"
    "hostOpen"
    "hostClosed"
    "childNoRoute"
  ] test;
}
