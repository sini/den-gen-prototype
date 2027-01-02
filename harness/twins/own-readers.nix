# Who reads an attribute a scope above the hosts sends, and what `provides` and a policy of such a scope reach. `expected` is Den's.
{ denTest, lib, ... }:
let
  base = { den, ... }: {
    den.schema.environment.isEntity = true;
    den.schema.host.parent = "environment";
    den.schema.user.classes = [ "homeManager" ];
    den.attributes.dirs.description = "d";
    den.hosts.x86_64-linux = { igloo.users.tux = { }; iceberg.users.tux = { }; };
    den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
    den.schema.flake.includes = [ den.policies.to-environment ];
    den.policies.to-environment = _: [ (den.lib.policy.resolve.to "environment" { environment = { name = "prod"; aspect = den.aspects.prod-env; }; }) ];
    den.policies.to-hosts = { environment, ... }: lib.concatMap (host: [ (den.lib.policy.resolve.to "host" { inherit host; }) (den.lib.policy.instantiate host) ]) (builtins.attrValues den.hosts.x86_64-linux);
    den.schema.environment.includes = [ den.policies.to-hosts ];
    den.aspects.prod-env = { };
    den.aspects.igloo.nixos = { dirs, lib, ... }: { options.sees = lib.mkOption { type = lib.types.raw; }; config.sees = dirs; };
    den.default.homeManager.home.stateVersion = "25.11";
    den.aspects.tux.homeManager = { dirs, lib, ... }: { options.sees = lib.mkOption { type = lib.types.raw; }; config.sees = dirs; };
  };
  sees = { igloo, tuxHm, ... }: { host = lib.sort lib.lessThan igloo.sees; user = lib.sort lib.lessThan tuxHm.sees; };
  send = predicate: { den, ... }: {
    den.aspects.prod-env.dirs = [ "env" ];
    den.schema.environment.includes = [ den.policies.send ];
    den.policies.send = { environment, ... }: [ (den.lib.policy.pipe.from "dirs" [ (den.lib.policy.pipe.broadcast predicate) ]) ];
  };
  etc = { igloo, ... }: builtins.filter (lib.hasPrefix "mark-") (builtins.attrNames igloo.environment.etc);
  gives = to: { den.aspects.prod-env.provides.${to}.nixos.environment.etc."mark-given".text = "g"; };
  fires = policy: { den, ... }: { den.policies.p = policy den; den.schema.environment.includes = [ den.policies.p ]; };
  content = den: name: den.lib.policy.include { nixos.environment.etc."mark-${name}".text = "p"; };
  off = { den.migrations.user-host-content.acknowledged = true; };
  cell = parts: read: expected: denTest ({ den, config, igloo, tuxHm, ... }@args: { imports = [ base ] ++ parts; expr = read args; inherit expected; });
in
{
  flake.tests.own-readers = {
    # what a policy sends to a host its users read too where they have nothing of their own; the core gives them nothing yet
    # (a pipe)
    sent-to-hosts = cell [ (send ({ host, user ? null, ... }: user == null)) ] sees { host = [ "env" ]; user = [ "env" ]; };
    sent-to-users = cell [ (send ({ host, user, ... }: true)) ] sees { host = [ "env" ]; user = [ "env" ]; };
    not-sent = cell [ { den.aspects.prod-env.dirs = [ "env" ]; } ] sees { host = [ ]; user = [ ]; };
    host-own = cell [ { den.aspects.igloo.dirs = [ "host" ]; } ] sees { host = [ "host" ]; user = [ ]; };
    host-and-user = cell [ { den.aspects.igloo.dirs = [ "host" ]; den.aspects.tux.dirs = [ "user" ]; } ] sees { host = [ "host" ]; user = [ "user" ]; };
    sent-and-user = cell [ (send ({ host, user ? null, ... }: user == null)) { den.aspects.tux.dirs = [ "user" ]; } ] sees { host = [ "env" ]; user = [ "user" ]; };
    to-users = cell [ (gives "to-users") off ] etc [ "mark-given" ];
    to-hosts = cell [ (gives "to-hosts") ] etc [ ];
    to-hosts-off = cell [ (gives "to-hosts") off ] etc [ ];
    to-host-name = cell [ (gives "igloo") ] etc [ ];
    to-user-name = cell [ (gives "tux") ] etc [ "mark-given" ];
    to-user-name-off = cell [ (gives "tux") off ] etc [ "mark-given" ];
    policy-host = cell [ (fires (den: { host, ... }: [ (content den host.name) ])) ] etc [ "mark-igloo" ];
    policy-user = cell [ (fires (den: { host, user, ... }: [ (content den user.name) ])) ] etc [ "mark-tux" ];
    policy-user-off = cell [ (fires (den: { host, user, ... }: [ (content den user.name) ])) off ] etc [ "mark-tux" ];
    policy-both = cell [ (fires (den: { environment, host, ... }: [ (content den "${environment.name}-${host.name}") ])) ] etc [ "mark-prod-igloo" ];
    policy-optional = cell [ (fires (den: { environment, host ? null, ... }: [ (content den (if host == null then "env" else host.name)) ])) ] etc [ ];
    policy-optional-late = cell [ (fires (den: { environment, host ? null, ... }: lib.optional (host != null) (content den host.name))) ] etc [ ];
    # registered at the root and asking for what stands below it. The flake creates these environments, so nothing in them is
    # below a system, and a system's policy does not reach it
    root-host = cell [ ({ den, ... }: { den.policies.p = { host, ... }: [ (content den host.name) ]; den.schema.flake.includes = [ den.policies.p ]; }) ] etc [ "mark-igloo" ];
    root-user = cell [ ({ den, ... }: { den.policies.p = { host, user, ... }: [ (content den user.name) ]; den.schema.flake-system.includes = [ den.policies.p ]; }) ] etc [ ];
    root-user-accepted = cell [ ({ den, ... }: { den.policies.p = { host, user, ... }: [ (content den user.name) ]; den.schema.flake-system.includes = [ den.policies.p ]; den.schema.host.includes = [ den.batteries.user-aspects ]; }) ] etc [ ];
    root-user-home = denTest ({ den, tuxHm, ... }: { imports = [ base ]; den.policies.p = { host, user, ... }: [ (den.lib.policy.include { homeManager.home.sessionVariables.FROM = user.name; }) ]; den.schema.flake-system.includes = [ den.policies.p ]; expr = tuxHm.home.sessionVariables.FROM or "none"; expected = "none"; });
    root-user-home-flake = denTest ({ den, tuxHm, ... }: { imports = [ base ]; den.policies.p = { user, ... }: [ (den.lib.policy.include { homeManager.home.sessionVariables.FROM = user.name; }) ]; den.schema.flake.includes = [ den.policies.p ]; expr = tuxHm.home.sessionVariables.FROM or "none"; expected = "tux"; });
    root-both = cell [ ({ den, ... }: { den.policies.p = { host, user, ... }: [ (content den user.name) ]; den.schema.flake-system.includes = [ den.policies.p ]; den.schema.host.includes = [ den.policies.p ]; }) ] etc [ "mark-tux" ];
    root-environment = cell [ ({ den, ... }: { den.policies.p = { environment, ... }: [ (content den environment.name) ]; den.schema.flake.includes = [ den.policies.p ]; }) ] etc [ ];
    policy-excluded = cell [ (fires (den: { host, ... }: [ (content den host.name) ])) ({ den, ... }: { den.schema.environment.excludes = [ den.policies.p ]; }) ] etc [ ];
  };
}
