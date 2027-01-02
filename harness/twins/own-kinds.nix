# Kinds a configuration declares itself, above the host: what stands in an environment that no registry lists. `expected` is Den's.
{ denTest, lib, ... }:
let
  marks = etc: builtins.sort (a: b: a < b) (builtins.filter (lib.hasPrefix "mark-") (builtins.attrNames etc));
  base = {
    den.default.nixos = {
      boot.loader.grub.enable = false;
      fileSystems."/" = { device = "/dev/null"; fsType = "auto"; };
      environment.etc."mark-base".text = "b";
    };
    den.schema.user.classes = [ "homeManager" ];
    den.default.homeManager.home.stateVersion = "25.11";
    den.hosts.x86_64-linux.igloo.users.tux = { };
  };
  above = {
    den.schema.environment.isEntity = true;
    den.schema.host.parent = "environment";
  };
  walk =
    names:
    { den, ... }:
    let p = den.lib.policy; in
    {
      den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
      den.policies.to-environments =
        { system, ... }:
        map (n: p.resolve.to "environment" { environment = { name = n; aspect = den.aspects."${n}-env"; }; }) names;
      den.policies.to-hosts =
        { environment, ... }:
        lib.concatMap (host: [ (p.resolve.to "host" { inherit host; }) (p.instantiate host) ]) (
          builtins.attrValues den.hosts.x86_64-linux
        );
      den.schema.flake-system.includes = [ den.policies.to-environments ];
      den.schema.environment.includes = [ den.policies.to-hosts ];
      den.aspects = lib.genAttrs (map (n: "${n}-env") names) (_: { });
    };
  cell = parts: read: expected: denTest ({ den, igloo, config, ... }@args: { imports = [ base ] ++ parts; expr = read args; inherit expected; });
  etc = { igloo, ... }: marks igloo.environment.etc;
  reads = {
    den.schema.host.includes = [ ({ environment, host, ... }: { nixos.environment.etc."mark-env".text = "${environment.name}/${host.name}"; }) ];
  };
in
{
  flake.tests.own-kinds = {
    # nobody creates an environment: the host stands as if its kind had no parent
    nobody = cell [ above ] etc [ "mark-base" ];
    nobody-reads = cell [ above reads ] etc [ "mark-base" ];
    nobody-main = cell [ above ] ({ den, ... }: den.hosts.x86_64-linux.igloo.mainModule ? imports) true;
    walked = cell [ above (walk [ "prod" ]) ] etc [ "mark-base" ];
    walked-reads = cell [ above (walk [ "prod" ]) reads ] ({ igloo, ... }: igloo.environment.etc."mark-env".text) "prod/igloo";
    # the same without the declared parent
    no-parent-reads = cell [ { den.schema.environment.isEntity = true; } (walk [ "prod" ]) reads ] ({ igloo, ... }: igloo.environment.etc."mark-env".text) "prod/igloo";
    # content the environment itself holds
    env-aspect = cell [ above (walk [ "prod" ]) { den.aspects.prod-env.nixos.environment.etc."mark-of-env".text = "e"; } ] etc [ "mark-base" ];
    env-kind-content = cell [ above (walk [ "prod" ]) { den.schema.environment.includes = [ { nixos.environment.etc."mark-of-kind".text = "e"; } ]; } ] etc [ "mark-base" ];
    env-to-users = cell [ above (walk [ "prod" ]) { den.aspects.prod-env.provides.to-users.nixos.environment.etc."mark-to-users".text = "e"; } ] etc [ "mark-base" "mark-to-users" ];
    env-to-users-home = cell [ above (walk [ "prod" ]) { den.aspects.prod-env.provides.to-users.homeManager.home.file."mark-hm".text = "e"; } ] ({ igloo, ... }: marks igloo.home-manager.users.tux.home.file) [ "mark-hm" ];
    env-excludes = cell [ above (walk [ "prod" ]) ({ den, ... }: {
      den.aspects.dropped.nixos.environment.etc."mark-dropped".text = "d";
      den.aspects.igloo.includes = [ den.aspects.dropped ];
      den.schema.environment.excludes = [ den.aspects.dropped ];
    }) ] etc [ "mark-base" ];
    # an aspect that asks for the environment and the host, included by the environment: it stands in the environment, for each host there
    env-fans-out = cell [ above (walk [ "prod" ]) { den.schema.environment.includes = [ ({ environment, host, ... }: { nixos.environment.etc."mark-fan-${host.name}".text = environment.name; }) ]; } ] etc [ "mark-base" ];
    main-same = cell [ above (walk [ "prod" ]) reads ] (
      { den, igloo, ... }:
      let h = den.hosts.x86_64-linux.igloo;
      in marks (h.instantiate { modules = [ h.mainModule { nixpkgs.hostPlatform = h.system; } ]; }).config.environment.etc == marks igloo.environment.etc
    ) true;
  };
}
