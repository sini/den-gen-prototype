{ h, denSrc, ... }:
let
  lib = h.np;
  inherit (lib) types mkOption;
  den = import denSrc;
  inputs = {
    inherit den;
    nixpkgs.lib = lib;
    self = { };
  };
  withSystem =
    system: f:
    f {
      inputs'.token = "inputs-${system}";
      self'.token = "self-${system}";
    };
  deps = import ../../batteries {
    inherit lib inputs withSystem;
    inherit (h.r.aspects) pathKey;
    aspects = { };
  };
  free.config._module.freeformType = types.lazyAttrsOf types.anything;
  system = "x86_64-linux";
  run =
    {
      shared ? false,
      login ? "tux",
      args ? false,
      reverse ? false,
      disabled ? false,
    }:
    let
      osConfig.home-manager.useGlobalPkgs = shared;
      hm = types.submoduleWith {
        specialArgs = { inherit osConfig; };
        modules = [
          free
          { submoduleSupport.enable = true; }
          {
            options.nixpkgs.config = mkOption {
              type = types.lazyAttrsOf types.raw;
              default = { };
            };
          }
        ];
      };
      stub = {
        imports = [ free ];
        options = {
          users.users = mkOption {
            default = { };
            type = types.attrsOf (types.submodule free);
          };
          home-manager.users = mkOption {
            default = { };
            type = types.attrsOf hm;
          };
          nixpkgs.config = mkOption {
            default = { };
            type = types.lazyAttrsOf types.raw;
          };
        };
      };
      instantiate =
        a:
        lib.evalModules {
          modules = a.modules ++ [ stub ];
          specialArgs = a.specialArgs or { };
        };
      order = xs: if reverse then lib.reverseList xs else xs;
      chosen =
        if args then
          [
            "inp"
            "sel"
          ]
        else
          [
            "unfree"
            "insecure"
          ];
      member = lib.optionalAttrs args {
        homeManager.imports = [
          ({ inputs', self', ... }: {
            tokens = [
              inputs'.token
              self'.token
            ];
          })
        ];
      };
      names = [ "alpha" ];
      versions = [ "legacy-1" ];
      host = {
        inherit instantiate;
        users.tux = {
          userName = login;
          classes = [ "homeManager" ];
        };
      };
      old = lib.evalModules {
        specialArgs = { inherit inputs withSystem; };
        modules = [
          den.flakeModule
        ]
        ++ order [
          {
            den.hosts.${system}.box = host // {
              home-manager = {
                module = { };
                enable = !disabled;
              };
            };
            den.migrations.user-host-content.acknowledged = true;
          }
          (
            { den, ... }:
            let
              b = den.batteries;
              parts = {
                inp = b.inputs';
                sel = b.self';
                unfree = b.unfree names;
                insecure = b.insecure versions;
              };
            in
            {
              den.aspects.box = { };
              den.aspects.tux = member // {
                includes = order (map (n: parts.${n}) chosen);
              };
            }
          )
        ];
      };
      kernel = h.onCore (
        h.genArgs
        // {
          inherit lib;
          inherit (h) terminalOf;
          userSchema.options.classes = h.r.merge.mkOption {
            type = h.r.merge.types.listOf h.r.merge.types.str;
          };
          hostsDecl.${system}.box = host // {
            fields.home-manager.enable = !disabled;
          };
          homesDecl = _: { };
          classesDecl = { };
          forwardsDecl = [ ];
          pkgsFor = _: { };
          aspects = {
            box = { };
            tux = member // {
              includes = order chosen;
            };
            inp = deps.inputs'.member;
            sel = deps.self'.member;
            unfree = deps.unfree names;
            insecure = deps.insecure versions;
          };
        }
      );
      summary =
        node:
        let
          pkg = node.nixpkgs.config or { };
        in
        {
          matching = (pkg.allowUnfreePredicate or (_: false)) { name = "alpha-1"; };
          missed = (pkg.allowUnfreePredicate or (_: false)) { name = "beta-1"; };
          versions = pkg.permittedInsecurePackages or [ ];
          tokens = node.tokens or [ ];
        };
      view =
        c:
        let
          m = c.home-manager.users.${login} or { };
        in
        {
          host = summary c;
          user = summary m;
          keys = builtins.attrNames c.home-manager.users;
        };
      force =
        v:
        let
          t = builtins.tryEval (builtins.deepSeq v v);
        in
        if t.success then t.value else "REFUSED";
    in
    {
      native = force (view kernel.outputs.nixosConfigurations.box.config);
      today = force (view old.config.flake.nixosConfigurations.box.config);
    };
in
builtins.mapAttrs
  (_: v: {
    forward = run v;
    reversed = run (v // { reverse = true; });
  })
  {
    local = { };
    global = {
      shared = true;
    };
    flake = {
      args = true;
    };
    renamed = {
      login = "login";
      args = true;
    };
    disabled = {
      disabled = true;
    };
  }
