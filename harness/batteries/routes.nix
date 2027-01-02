{
  h,
  denSrc,
}:
let
  lib = h.np;
  inherit (lib) types mkOption;
  sys = "x86_64-linux";
  den = import denSrc;
  inputs = {
    inherit den;
    self = { };
    nixpkgs.lib = lib;
    marker = "input";
  };
  free.config._module.freeformType = types.lazyAttrsOf types.anything;
  userType = types.submodule free;
  users = mkOption {
    type = types.attrsOf userType;
    default = { };
  };
  stub = {
    imports = [ free ];
    options.users.users = mkOption {
      type = types.attrsOf (
        types.submodule {
          imports = [ free ];
          options.maid = mkOption {
            type = userType;
            default = { };
          };
        }
      );
      default = { };
    };
    options.home-manager.users = users;
    options.hjem.users = users;
    options.wsl = mkOption {
      type = userType;
      default = { };
    };
  };
  inst =
    a:
    lib.evalModules {
      modules = a.modules ++ [ stub ];
      specialArgs = a.specialArgs or { };
    };
  read =
    x:
    let
      r = builtins.tryEval (builtins.deepSeq x x);
    in
    if r.success then r.value else "REFUSED";
  mk =
    kind: reverse:
    let
      sorted = xs: if reverse then lib.reverseList xs else xs;
      custom = builtins.elem kind [
        "hjem"
        "maid"
        "homeManager"
      ];
      class = if custom then kind else "user";
      classes = [ class ];
      b = import ../../batteries {
        inherit lib inputs;
        inherit (h.r.aspects) pathKey;
        aspects = { };
      };
      forward = {
        each = [ true ];
        fromClass = _: "custom";
        intoClass = _: "nixos";
        intoPath = _: [ ];
      };
      attr = kind == "attributes";
      sc = kind == "scope";
      fw = kind == "forward";
      wsl = kind == "wsl";
      options = {
        home-manager.module = { };
        hjem.module = { };
        nix-maid.module = { };
        wsl = {
          enable = wsl;
          module = { };
        };
      };
      host =
        lib.optionalAttrs fw { custom.forwarded = 42; }
        // lib.optionalAttrs wsl { wsl.defaultUser = "tux"; }
        // lib.optionalAttrs attr {
          q = [ "host" ];
          nixos = { q, ... }: { seen = lib.sort builtins.lessThan q; };
        }
        // lib.optionalAttrs sc { includes = [ ({ inputs, ... }: { nixos.seen = inputs.marker; }) ]; };
      user =
        lib.optionalAttrs custom { ${class}.marker = "tux-${class}"; }
        // lib.optionalAttrs attr { q = [ "tux" ]; };
      old = lib.evalModules {
        specialArgs = { inherit inputs; };
        modules = [
          den.flakeModule
        ]
        ++ sorted [
          {
            den.hosts.${sys}.igloo = options // {
              instantiate = inst;
              users.tux = { inherit classes; };
            };
            den.migrations.user-host-content.acknowledged = true;
          }
          ({ den, ... }: {
            den.attributes = lib.optionalAttrs attr { q.description = "q"; };
            den.classes = lib.optionalAttrs fw { custom.description = "custom"; };
            den.aspects.igloo = host // {
              includes =
                lib.optional attr den.batteries.user-attributes
                ++ lib.optional sc den.batteries.flake-scope
                ++ (host.includes or [ ])
                ++ lib.optional fw (
                  { class, aspect-chain }:
                  den.batteries.forward (forward // { fromAspect = _: lib.head aspect-chain; })
                );
            };
            den.aspects.tux = user;
          })
        ];
      };
      entry = if kind == "homeManager" then b.home-manager else b.${kind};
      kernel = h.onCore (
        h.genArgs
        // {
          inherit lib;
          inherit (h) terminalOf;
          hostsDecl.${sys}.igloo = {
            instantiate = inst;
            users.tux = { inherit classes; };
            fields = options;
          };
          userSchema.options.classes = h.r.merge.mkOption {
            type = h.r.merge.types.listOf h.r.merge.types.str;
          };
          homesDecl = _: { };
          pkgsFor = _: { };
          channelsDecl = lib.optionalAttrs attr { q.description = "q"; };
          classesDecl =
            lib.optionalAttrs fw { custom = { }; }
            // lib.optionalAttrs wsl { wsl = { }; }
            // lib.optionalAttrs custom { ${entry.class} = { }; };
          forwardsDecl =
            if fw then map (r: r // { node = "host/${sys}/igloo"; }) (b.forward forward).forwardsDecl else [ ];
          aspects = {
            igloo = host;
            tux = user;
          };
        }
      );
      project =
        c:
        if fw then
          c.forwarded or null
        else if attr || sc then
          c.seen or null
        else if wsl then
          c.wsl.defaultUser or null
        else if kind == "maid" then
          c.users.users.tux.maid.marker or null
        else if kind == "hjem" then
          c.hjem.users.tux.marker or null
        else
          c.home-manager.users.tux.marker or null;
    in
    {
      native = read (project kernel.outputs.nixosConfigurations.igloo.config);
      today = read (project old.config.flake.nixosConfigurations.igloo.config);
    };
in
lib.genAttrs
  [
    "forward"
    "wsl"
    "attributes"
    "scope"
    "homeManager"
    "maid"
    "hjem"
  ]
  (k: {
    forward = mk k false;
    reversed = mk k true;
  })
