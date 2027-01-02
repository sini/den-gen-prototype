{ h, denSrc }:
let
  lib = h.np;
  den = import denSrc;
  inputs = {
    self = { };
    inherit den;
    nixpkgs.lib = lib;
    import-tree = dir: import (dir + "/module.nix");
  };
  withSystem =
    system: f:
    f {
      self'.here = system;
      inputs'.from = system;
    };
  b = import ../../batteries {
    inherit lib inputs withSystem;
    inherit (h.r.aspects) pathKey;
    aspects = { };
  };
  free.config._module.freeformType = lib.types.lazyAttrsOf lib.types.anything;
  inst = { modules, ... }: lib.evalModules { modules = modules ++ [ free ]; };
  measure =
    x:
    let
      c = x.homeConfigurations.${x.name}.config;
      value = {
        home = c.home or { };
        fish = c.programs.fish.enable or false;
        mark = c.importMark or null;
        argument = c.argument or null;
      };
      t = builtins.tryEval (builtins.deepSeq value value);
    in
    if t.success then t.value else "REFUSED";
  run =
    kind: reverse:
    let
      sys = if kind == "darwin" then "aarch64-darwin" else "x86_64-linux";
      name = if kind == "synthetic" then "tux@box" else "tux";
      order = xs: if reverse then lib.reverseList xs else xs;
      chooser =
        {
          home = {
            old = d: d.import-tree.provides.home ./tree;
            part = b.import-tree.provides.home ./tree;
          };
          user = {
            old = d: d.import-tree.provides.user ./tree;
            part = b.import-tree.provides.user ./tree;
          };
          input = {
            old = d: d.inputs';
            part = b.inputs'.home;
            body = { inputs', ... }: { argument = inputs'.from; };
          };
          self = {
            old = d: d.self';
            part = b.self'.home;
            body = { self', ... }: { argument = self'.here; };
          };
          shell = {
            old = d: d.user-shell "fish";
            part = b.user-shell "fish";
          };
          primary = {
            old = d: d.primary-user;
            part = b.primary-user;
          };
          hostname = {
            old = d: d.hostname;
            part = b.hostname;
          };
        }
        .${kind} or null;
      pkgs = { };
      host = {
        instantiate = inst;
        inherit pkgs;
      };
      common = lib.optionalAttrs (chooser != null && chooser ? body) {
        homeManager.imports = [ chooser.body ];
      };
      old = lib.evalModules {
        specialArgs = { inherit inputs withSystem; };
        modules = [
          den.flakeModule
        ]
        ++ order [
          {
            den.homes.${sys}.${name} = host;
            den.migrations.user-host-content.acknowledged = true;
          }
          ({ den, ... }: {
            den.aspects.tux = common // {
              includes = order (
                [ den.batteries.define-user ] ++ lib.optional (chooser != null) (chooser.old den.batteries)
              );
            };
          })
        ];
      };
      core = h.onCore (
        h.genArgs
        // {
          inherit lib;
          inherit (h) terminalOf;
          pkgsFor = _: pkgs;
          hostsDecl = { };
          homesDecl = _: { ${sys}.${name} = host; };
          classesDecl = { };
          forwardsDecl = [ ];
          aspects =
            b.define-user "account"
            // {
              tux = common // {
                includes = order ([ "account" ] ++ lib.optional (chooser != null) "extra");
              };
            }
            // lib.optionalAttrs (chooser != null) { extra = chooser.part; };
        }
      );
    in
    {
      today = measure (old.config.flake // { inherit name; });
      native = measure (core.outputs // { inherit name; });
    };
in
lib.genAttrs
  [
    "linux"
    "darwin"
    "synthetic"
    "input"
    "self"
    "shell"
    "home"
    "user"
    "primary"
    "hostname"
  ]
  (k: {
    forward = run k false;
    reversed = run k true;
  })
