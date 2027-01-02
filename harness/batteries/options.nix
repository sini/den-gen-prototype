{ h, denSrc }:
let
  lib = h.np;
  den = import denSrc;
  inputs = {
    self = { };
    inherit den;
    nixpkgs.lib = lib;
  };
  read =
    x:
    let
      r = builtins.tryEval (builtins.deepSeq x x);
    in
    if r.success then r.value else "REFUSED";
  install = name: {
    options.token = lib.mkOption { type = lib.types.str; };
    config.token = name;
  };
  settings =
    {
      system ? "x86_64-linux",
      classes ? [ ],
      override ? { },
      module ? false,
      supplied ? false,
      ...
    }:
    let
      class = if lib.hasSuffix "darwin" system then "darwin" else "nixos";
      host = {
        name = "box";
        inherit class;
        users.member = { inherit classes; };
      };
      definitions = lib.recursiveUpdate (lib.optionalAttrs module {
        home-manager.module = install "hm";
        hjem.module = install "hjem";
        nix-maid.module = install "maid";
        wsl.module = install "wsl";
      }) override;
      source =
        inputs
        // lib.optionalAttrs supplied {
          home-manager."${class}Modules".home-manager = install "hm-input";
          hjem."${class}Modules".default = install "hjem-input";
          nix-maid."${class}Modules".default = install "maid-input";
          nixos-wsl.nixosModules.default = install "wsl-input";
        };
      native = import ../../batteries {
        inherit lib;
        inputs = source;
        aspects = { };
        inherit (h.r.aspects) pathKey;
      };
      today =
        (lib.evalModules {
          specialArgs.inputs = source;
          modules = [
            den.flakeModule
            {
              den.migrations.user-host-content.acknowledged = true;
              den.hosts.${system}.box = definitions // {
                inherit (host) users;
              };
            }
          ];
        }).config.den.hosts.${system}.box;
      candidate =
        (lib.evalModules {
          specialArgs = { inherit host; };
          modules =
            map (key: native.${key}.hostOptions) [
              "home-manager"
              "hjem"
              "maid"
              "wsl"
            ]
            ++ [ definitions ];
        }).config;
      view =
        x:
        lib.genAttrs [ "home-manager" "hjem" "nix-maid" "wsl" ] (k: {
          inherit (x.${k}) enable;
          token =
            if module || supplied || k != "home-manager" then
              read ((lib.evalModules { modules = [ x.${k}.module ]; }).config.token or null)
            else
              null;
        });
    in
    {
      today = view today;
      native = view candidate;
    };
  all = [
    "homeManager"
    "maid"
    "hjem"
  ];
  cases = {
    absent = { };
    auto = {
      classes = all;
    };
    darwin = {
      system = "aarch64-darwin";
      classes = all;
    };
    selected = {
      classes = [ "hjem" ];
    };
    disabled = {
      classes = all;
      override = {
        home-manager.enable = false;
        hjem.enable = false;
        nix-maid.enable = false;
      };
    };
    manual = {
      override = {
        wsl.enable = true;
        home-manager.enable = true;
        hjem.enable = true;
        nix-maid.enable = true;
      };
    };
    supplied = {
      classes = all;
      supplied = true;
    };
    modules = {
      classes = all;
      module = true;
    };
    suppliedDarwin = {
      system = "aarch64-darwin";
      classes = all;
      supplied = true;
    };
    explicitDarwin = {
      system = "aarch64-darwin";
      classes = all;
      module = true;
    };
    preferExplicit = {
      classes = all;
      module = true;
      supplied = true;
    };
  };
in
builtins.mapAttrs (_: settings) cases
