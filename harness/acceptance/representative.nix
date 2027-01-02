# Adapted in part from Den (github:denful/den, Apache-2.0) and changed here; see NOTICE.
# The 8-cell acceptance fixture (fixtures/den-v2-acceptance/representative.nix, which runs on Den today) on a Gen core.
#
# The fixture is one Den module; the core takes plain arguments. `form` chooses how its declarations cross:
#   verbatim   each declaration goes to the core argument of the same meaning, unchanged. A declaration the core has no
#              argument for is left out, so a cell that needs it reads a refusal or a wrong value.
#   opened     verbatim, plus one declaration for the undeclared user field `groups`, so that the reading behind that first
#              refusal shows.
#   rewritten  the same fleet restated in what this core can say. `rewrites` lists every restatement; a cell that needs
#              one is NOT a pass of the fixture, only evidence that the value is reachable.
# Every expected value is the fixture's own, copied as data.
{
  h,
  corePath,
  form,
}:
let
  np = h.np;
  sys = "x86_64-linux";
  rewritten = form == "rewritten";
  sort = np.sort np.lessThan;
  M = h.r.merge;

  bootable = {
    boot.loader.grub.enable = false;
    fileSystems."/" = {
      device = "/dev/null";
      fsType = "ext4";
    };
  };

  provides = {
    to-hosts =
      { host, user, ... }:
      {
        nixos.users.users.${user.userName}.extraGroups = user.groups;
        nixos.environment.etc."tux-shell".text = "${user.shell} on ${host.name}";
      };
    igloo.nixos.environment.etc."tux-igloo".text = "only igloo";
  };

  fleet =
    {
      override ? true,
      setting ? true,
    }:
    h.applyCore corePath (
      h.genArgs
      // {
        lib = np;
        inherit (h) terminalOf hmLib hmNixosModule;
        pkgsFor = h.pkgsFor;
        classesDecl = { };
        forwardsDecl = [ ];
        userSchema.options = {
          shell = M.mkOption {
            type = M.types.str;
            default = "bash";
          };
        }
        // np.optionalAttrs (form != "verbatim") {
          # rewrite: groups-declared
          groups = M.mkOption {
            type = M.types.listOf M.types.str;
            default = [ ];
          };
        };
        usersDecl.tux = {
          shell = M.mkDefault "zsh";
          groups = [ "wheel" ];
        };
        hostsDecl.${sys} = {
          igloo = {
            instantiate = h.nixosSystem;
            users.tux = { };
            # rewrite: host-field-restated (no kind module for hosts, so the default is written on each host)
          }
          // (
            if rewritten then
              { fields.hardened = !setting; }
            else
              np.optionalAttrs setting { hardened = false; }
          );
          iceberg = {
            instantiate = h.nixosSystem;
            users.tux = np.optionalAttrs override {
              shell = "fish";
              groups = [ "video" ];
            };
          }
          // np.optionalAttrs rewritten { fields.hardened = true; };
        };
        homesDecl = _: { ${sys}.tux = { }; };
        aspects = {
          hardening =
            { host, ... }:
            {
              nixos.security.sudo.execWheelOnly = host.hardened;
            };
          igloo.includes = [ "hardening" ] ++ np.optionals rewritten [ "fleet-default" "tux-to-hosts" "tux-igloo" ];
          iceberg.includes = [ "hardening" ] ++ np.optionals rewritten [ "fleet-default" "tux-to-hosts" ];
          tux = {
            includes = [ "den:batteries:define-user" ] ++ np.optional rewritten "fleet-default";
            homeManager =
              { user, ... }:
              {
                home.sessionVariables.DEN_SHELL = user.shell;
              };
          }
          // np.optionalAttrs (!rewritten) { inherit provides; };
        }
        // np.optionalAttrs rewritten {
          # rewrite: default-as-aspect
          fleet-default = {
            nixos = bootable;
            # Den's own test harness (nix/denTest.nix) puts this in den.default for every fixture
            homeManager.home.stateVersion = "25.11";
            includes = [ "hostname" ];
          };
          # rewrite: hostname-battery
          hostname =
            { host, ... }:
            {
              nixos.networking.hostName = host.name;
            };
          # rewrite: provides-as-host-include
          tux-to-hosts = provides.to-hosts;
          tux-igloo = provides.igloo;
        };
      }
    );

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
  # what the core publishes of an entity's users and of a home's user
  registry = c: c.registry or (throw "acceptance: this core publishes no registry");
  userAt = n: (registry full).hosts.${sys}.${n}.users.tux;
in
{
  host-outputs = {
    expr = {
      igloo = (nixos "igloo").networking.hostName;
      iceberg = (nixos "iceberg").networking.hostName;
    };
    expected = {
      igloo = "igloo";
      iceberg = "iceberg";
    };
  };
  registry-and-override = {
    expr = {
      igloo = { inherit (userAt "igloo") shell groups; };
      iceberg = {
        inherit (userAt "iceberg") shell;
        groups = sort (userAt "iceberg").groups;
      };
      registry = (registry full).users.tux.shell;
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
  };
  no-override-registry-value =
    let
      c = fleet { override = false; };
      ice = nixosOf c "iceberg";
    in
    {
      expr = {
        shell = (registry c).hosts.${sys}.iceberg.users.tux.shell;
        etc = ice.environment.etc."tux-shell".text;
        groups = sort ice.users.users.tux.extraGroups;
      };
      expected = {
        shell = "zsh";
        etc = "zsh on iceberg";
        groups = [ "wheel" ];
      };
    };
  upward-contribution = {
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
  };
  host-setting = {
    expr = {
      igloo = (nixos "igloo").security.sudo.execWheelOnly;
      iceberg = (nixos "iceberg").security.sudo.execWheelOnly;
    };
    expected = {
      igloo = false;
      iceberg = true;
    };
  };
  no-setting-default = {
    expr = (nixosOf (fleet { setting = false; }) "igloo").security.sudo.execWheelOnly;
    expected = true;
  };
  host-home = {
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
  };
  standalone-home =
    let
      u = (registry full).homes.${sys}.tux.user;
    in
    {
      expr = {
        user = { inherit (u) shell classes host; };
        out = pick full.outputs.homeConfigurations.tux.config.home;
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
    };
}
