# Kinds a configuration declares itself, over light evaluations: what stands in a scope a policy creates, and what is built from
# one. Den's values beside these are in harness/twins/own-*.nix and inherits.nix. Each `arm-*` is one seeded defect.
{ h }:
let
  np = h.np;
  sys = "x86_64-linux";
  defs = value: [ { file = "cell.nix"; inherit value; } ];
  freeform = { config._module.freeformType = np.types.lazyAttrsOf np.types.raw; };
  marks = { options.marks = np.mkOption { type = np.types.listOf np.types.str; default = [ ]; }; };
  users = { options.home-manager.users = np.mkOption { type = np.types.attrsOf (np.types.submoduleWith { modules = [ freeform marks ]; }); default = { }; }; };
  accounts = { options.users.users = np.mkOption { type = np.types.attrsOf (np.types.submodule freeform); default = { }; }; };
  evaluate = { modules, ... }: np.evalModules { modules = modules ++ [ freeform marks accounts ]; };
  den = kernel: f: let d = import kernel ({
    gen = h.r;
    lib = np;
    env = { nixosSystem = evaluate; homeManagerModules.nixos = users; };
    transition = false;
    registries.hosts = defs { ${sys} = { igloo.users.tux = { }; iceberg = { }; }; };
  } // f d); in d;
  mark = m: { nixos.marks = [ m ]; };
  sorted = np.sort np.lessThan;
  read = v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "refused";
  of = d: name: sorted d.outputs.nixosConfigurations.${name}.config.marks;
  api = (import (h.root + "/core/policy-api.nix") { lib = np; }).policy;
  policy = api.mkPolicy;
  # a system creates the environments, each environment its hosts and has them built
  fleet = { environments ? [ "prod" ], schema ? (_: { }), aspects ? (_: { }), hosts ? (d: _: builtins.attrValues d.registry.hosts.${sys}), built ? (_: true) }: d:
    let p = api; in {
      schema = defs {
        environment = np.mkMerge [ { isEntity = true; } (schema d).environment or { } ];
        host = np.mkMerge [ { parent = "environment"; } (schema d).host or { } ];
        flake-system = {
          includes = [ (policy "to-environments" ({ system, ... }: map (n: p.resolve.to "environment" { environment = { name = n; aspect = d.aspects."${n}-env"; }; }) environments)) ];
          excludes = [ { __isPolicy = true; name = "system-to-os-outputs"; fn = _: [ ]; } ];
        };
      } ++ defs { environment.includes = [ (policy "to-hosts" ({ environment, ... }: np.concatMap (host: [ (p.resolve.to "host" { inherit host; }) ] ++ np.optional (built environment.name) (p.instantiate host)) (hosts d environment.name))) ]; };
      aspects = defs (np.recursiveUpdate (np.genAttrs (map (n: "${n}-env") environments ++ [ "igloo" "iceberg" "tux" ]) (_: { })) (aspects d));
      builtinPolicies = [ "system-to-os-outputs" ];
    };
  # what is built from scopes: organizations, each with a site
  organizations = { schema ? (_: { }), class ? "nixos" }: d:
    let p = api; in {
      registries.hosts = defs { };
      declaredSystems = [ sys ];
      schema = defs { organization.isEntity = true; site = { isEntity = true; parent = "organization"; }; } ++ defs {
        flake.includes = [
          (policy "to-organizations" (_: map (name: p.resolve.to "organization" { organization = { inherit name; sites.hq.name = "hq-${name}"; }; }) [ "a" "b" ]))
          (policy "build" (_: [ (p.instantiate { name = "out"; inherit class; instantiate = m: (evaluate m).config.marks; intoAttr = [ "out" ]; }) ]))
        ];
        organization.includes = [ ({ organization, ... }: mark organization.name) ];
      } ++ defs (schema d);
    };
  cells = kernel: {
    inside = {
      expr = of (den kernel (fleet { schema = _: { host.includes = [ ({ environment, host, ... }: mark "${environment.name}-${host.name}") ]; }; })) "igloo";
      expected = [ "prod-igloo" ];
    };
    # an aspect that asks for the environment stands nowhere where there is none
    outside = {
      expr = sorted (den kernel (d: { schema = defs { environment.isEntity = true; host = { parent = "environment"; includes = [ ({ environment, ... }: mark "in") (mark "host") ]; }; }; })).outputs.nixosConfigurations.igloo.config.marks;
      expected = [ "host" ];
    };
    environment-excludes = {
      expr = of (den kernel (fleet { schema = d: { environment.excludes = [ d.aspects.dropped ]; }; aspects = _: { dropped = mark "dropped"; igloo = { includes = [ "dropped" ]; nixos.marks = [ "igloo" ]; }; }; })) "igloo";
      expected = [ "igloo" ];
    };
    environment-provides = {
      expr = of (den kernel (fleet { aspects = _: { prod-env = mark "not here" // { provides.to-users = mark "to-users"; }; }; })) "igloo";
      expected = [ "to-users" ];
    };
    # its policy that asks for a host fires at each, one that could fire at the environment fires there and once
    environment-policies = {
      expr = of (den kernel (fleet { schema = d: { environment.includes = [
        (policy "at-host" ({ environment, host, ... }: [ (api.include (mark "at-${host.name}")) ]))
        (policy "optional" ({ environment, host ? null, ... }: [ (api.include (mark "optional")) ]))
      ]; }; })) "igloo";
      expected = [ "at-igloo" ];
    };
    # the module of a host nothing builds is what stands in the one scope of its parent's kind
    main-module = {
      expr = let
        main = environments: d: (evaluate { modules = [ d.registry.hosts.${sys}.igloo.mainModule ]; }).config.marks;
        with' = args: den kernel (fleet ({ schema = _: { host.includes = [ ({ environment, ... }: mark environment.name) ]; }; built = _: false; } // args));
      in { one = read (main [ ] (with' { })); two = read (main [ ] (with' { environments = [ "a" "b" ]; })); shape = (with' { environments = [ "a" "b" ]; }).registry.hosts.${sys}.igloo.mainModule ? imports; };
      expected = { one = [ "prod" ]; two = "refused"; shape = true; };
    };
    built = {
      expr = sorted (den kernel (organizations { })).outputs.out;
      expected = [ "a" "b" ];
    };
    built-undeclared = {
      expr = read (den kernel (organizations { class = "nobody"; })).outputs.out;
      expected = "refused";
    };
    # what an entity lists of a kind it is the parent of; two kinds side by side are refused
    listed = {
      expr = let c = aspect: read (sorted (den kernel (organizations { schema = _: { organization.includes = [ aspect ]; room = { isEntity = true; parent = "organization"; }; }; })).outputs.out); in {
        one = c ({ organization, site, ... }: mark "${organization.name}-${site.name}");
        pair = c ({ site, room, ... }: mark "pair");
      };
      expected = { one = [ "a" "a-hq-a" "b" "b-hq-b" ]; pair = [ "a" "b" ]; };
    };
    pair = {
      expr = read (of (den kernel (d: {
        schema = defs { pet = { isEntity = true; parent = "host"; }; };
        registries.hosts = defs { ${sys}.igloo = { users.tux = { }; pets.rex.name = "rex"; }; };
        aspects = defs { igloo.includes = [ ({ user, pet, ... }: mark "pair") ]; };
      })) "igloo");
      expected = "refused";
    };
    # a kind written from another reads the schema while it is read
    inherits = {
      expr = let d = den kernel (d: { schema = defs { site = { inherits = [ d.schema.conf ]; options.code = np.mkOption { default = "s"; }; }; }; }); in { inherit (d.schema.site) kind isEntity; };
      expected = { kind = "site"; isEntity = true; };
    };
    enforcement = {
      expr = let k = vs: read (den kernel (_: { schema = np.concatMap (v: defs { host.policyEnforcement = v; }) vs; })).schema.host.policyEnforcement; in [ (k [ ]) (k [ "strict" "lenient" ]) (k [ "lenient" "per-policy" ]) (k [ "never" "strict" ]) ];
      expected = [ null "strict" "per-policy" "refused" ];
    };
  };
  armOf = file: cell: from: to: let seeded = h.seedTree "kernel-own-${cell}" (h.root + "/core") file from to; in builtins.seq seeded (cells seeded).${cell};
  arm = armOf "kernel.nix";
in
cells (h.root + "/core/kernel.nix")
// {
  arm-inside = arm "inside" "n // { parent = scopeAbove f; }" "n";
  arm-excludes = arm "environment-excludes" "// { kinds = [ kind ]; below = !(isTopKind kind); }" "// { kinds = [ ]; below = false; }";
  arm-provides = arm "environment-provides" "(builtins.tail (ancestorsOf user));" "[ (hostOf user) ];";
  arm-again = armOf "effects.nix" "environment-policies" "before = row.before // up.opened.before;" "inherit (row) before;";
  arm-main-own = arm "main-module" "if scoped || !walked ||" "if true ||";
  arm-built = arm "built" "whole = if scoped || createdFrames == [ ] then null else viewOf null;" "whole = null;";
  arm-undeclared = arm "built-undeclared" "if !(classesOf ? \${t.class}) then" "if false then";
  arm-listed = arm "listed" "[ listed ] ++ listedIn [ ] listed" "[ ]";
  arm-pair = arm "pair" "if product != null then product else" "";
  arm-enforcement = armOf "kinds.nix" "enforcement" "rank a >= rank b" "rank a <= rank b";
}
