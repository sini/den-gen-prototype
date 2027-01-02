{ inputs, lib, ... }:
let
  names = [
    "none"
    "flake-to-systems"
    "system-to-os-outputs"
    "system-to-hm-outputs"
    "host-to-users"
    "os-to-host"
    "user-to-host"
  ];
  arm =
    n:
    let
      on = site: name: lib.optional (n == name) site.policies.${name};
      cfg =
        (lib.evalModules {
          specialArgs = { inherit inputs; };
          modules = [
            inputs.den.flakeModule
            ({ den, ... }: {
              den.systems = [ "x86_64-linux" ];
              den.schema.flake.excludes = on den "flake-to-systems";
              den.schema.flake-system.excludes = on den "system-to-os-outputs" ++ on den "system-to-hm-outputs";
              den.schema.host.excludes = on den "host-to-users" ++ on den "os-to-host" ++ on den "user-to-host";
              den.hosts.x86_64-linux.igloo.users.tux = { };
              den.homes.x86_64-linux.ann = { };
              den.aspects.igloo.os.environment.etc.os.text = "os";
              den.default.nixos.system.stateVersion = "25.11";
              den.aspects.tux.user.description = "marker";
            })
          ];
        }).config;
      c = cfg.flake.nixosConfigurations.igloo.config or { };
    in
    {
      expr = {
        hosts = builtins.attrNames (cfg.flake.nixosConfigurations or { });
        homes = builtins.attrNames (cfg.flake.homeConfigurations or { });
        user = c.users.users.tux.description or null;
        os = c.environment.etc.os.text or null;
      };
      expected =
        let
          hosts =
            !(builtins.elem n [
              "flake-to-systems"
              "system-to-os-outputs"
            ]);
          homes =
            !(builtins.elem n [
              "flake-to-systems"
              "system-to-hm-outputs"
            ]);
        in
        {
          hosts = lib.optional hosts "igloo";
          homes = lib.optional homes "ann";
          os = if hosts && n != "os-to-host" then "os" else null;
          user =
            if
              hosts
              && !(builtins.elem n [
                "host-to-users"
                "user-to-host"
              ])
            then
              "marker"
            else
              null;
        };
    };
in
{
  flake.tests.named-cells = lib.genAttrs names arm;
}
