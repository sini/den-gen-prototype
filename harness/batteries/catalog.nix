{ h, denSrc, ... }:
let
  lib = h.np;
  den = import denSrc;
  inputs = {
    self = { };
    inherit den;
    nixpkgs.lib = lib;
  };
  old =
    (lib.evalModules {
      specialArgs = { inherit inputs; };
      modules = [ den.flakeModule ];
    }).config.den;
  native = import ../../batteries/registry.nix {
    inherit inputs lib;
    inherit (h.r.aspects) pathKey;
    aspects = { };
  };
  info = x: {
    kind = builtins.typeOf x;
    fn = lib.isFunction x;
    name = x.name or null;
    origin = x.meta.aspect-chain or [ ];
  };
  view = d: {
    names = map (key: builtins.attrNames d.${key}) [
      "_"
      "provides"
      "batteries"
    ];
    base = builtins.mapAttrs (_: info) d.batteries;
    calls =
      let
        b = d.batteries;
      in
      builtins.mapAttrs (_: info) {
        tty = b.tty-autologin "root";
        vm = b.vm-autologin "guest";
        shell = b.user-shell "fish";
        user = b.user-aspects {
          users = [
            "z"
            "a"
            "z"
          ];
        };
        mutual = b.mutual-provider { };
        unfree = b.unfree [
          "x"
          "y"
        ];
        insecure = b.insecure [
          "z-1"
          "a-1"
          "z-1"
        ];
        attr = b.user-attributes { attributes = [ "q" ]; };
        tree = b.import-tree (toString ./tree + "/absent");
        forward = b.forward {
          each = [ ];
          fromClass = _: "os";
        };
      };
  };
in
{
  today = view old;
  native = view native;
}
