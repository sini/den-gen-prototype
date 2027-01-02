{
  h,
  denSrc,
}:
let
  lib = h.np;
  inherit (lib) mkOption types;

  pkgs = {
    fish = "/pkgs/fish";
    zsh = "/pkgs/zsh";
    util-linux = "/pkgs/util-linux";
  };
  free.config._module.freeformType = types.lazyAttrsOf types.anything;
  hm.options.home-manager.users = mkOption {
    default = { };
    type = types.attrsOf (types.submodule free);
  };
  stub = {
    imports = [ free ];
    config.services.getty.loginProgram = "/bin/login";
    options.users.users = mkOption {
      default = { };
      type = types.attrsOf (
        types.submodule {
          imports = [ free ];
          options.extraGroups = mkOption {
            type = types.listOf types.str;
            default = [ ];
          };
        }
      );
    };
  };
  instantiate =
    a:
    lib.evalModules {
      modules = a.modules ++ [
        stub
        hm
      ];
      specialArgs = (a.specialArgs or { }) // {
        inherit pkgs;
      };
    };
  view =
    c:
    let
      u = c.users.users.tux or { };
      m = c.home-manager.users.tux or { };
    in
    {
      account = builtins.intersectAttrs {
        name = null;
        home = null;
        isNormalUser = null;
        extraGroups = null;
        shell = null;
        description = null;
      } u;
      home = m.home or { };
      hmPrograms = m.programs or { };
      programs = c.programs or { };
      primary = c.system.primaryUser or null;
      defaultUser = c.wsl.defaultUser or null;
      shells = c.environment.shells or [ ];
      hostname = c.networking.hostName or null;
      tty = c.systemd.services."getty@tty1" or { };
      offered = c.offered or { };
    };
  den = import denSrc;
  inputs = {
    self = { };
    inherit den;
    nixpkgs.lib = lib;
  };
  opts = reverse: xs: if reverse then lib.reverseList xs else xs;
  fixture =
    {
      reverse ? false,
      active ? true,
      shell ? "fish",
      login ? "tux",
      atHost ? false,
      selection ? "all",
      darwin ? false,
      withHM ? false,
      wsl ? false,
      direction ? "",
      minimal ? false,
      hostName ? "igloo",
      userFan ? false,
      noflake ? false,
      filtered ? false,
      anonymous ? false,
      ...
    }:
    let
      system = if darwin then "aarch64-darwin" else "x86_64-linux";
      output = if darwin then "darwinConfigurations" else "nixosConfigurations";
      classes =
        if withHM then
          [ "homeManager" ]
        else if noflake then
          [ "maid" ]
        else
          [ "user" ];
      order = opts reverse;
      down = lib.optionalAttrs (direction == "down") {
        provides.to-users.user.description = "from host";
      };
      offerTree = lib.optionalAttrs (direction == "up") { offer.provides = offers; };
      member =
        (if direction == "up" then { } else { provides = offers; })
        // lib.optionalAttrs noflake { user.description = "Cute Penguin"; }
        // lib.optionalAttrs userFan { nixos.offered.personal = "tux"; }
        // lib.optionalAttrs minimal { user.extraGroups = [ "audio" ]; };
      indirect = lib.optional (direction == "up") "offer";
      on = xs: if active then order xs else [ ];
      enabled = key: selection == "all" || selection == key;
      hostParts = [
        "tty"
        "mutual"
        "hostname"
      ];
      memberParts = [
        "primary"
        "shell"
        "account"
      ];
      offers = {
        to-hosts.nixos.offered.all = "all";
        igloo.nixos.offered.here = "here";
        elsewhere.nixos.offered.wrong = "wrong";
      };
      declarations = offerTree // {
        igloo = down // {
          includes =
            lib.optional userFan "fan"
            ++ on (builtins.filter enabled (hostParts ++ lib.optionals atHost memberParts));
        };
        tux = member // {
          includes = indirect ++ on (builtins.filter enabled (lib.optionals (!atHost) memberParts));
        };
      };
      b = import ../../batteries {
        inherit lib;
        inherit (h.r.aspects) pathKey;
        aspects = declarations;
      };
      core = h.onCore (
        h.genArgs
        // {
          inherit lib;
          inherit (h) terminalOf;
          pkgsFor = _: pkgs;
          hostsDecl.${system}.igloo = {
            inherit instantiate;
            fields = {
              inherit hostName;
              # The Den arm below supplies the same empty module without a nix-maid input.
              nix-maid.module = { };
              wsl.enable = wsl;
            };
            users.tux = { inherit classes; };
          };
          userSchema.options.classes = h.r.merge.mkOption {
            type = h.r.merge.types.listOf h.r.merge.types.str;
          };
          homesDecl = _: { };
          forwardsDecl = [ ];
          classesDecl = { };
          aspects =
            declarations
            // (
              if anonymous then
                let
                  parts = b.define-user "account";
                in
                {
                  account.includes = [
                    parts."account:user"
                    parts."account:home"
                  ];
                }
              else
                b.define-user "account"
            )
            // {
              fan =
                if filtered then
                  { "den:accepts" = [ { users = [ "other" ]; } ]; }
                else
                  { includes = [ "den:batteries:user-aspects" ]; };
              hostname = b.hostname;
              tty = b.tty-autologin login;
              mutual.includes = [ "den:batteries:mutual-provider" ];
              primary = b.primary-user;
              shell = b.user-shell shell;

            };
        }
      );
      old = lib.evalModules {
        specialArgs = { inherit inputs; };
        modules = [
          den.flakeModule
        ]
        ++ order [
          {
            den.hosts.${system}.igloo = {
              inherit instantiate hostName;
              nix-maid.module = { };
              home-manager.module = { };
              users.tux = { inherit classes; };
              wsl = {
                enable = wsl;
                module = {
                  options.wsl = {
                    defaultUser = mkOption { type = types.str; };
                    enable = mkOption { type = types.bool; };
                  };
                };
              };
            };
            den.migrations.user-host-content.acknowledged = true;
          }
          (
            { den, ... }:
            let
              d = den.batteries;
              bats = {
                primary = d.primary-user;
                shell = d.user-shell shell;
                account = d.define-user;
                tty = d.tty-autologin login;
                hostname = d.hostname;
                mutual = d.mutual-provider;
              };
              take = names: map (k: bats.${k}) (builtins.filter enabled names);
              userParts = take memberParts;
            in
            {
              den.aspects = offerTree // {
                igloo = down // {
                  includes =
                    lib.optional userFan (if filtered then d.user-aspects { users = [ "other" ]; } else d.user-aspects)
                    ++ on ((take hostParts) ++ lib.optionals atHost userParts);
                };
                tux = member // {
                  includes =
                    lib.optional (direction == "up") den.aspects.offer ++ on (lib.optionals (!atHost) userParts);
                };
              };
            }
          )
        ];
      };
    in
    {
      native = view core.outputs.${output}.igloo.config;
      today = view old.config.flake.${output}.igloo.config;
    };
  cases =
    (lib.genAttrs [ "tty" "account" "primary" "shell" "hostname" "mutual" ] (selection: {
      inherit selection;
    }))
    // {
      hostAccount = {
        atHost = true;
        selection = "account";
      };
      hostShell = {
        atHost = true;
        selection = "shell";
      };
      hostPrimary = {
        atHost = true;
        selection = "primary";
      };
      default = {
        withHM = true;
      };
      noflake = {
        selection = "account";
        noflake = true;
      };
      member = { };
      minimal = {
        selection = "primary";
        minimal = true;
      };
      darwin = {
        selection = "primary";
        darwin = true;
      };
      darwinAccount = {
        selection = "account";
        darwin = true;
      };
      darwinShell = {
        selection = "shell";
        darwin = true;
      };
      wsl = {
        selection = "primary";
        wsl = true;
      };
      up = {
        selection = "mutual";
        direction = "up";
      };
      down = {
        selection = "mutual";
        direction = "down";
      };
      named = {
        selection = "hostname";
        hostName = "new-name";
      };
      hm = {
        withHM = true;
        selection = "account";
      };
      off = {
        active = false;
      };
      host = {
        atHost = true;
      };
      changed = {
        shell = "zsh";
        login = "root";
      };
      fan = {
        selection = "fan";
        userFan = true;
      };
      filtered = {
        selection = "fan";
        userFan = true;
        filtered = true;
      };
    };
in
{
  forward = builtins.mapAttrs (_: fixture) cases;
  reversed = builtins.mapAttrs (_: args: fixture (args // { reverse = true; })) cases;
  anonymous = fixture {
    selection = "account";
    withHM = true;
    anonymous = true;
  };
}
