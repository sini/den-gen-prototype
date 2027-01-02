# The 8-cell acceptance fixture (fixtures/den-v2-acceptance/representative.nix) on the native kernel. The configuration
# is the fixture's own text, declaration for declaration, with three mechanical differences: it is handed over as raw
# definitions instead of through Den's options; `den.batteries.<name>` reads `aspects."den:batteries:<name>"`; and Den's
# test harness defaults (nix/denTest.nix: Home Manager for every user, both state versions) are written out.
{ h, kernel }:
let
  np = h.np;
  lib = np;
  sys = "x86_64-linux";
  sort = lib.sort lib.lessThan;
  defs = file: value: { inherit file value; };

  bootable = {
    boot.loader.grub.enable = false;
    fileSystems."/" = {
      device = "/dev/null";
      fsType = "ext4";
    };
  };

  fleet =
    {
      override ? true,
      setting ? true,
    }:
    let
      den = import kernel {
        gen = h.r;
        inherit lib;
        inherit (h) env;
        schema = [
          (defs "denTest.nix" { user.classes = lib.mkDefault [ "homeManager" ]; })
          (defs "fleet.nix" {
            host.imports = [
              {
                options.hardened = lib.mkEnableOption "Is it secure";
                config.hardened = lib.mkDefault true;
              }
            ];
            user.imports = [
              {
                options.shell = lib.mkOption {
                  type = lib.types.str;
                  default = "bash";
                };
              }
            ];
            host.includes = [ den.aspects."den:batteries:mutual-provider" ];
          })
        ];
        registries = {
          users = [
            (defs "fleet.nix" {
              tux = {
                shell = lib.mkDefault "zsh";
                groups = [ "wheel" ];
              };
            })
          ];
          hosts = [
            (defs "fleet.nix" {
              ${sys} = {
                igloo = {
                  users.tux = { };
                }
                // lib.optionalAttrs setting { hardened = false; };
                iceberg.users.tux = lib.optionalAttrs override {
                  shell = "fish";
                  groups = [ "video" ];
                };
              };
            })
          ];
          homes = [ (defs "fleet.nix" { ${sys}.tux = { }; }) ];
        };
        default = [
          (defs "denTest.nix" {
            nixos.system.stateVersion = lib.mkDefault "25.11";
            homeManager.home.stateVersion = lib.mkDefault "25.11";
          })
          (defs "fleet.nix" {
            includes = [ den.aspects."den:batteries:hostname" ];
            nixos = bootable;
          })
        ];
        aspects = [
          (defs "fleet.nix" {
            hardening =
              { host, ... }:
              {
                nixos.security.sudo.execWheelOnly = host.hardened;
              };
            igloo.includes = [ den.aspects.hardening ];
            iceberg.includes = [ den.aspects.hardening ];
            tux = {
              includes = [ den.aspects."den:batteries:define-user" ];
              homeManager =
                { user, ... }:
                {
                  home.sessionVariables.DEN_SHELL = user.shell;
                };
              provides.to-hosts =
                { host, user, ... }:
                {
                  nixos.users.users.${user.userName}.extraGroups = user.groups;
                  nixos.environment.etc."tux-shell".text = "${user.shell} on ${host.name}";
                };
              provides.igloo.nixos.environment.etc."tux-igloo".text = "only igloo";
            };
          })
        ];
      };
    in
    den;

  full = fleet { };
  nixosOf = c: n: c.outputs.nixosConfigurations.${n}.config;
  nixos = nixosOf full;
  account = c: {
    inherit (c.users.users.tux) name home isNormalUser;
    extraGroups = sort c.users.users.tux.extraGroups;
  };
  hm = n: (nixos n).home-manager.users.tux.home;
  pick = x: {
    inherit (x) username homeDirectory;
    shell = x.sessionVariables.DEN_SHELL;
  };
  # the fixture's own expected values, by cell
  expected = builtins.mapAttrs (_: c: c.expected) (
    import (h.root + "/harness/acceptance/representative.nix") {
      inherit h;
      corePath = h.cores.den-core;
      form = "verbatim";
    }
  );
  exprs = {
    host-outputs = {
      igloo = (nixos "igloo").networking.hostName;
      iceberg = (nixos "iceberg").networking.hostName;
    };
    registry-and-override =
      let
        inherit (full.registry.hosts.${sys}) igloo iceberg;
      in
      {
        igloo = { inherit (igloo.users.tux) shell groups; };
        iceberg = {
          inherit (iceberg.users.tux) shell;
          groups = sort iceberg.users.tux.groups;
        };
        registry = full.registry.users.tux.shell;
      };
    no-override-registry-value =
      let
        c = fleet { override = false; };
        ice = nixosOf c "iceberg";
      in
      {
        inherit (c.registry.hosts.${sys}.iceberg.users.tux) shell;
        etc = ice.environment.etc."tux-shell".text;
        groups = sort ice.users.users.tux.extraGroups;
      };
    upward-contribution = {
      igloo = account (nixos "igloo") // {
        etc = (nixos "igloo").environment.etc."tux-shell".text;
        only = (nixos "igloo").environment.etc."tux-igloo".text;
      };
      iceberg = account (nixos "iceberg") // {
        etc = (nixos "iceberg").environment.etc."tux-shell".text;
        only = (nixos "iceberg").environment.etc ? "tux-igloo";
      };
    };
    host-setting = {
      igloo = (nixos "igloo").security.sudo.execWheelOnly;
      iceberg = (nixos "iceberg").security.sudo.execWheelOnly;
    };
    no-setting-default = (nixosOf (fleet { setting = false; }) "igloo").security.sudo.execWheelOnly;
    host-home = {
      igloo = pick (hm "igloo");
      iceberg = pick (hm "iceberg");
    };
    standalone-home = {
      user = { inherit (full.registry.homes.${sys}.tux.user) shell classes host; };
      out = pick full.outputs.homeConfigurations.tux.config.home;
    };
  };
in
{
  # every declared route finds its target
  routes-placed = {
    expr = full.check;
    expected = true;
  };
}
// builtins.mapAttrs (n: expr: {
  inherit expr;
  expected = expected.${n};
}) exprs
