# Both entries take the same user and class modules. Demand the receiving option, not just the host declaration.
{
  # OPEN: forwardModule reads config while the root freeform merge is finding its keys.
  lightWsl ? false,
  native,
  den,
  nixpkgs,
}:
let
  inherit (nixpkgs) lib;
  inherit (lib) mkOption types;
  user = types.submodule {
    options.tags = mkOption {
      type = types.listOf types.str;
      default = [ ];
    };
  };
  install = {
    hjem.options.hjem.users = mkOption {
      type = types.attrsOf user;
      default = { };
    };
    maid.options.users.users = mkOption {
      type = types.attrsOf (
        types.submodule {
          options.maid = mkOption {
            type = user;
            default = { };
          };
        }
      );
    };
    wsl.options.wsl = {
      enable = lib.mkEnableOption "guest";
      defaultUser = mkOption { type = types.str; };
    };
  };
  read =
    entry: kind: reverse:
    let
      sys = "x86_64-linux";
      wsl = kind == "wsl";
      opt = if kind == "maid" then "nix-maid" else kind;
      inputs = {
        inherit nixpkgs;
        den = entry;
        self = { };
      };
      free.config._module.freeformType = types.lazyAttrsOf types.anything;
      free.options.users.users = lib.mkOption {
        type = types.attrsOf (
          types.submodule { config._module.freeformType = types.lazyAttrsOf types.anything; }
        );
        default = { };
      };
      instantiate =
        args:
        lib.evalModules {
          modules = args.modules ++ [
            (if wsl then free else { config._module.freeformType = types.lazyAttrsOf types.anything; })
          ];
        };
      target =
        if kind == "maid" then
          [
            "users"
            "users"
            "login"
            "maid"
          ]
        else
          [
            "hjem"
            "users"
            "login"
          ];
      declarations = [
        {
          den.hosts.${sys}.box = {
            users.person = {
              userName = "login";
              classes = if wsl then [ "user" ] else [ kind ];
            };
            ${opt} = {
              module = install.${kind};
            }
            // lib.optionalAttrs wsl { enable = true; };
          }
          // lib.optionalAttrs (!wsl || lightWsl) { inherit instantiate; };
        }
        ({ den, ... }: {
          den.aspects.person =
            if wsl then { includes = [ den.batteries.primary-user ]; } else { ${kind}.tags = [ "guest" ]; };
          den.aspects.box = if wsl then { } else { nixos = lib.setAttrByPath target { tags = [ "host" ]; }; };
        })
      ];
      ev = lib.evalModules {
        specialArgs = { inherit inputs; };
        modules = [ entry.flakeModule ] ++ (if reverse then lib.reverseList declarations else declarations);
      };
      c = ev.config.flake.nixosConfigurations.box.config;
    in
    if wsl then
      { inherit (c.wsl) enable defaultUser; }
    else
      lib.sort builtins.lessThan (lib.attrByPath target { } c).tags;
in
lib.genAttrs [ "wsl" "hjem" "maid" ] (
  kind:
  let
    both =
      entry:
      map (read entry kind) [
        false
        true
      ];
  in
  {
    expr = both native;
    expected = both den;
  }
)
