{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        parcel = x: { parcel.marks = [ x ]; };
        option = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.classes.parcel.description = "host or user contribution";
        den.aspects.tux = parcel "tux";
        den.aspects.igloo = parcel "igloo" // {
          nixos.options.slot = lib.mkOption {
            type = lib.types.deferredModule;
            default = { };
          };
        };
        den.schema.host.includes = [ den.policies.send ];
        den.policies.send = { host, ... }: [
          (den.lib.policy.route {
            fromClass = "parcel";
            intoClass = host.class;
            path = [ "slot" ];
            collectSubtree = mode != "append";
            reinstantiate = mode == "live";
            appendToParent = mode == "append";
          })
        ];
        expr =
          (lib.evalModules {
            modules = [
              igloo.slot
              { options.marks = option; }
            ];
          }).config.marks;
        expected = lib.optional (mode != "append") "igloo";
      }
    );
in
{
  flake.tests.hostRoute = lib.genAttrs [ "nested" "live" "append" ] cell;
}
