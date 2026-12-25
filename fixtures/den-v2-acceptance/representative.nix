# SPDX-License-Identifier: Apache-2.0
# Derived from denful/den 99d9c70be584bb6cbd9a7dddaab04a1ee18f4525 (https://github.com/denful/den), which is licensed
# under the Apache License, Version 2.0: see fixtures/LICENSE.den and fixtures/NOTICE. Den carries no copyright line
# and no NOTICE file at that revision. Changed from the original: these five header lines were added; nothing else.
#
# Den v2 acceptance fixture: one representative fleet, end to end, frozen at
# den 99d9c70b. Each cell names the documented promise it records; the
# expected values were read from den at that commit, not from a spec.
#
# Fleet: two NixOS hosts, one user `tux` declared once in den.users and
# listed on both, a host override of one field, a host schema setting, the
# user's upward contribution to its hosts, its Home Manager home on each host,
# and a separate standalone home.
#
# Docs at 99d9c70b (docs/src/content/docs/<page>.mdx; site path /<page>/),
# cited by page abbreviation and section heading:
#   UR  = guides/user-registry
#   SCH = reference/schema
#   MUT = guides/mutual
#   BAT = reference/batteries
{ denTest, lib, ... }:
let
  h = "x86_64-linux";
  sort = lib.sort lib.lessThan;

  bootable = {
    boot.loader.grub.enable = false;
    fileSystems."/" = {
      device = "/dev/null";
      fsType = "ext4";
    };
  };

  # The representative fleet. `override` and `setting` toggle the two
  # preconditions the negative controls remove.
  fleet =
    {
      override ? true,
      setting ? true,
    }:
    { den, ... }:
    {
      # SCH "Schema Base Modules": host meta-data with a default, read by aspects.
      den.schema.host.imports = [
        {
          options.hardened = lib.mkEnableOption "Is it secure";
          config.hardened = lib.mkDefault true;
        }
      ];
      # UR "Standalone homes": a typed user field with a schema default.
      den.schema.user.imports = [
        {
          options.shell = lib.mkOption {
            type = lib.types.str;
            default = "bash";
          };
        }
      ];

      # UR "Declare a user": one registry entry, mkDefault on the field a host overrides.
      den.users.tux = {
        shell = lib.mkDefault "zsh";
        groups = [ "wheel" ];
      };

      den.hosts.${h} = {
        igloo = {
          users.tux = { };
        }
        // lib.optionalAttrs setting { hardened = false; };
        iceberg.users.tux = lib.optionalAttrs override {
          shell = "fish";
          groups = [ "video" ];
        };
      };

      # UR "Standalone homes": a plain home builds its user from den.users alone.
      den.homes.${h}.tux = { };

      # BAT den.batteries.hostname: networking.hostName from host.hostName.
      den.default.includes = [ den.batteries.hostname ];
      den.default.nixos = bootable;
      # BAT den.batteries.mutual-provider: hosts receive what their users
      # provide upward. Included explicitly, not via the transition default.
      den.schema.host.includes = [ den.batteries.mutual-provider ];

      den.aspects.hardening =
        { host, ... }:
        {
          nixos.security.sudo.execWheelOnly = host.hardened;
        };
      den.aspects.igloo.includes = [ den.aspects.hardening ];
      den.aspects.iceberg.includes = [ den.aspects.hardening ];

      den.aspects.tux = {
        # BAT den.batteries.define-user: the OS account, delivered to the host.
        includes = [ den.batteries.define-user ];
        # UR "Standalone homes": one class module reading user.<field> works
        # for host users and homes alike.
        homeManager =
          { user, ... }:
          {
            home.sessionVariables.DEN_SHELL = user.shell;
          };
        # MUT "Providing across entities": user -> every host it lives on.
        provides.to-hosts =
          { host, user, ... }:
          {
            nixos.users.users.${user.userName}.extraGroups = user.groups;
            nixos.environment.etc."tux-shell".text = "${user.shell} on ${host.name}";
          };
        # MUT: user -> the host named igloo only.
        provides.igloo.nixos.environment.etc."tux-igloo".text = "only igloo";
      };
    };

  run =
    opts: f:
    denTest (
      { config, den, ... }@args:
      {
        imports = [ (fleet opts) ];
      }
      // f (
        args
        // {
          nixos = name: config.flake.nixosConfigurations.${name}.config;
          home = name: config.flake.homeConfigurations.${name}.config;
        }
      )
    );

  account = c: {
    inherit (c.users.users.tux) name home isNormalUser;
    extraGroups = sort c.users.users.tux.extraGroups;
  };
in
{
  flake.tests.den-v2-acceptance = {

    # nixosConfigurations.<host> is built per declared host, hostName from the
    # host's name (SCH "den.hosts", BAT hostname).
    test-host-outputs = run { } (
      { nixos, ... }:
      {
        expr = {
          igloo = (nixos "igloo").networking.hostName;
          iceberg = (nixos "iceberg").networking.hostName;
        };
        expected = {
          igloo = "igloo";
          iceberg = "iceberg";
        };
      }
    );

    # UR "How registry and host definitions combine": registry mkDefault holds
    # where the host is silent; a host plain value wins on that host only;
    # lists join. UR "Reading den.users": the registry read is host-free.
    test-registry-and-override = run { } (
      { den, ... }:
      {
        expr = {
          igloo = {
            inherit (den.hosts.${h}.igloo.users.tux) shell groups;
          };
          iceberg = {
            inherit (den.hosts.${h}.iceberg.users.tux) shell;
            groups = sort den.hosts.${h}.iceberg.users.tux.groups;
          };
          registry = den.users.tux.shell;
        };
        expected = {
          igloo = {
            shell = "zsh";
            groups = [ "wheel" ];
          };
          iceberg = {
            shell = "fish";
            groups = [
              "video"
              "wheel"
            ];
          };
          registry = "zsh";
        };
      }
    );

    # Negative control: without iceberg's override, iceberg gets the registry value.
    test-no-override-registry-value = run { override = false; } (
      { den, nixos, ... }:
      {
        expr = {
          shell = den.hosts.${h}.iceberg.users.tux.shell;
          etc = (nixos "iceberg").environment.etc."tux-shell".text;
          groups = sort (nixos "iceberg").users.users.tux.extraGroups;
        };
        expected = {
          shell = "zsh";
          etc = "zsh on iceberg";
          groups = [ "wheel" ];
        };
      }
    );

    # The user's account and upward contributions land in each host's
    # nixosConfiguration, carrying that host's view of the user
    # (BAT define-user; MUT "Providing across entities": to-hosts, provides.<host>).
    test-upward-contribution = run { } (
      { nixos, ... }:
      {
        expr = {
          igloo = account (nixos "igloo") // {
            etc = (nixos "igloo").environment.etc."tux-shell".text;
            only = (nixos "igloo").environment.etc."tux-igloo".text;
          };
          iceberg = account (nixos "iceberg") // {
            etc = (nixos "iceberg").environment.etc."tux-shell".text;
            only = (nixos "iceberg").environment.etc ? "tux-igloo";
          };
        };
        expected = {
          igloo = {
            name = "tux";
            home = "/home/tux";
            isNormalUser = true;
            extraGroups = [ "wheel" ];
            etc = "zsh on igloo";
            only = "only igloo";
          };
          iceberg = {
            name = "tux";
            home = "/home/tux";
            isNormalUser = true;
            extraGroups = [
              "video"
              "wheel"
            ];
            etc = "fish on iceberg";
            only = false;
          };
        };
      }
    );

    # SCH "Schema Base Modules": a host field with a schema default, read by an
    # aspect; igloo sets it, iceberg keeps the default.
    test-host-setting = run { } (
      { nixos, ... }:
      {
        expr = {
          igloo = (nixos "igloo").security.sudo.execWheelOnly;
          iceberg = (nixos "iceberg").security.sudo.execWheelOnly;
        };
        expected = {
          igloo = false;
          iceberg = true;
        };
      }
    );

    # Negative control: without igloo's setting, igloo gets the schema default.
    test-no-setting-default = run { setting = false; } (
      { nixos, ... }:
      {
        expr = (nixos "igloo").security.sudo.execWheelOnly;
        expected = true;
      }
    );

    # The user's homeManager content becomes home-manager.users.tux on each
    # host, reading that host's user (MUT "Default, unidirectional";
    # BAT define-user; UR "Standalone homes": one module for hosts and homes).
    test-host-home = run { } (
      { nixos, ... }:
      let
        hm = name: (nixos name).home-manager.users.tux.home;
        pick = hm: {
          inherit (hm) username homeDirectory;
          shell = hm.sessionVariables.DEN_SHELL;
        };
      in
      {
        expr = {
          igloo = pick (hm "igloo");
          iceberg = pick (hm "iceberg");
        };
        expected = {
          igloo = {
            username = "tux";
            homeDirectory = "/home/tux";
            shell = "zsh";
          };
          iceberg = {
            username = "tux";
            homeDirectory = "/home/tux";
            shell = "fish";
          };
        };
      }
    );

    # UR "Standalone homes": a plain `tux` home is homeConfigurations.tux, its
    # user built from den.users alone (iceberg's "fish" never reaches it),
    # classes = [ home.class ], host = null.
    test-standalone-home = run { } (
      { den, home, ... }:
      let
        u = den.homes.${h}.tux.user;
        c = home "tux";
      in
      {
        expr = {
          user = {
            inherit (u) shell classes host;
          };
          out = {
            inherit (c.home) username homeDirectory;
            shell = c.home.sessionVariables.DEN_SHELL;
          };
        };
        expected = {
          user = {
            shell = "zsh";
            classes = [ "homeManager" ];
            host = null;
          };
          out = {
            username = "tux";
            homeDirectory = "/home/tux";
            shell = "zsh";
          };
        };
      }
    );
  };
}
