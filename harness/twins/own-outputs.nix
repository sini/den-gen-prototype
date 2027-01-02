# What a policy has built from scopes of kinds a configuration declares itself: whose content is in it. `expected` is Den's.
{ denTest, lib, ... }:
let
  marks = {
    options.marks = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
    options.nixpkgs.hostPlatform = lib.mkOption { type = lib.types.raw; default = null; };
  };
  build = { modules, ... }: lib.sort lib.lessThan (lib.evalModules { modules = modules ++ [ marks ]; }).config.marks;
  mark = m: { tally.marks = [ m ]; };
  # flake -> organization acme, globex -> site hq (acme) ; a system -> box
  topology =
    { den, ... }:
    let p = den.lib.policy; in
    {
      den.classes.tally.description = "records";
      den.schema.organization.isEntity = true;
      den.schema.site = { isEntity = true; parent = "organization"; };
      den.schema.flake.includes = [ den.policies.to-organizations ];
      den.schema.organization.includes = [ den.policies.to-sites ({ organization, ... }: mark "org-${organization.name}") ];
      den.schema.site.includes = [ ({ organization, site, ... }: mark "site-${site.name}.${organization.name}") ];
      den.policies.to-organizations = _: map (name: p.resolve.to "organization" { organization = { inherit name; sites.hq.name = "hq"; }; }) [ "acme" "globex" ];
      den.policies.to-sites = { organization, ... }: lib.optional (organization.name == "acme") (p.resolve.to "site" { site = organization.sites.hq; });
    };
  output = at: { den, ... }: {
    den.schema.${at}.includes = [ den.policies.build ];
    den.policies.build = _: [ (den.lib.policy.instantiate { name = "out"; class = "tally"; instantiate = build; intoAttr = [ "out" ]; }) ];
  };
  hosts = {
    den.hosts.x86_64-linux.igloo.users.tux = { };
    den.aspects.igloo = mark "host";
    den.aspects.tux = mark "user";
  };
  out = { config, ... }: config.flake.out or "absent";
  cell = parts: read: expected: denTest ({ den, config, igloo, ... }@args: { imports = [ topology ] ++ parts; expr = read args; inherit expected; });
in
{
  flake.tests.own-outputs = {
    at-flake = cell [ (output "flake") ] out [ "org-acme" "org-globex" "site-hq.acme" ];
    at-flake-hosts = cell [ (output "flake") hosts ] out [ "host" "org-acme" "org-globex" "site-hq.acme" "user" ];
    # one that belongs to an organization
    at-organization = cell [
      ({ den, ... }: {
        den.schema.organization.includes = [ den.policies.build ];
        den.policies.build = { organization, ... }: [ (den.lib.policy.instantiate { name = "out"; class = "tally"; instantiate = build; intoAttr = [ "out" organization.name ]; }) ];
      })
    ] out { acme = [ "org-acme" "site-hq.acme" ]; globex = [ "org-globex" ]; };
    # the entity itself, where it was created
    entity = cell [
      ({ den, ... }: {
        den.policies.build = _: [
          (den.lib.policy.instantiate { name = "acme"; id_hash = "organization:acme"; class = "tally"; instantiate = build; intoAttr = [ "out" ]; })
        ];
        den.schema.flake.includes = [ den.policies.build ];
        den.policies.to-organizations = lib.mkForce (_: [ (den.lib.policy.resolve.to "organization" { organization = { name = "acme"; id_hash = "organization:acme"; sites.hq.name = "hq"; }; }) ]);
      })
    ] out [ "org-acme" "site-hq.acme" ];
    # What a policy gives a created scope. Den keeps the first organization's and drops the second's in silence: both are one
    # written place. The core delivers both
    policy-content = cell [ (output "flake") ({ den, ... }: {
      den.policies.gives = { organization, ... }: [ (den.lib.policy.include (mark "included-${organization.name}")) (den.lib.policy.provide { class = "tally"; module = { marks = [ "provided-${organization.name}" ]; }; }) ];
      den.schema.organization.includes = [ den.policies.gives ];
    }) ] out [ "included-acme" "org-acme" "org-globex" "provided-acme" "site-hq.acme" ];
    # an aspect that asks for a kind the organization is the parent of gets each the organization lists, created or not
    fan-out = cell [ (output "flake") { den.schema.organization.includes = [ ({ organization, site, ... }: mark "fan-${site.name}.${organization.name}") ]; } ] out [ "fan-hq.acme" "fan-hq.globex" "org-acme" "org-globex" "site-hq.acme" ];
    default = cell [ (output "flake") { den.default = mark "default"; } ] out [ "org-acme" "org-globex" "site-hq.acme" ];
    by-name = cell [ (output "flake") { den.aspects.acme = mark "by-name"; } ] out [ "org-acme" "org-globex" "site-hq.acme" ];
    own-aspect = cell [ (output "flake") ({ den, ... }: { den.policies.to-organizations = lib.mkForce (_: [ (den.lib.policy.resolve.to "organization" { organization = { name = "acme"; aspect = mark "own"; includes = [ (mark "listed") ]; }; }) ]); den.policies.to-sites = lib.mkForce (_: [ ]); }) ] out [ "listed" "org-acme" "own" ];
    with-includes = cell [ (output "flake") ({ den, ... }: { den.policies.to-organizations = lib.mkForce (_: [ (den.lib.policy.resolve.to.withIncludes "organization" [ (mark "with") ] { organization.name = "acme"; }) ]); den.policies.to-sites = lib.mkForce (_: [ ]); }) ] out [ "org-acme" "with" ];
  };
}
