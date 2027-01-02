{
  h,
  denSrc,
}:
let
  lib = h.np;
  inherit (lib) mkOption types;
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
      inputs'.mark = "in-${system}";
      self'.mark = "out-${system}";
    };
  free.config._module.freeformType = types.lazyAttrsOf types.anything;
  pkgs.util-linux = "/pkgs/util-linux";
  nested = types.submoduleWith {
    specialArgs = { inherit pkgs; };
    modules = [
      free
      { services.getty.loginProgram = "/bin/login"; }
    ];
  };
  stub = {
    imports = [ free ];
    options = {
      users.users = mkOption {
        type = types.attrsOf (types.submodule free);
        default = { };
      };
      home-manager.users = mkOption {
        type = types.attrsOf (types.submodule free);
        default = { };
      };
      virtualisation.vmVariant = mkOption {
        type = nested;
        default = { };
      };
      nixpkgs.config = mkOption {
        type = types.lazyAttrsOf types.raw;
        default = { };
      };
    };
  };
  instantiate =
    args:
    lib.evalModules {
      modules = args.modules ++ [ stub ];
      specialArgs = (args.specialArgs or { }) // {
        inherit pkgs;
      };
    };
  capture =
    value:
    let
      r = builtins.tryEval (builtins.deepSeq value value);
    in
    if r.success then r.value else "REFUSED";
  batteries = import ../../batteries {
    inherit lib inputs withSystem;
    inherit (h.r.aspects) pathKey;
    aspects = { };
  };
  names = {
    unfree = [
      "paint"
      "comet"
    ];
    insecure = [
      "paint-0.1"
      "comet-0.2"
    ];
  };
  project = c: {
    allows = map (name: (c.nixpkgs.config.allowUnfreePredicate or (_: false)) { inherit name; }) [
      "paint-1.0"
      "comet-1.0"
      "other-1.0"
    ];
    insecure = c.nixpkgs.config.permittedInsecurePackages or [ ];
    vm = c.virtualisation.vmVariant.systemd.services."getty@tty1" or null;
    tty = c.systemd.services."getty@tty1" or null;
    importMark = c.importMark or null;
    input = c.input or null;
    self = c.self or null;
    os = c.osMark or null;
    account = c.users.users.tux or c.users.users.login or null;
    accounts = builtins.attrNames c.users.users;
    home = c.home-manager.users.tux.mark or null;
    forwarded = c.forwarded or null;
  };
  specs = {
    vm = {
      fn = b: b.vm-autologin "guest";
    };
    packages = {
      fn = b: b.unfree names.unfree;
    };
    insecure = {
      fn = b: b.insecure names.insecure;
    };
    empty = {
      fn = b: b.unfree [ ];
    };
    mixed = {
      fn = b: b.unfree [ "paint" ];
      extra = b: b.unfree [ "comet" ];
    };
    pair = {
      fn = b: b.unfree names.unfree;
      extra = b: b.insecure names.insecure;
    };
    input = {
      fn = b: b.inputs';
      native = b: b.inputs'.os;
      body = { inputs', ... }: { input = inputs'.mark; };
    };
    self = {
      fn = b: b.self';
      native = b: b.self'.os;
      body = { self', ... }: { self = self'.mark; };
    };
    badNames = {
      fn = b: b.unfree [ 1 ];
    };
    badVersion = {
      fn = b: b.insecure [ true ];
    };
    alias = {
      fn = b: b.vm-autologin "other";
      alias = "provides";
    };
    short = {
      fn = b: b.vm-autologin "other";
      alias = "_";
    };
    direct = {
      fn = b: b.import-tree ./tree;
    };
    hostDir = {
      fn = b: b.import-tree.provides.host ./tree;
    };
    absent = {
      fn = b: b.import-tree (toString ./tree + "/missing");
    };
    os = {
      fn = _: { os.osMark = "os"; };
    };
    account = {
      fn = _: { user.description = "yes"; };
      member = true;
    };
    noAccount = {
      fn = _: { };
      member = true;
    };
    login = {
      member = true;
      renamed = true;
      fn = _: { user.description = "renamed"; };
    };
    osConfig = {
      member = true;
      body = {
        parentMarker = "receiver";
      };
      fn = _: { user = { osConfig, ... }: { description = osConfig.parentMarker; }; };
    };
    repeat = {
      fn =
        b:
        b.unfree [
          "paint"
          "comet"
        ];
      extra =
        b:
        b.unfree [
          "comet"
          "paint"
        ];
    };
    memberPackages = {
      fn = b: b.unfree names.unfree;
      member = true;
    };
    memberInsecure = {
      fn = b: b.insecure names.insecure;
      member = true;
    };
    hostFan = {
      fan = true;
      fn = b: b.host-aspects;
      member = true;
      hm = true;
    };
    home = {
      fn = _: { homeManager.mark = "hm"; };
      member = true;
      hm = true;
    };
  };
  run =
    which: reverse: spec:
    let
      system = if spec.darwin or false then "aarch64-darwin" else "x86_64-linux";
      output = if spec.darwin or false then "darwinConfigurations" else "nixosConfigurations";
      class = if spec.darwin or false then "darwin" else "nixos";
      order = xs: if reverse then lib.reverseList xs else xs;
      list = x: y: order ([ x ] ++ lib.optional (spec ? extra) y);
      member = spec.member or false;
      classes = if spec.hm or false then [ "homeManager" ] else [ "user" ];
      host =
        lib.optionalAttrs (spec ? body) { ${class}.imports = [ spec.body ]; }
        // lib.optionalAttrs (spec.fan or false) { homeManager.mark = "from-host"; };
      aspects = {
        igloo = host // {
          includes = lib.optionals (!member) (list "part" "second");
        };
        tux.includes = lib.optionals member (list "part" "second");
        part = (spec.native or spec.fn) batteries;
      }
      // lib.optionalAttrs (spec ? extra) { second = spec.extra batteries; };
      old = lib.evalModules {
        specialArgs = { inherit inputs withSystem; };
        modules = [
          den.flakeModule
        ]
        ++ order [
          {
            den.hosts.${system}.igloo = {
              inherit instantiate;
              home-manager.module = { };
              users.tux = {
                inherit classes;
              }
              // lib.optionalAttrs (spec.renamed or false) { userName = "login"; };
            };
            den.migrations.user-host-content.acknowledged = true;
          }
          (
            { den, ... }:
            let
              b = den.${spec.alias or "batteries"};
              includes = list (spec.fn b) (spec.extra b);
            in
            {
              den.aspects.igloo = host // {
                includes = lib.optionals (!member) includes;
              };
              den.aspects.tux.includes = lib.optionals member includes;
            }
          )
        ];
      };
      kernel = h.onCore (
        h.genArgs
        // {
          inherit aspects lib;
          inherit (h) terminalOf;
          pkgsFor = _: pkgs;
          hostsDecl.${system}.igloo = {
            inherit instantiate;
            users.tux = {
              inherit classes;
            }
            // lib.optionalAttrs (spec.renamed or false) { userName = "login"; };
          };
          userSchema.options.classes = h.r.merge.mkOption {
            type = h.r.merge.types.listOf h.r.merge.types.str;
          };
          homesDecl = _: { };
          classesDecl = { };
          forwardsDecl = [ ];
        }
      );
    in
    {
      today = capture (project old.config.flake.${output}.igloo.config);
      native = capture (project kernel.outputs.${output}.igloo.config);
    };
  all =
    specs
    // lib.mapAttrs' (k: x: lib.nameValuePair ("darwin-" + k) (x // { darwin = true; })) (
      builtins.removeAttrs specs [
        "vm"
        "hostDir"
        "direct"
      ]
    );
in
builtins.mapAttrs (key: spec: {
  forward = run key false spec;
  reversed = run key true spec;
}) all
