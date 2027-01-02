# Whom an exclude of a policy takes (core/policy-origin.nix `taken`): { tree; } -> name -> { expr; expected; }, read by programs.zsh.
# `x-*`: asked of the records themselves, each exclude of all that are listed. `at-*`: who stands at a host, where the exclude is said there, above, and at both.
{ tree }:
let
  f = builtins.getFlake ("path:" + toString tree); lib = import (f.inputs.nixpkgs + "/lib"); x = "x86_64-linux"; t = lib.types;
  slim = q: lib.evalModules { specialArgs = q.specialArgs or { }; modules = q.modules ++ [ { config._module.freeformType = t.lazyAttrsOf t.raw; options.marks = lib.mkOption { type = t.listOf t.str; default = [ ]; }; } ]; };
  nixpkgs = { lib = lib // { nixosSystem = slim; }; outPath = f.inputs.nixpkgs.outPath; legacyPackages.${x} = { }; };
  api = import tree { inherit nixpkgs; inherit (f.inputs) gen; };
  eval = body: (lib.evalModules { specialArgs.inputs = { inherit nixpkgs; den = api; self = { }; }; modules = [ api.flakeModule ({ den, ... }: let inherit (den.lib) policy; in {
    imports = [ (body { inherit den policy lib; }) ]; den.hosts.${x}.a = { };
    den.policies = { P = { host, ... }: [ (policy.include { nixos.marks = [ "P" ]; }) ]; Q = { host, ... }: [ (policy.include { nixos.marks = [ "Q" ]; }) ]; };
    # the same name, written at another place
    den.aspects.other = { }; den.aspects.holds.policies.P = { host, ... }: [ (policy.include { nixos.marks = [ "other-P" ]; }) ];
  }) ]; }).config;
  first = eval (_: { }); second = eval (_: { }); inherit (first.den.lib) policy; inherit (first.den.policies) P Q;
  body = m: { host, ... }: [ (policy.include { nixos.marks = [ m ]; }) ];
  v = {
    inherit P Q;
    renamed = P // { name = "P2"; }; strict = policy.strict P; elsewhere = second.den.policies.P; held = first.den.aspects.holds.policies.P;
    placed = policy.mkPolicy "w" (body "w"); placed-too = policy.mkPolicy "w" (body "w-too");
    bare = { __isPolicy = true; name = "b"; fn = body "b"; }; bare-too = { __isPolicy = true; name = "b"; fn = body "b-too"; };
    changed = P // { fn = body "changed"; };
  };
  O = import (tree + "/core/policy-origin.nix");
  listed = lib.mapAttrsToList (id: value: { inherit id; origin = O.path value; value = [ value ]; strict = value.__strict or false; }) v
    # one that is known by its declaration alone
    ++ [ { id = "told"; origin = O.path P; } ];
  who = ref: lib.concatMapStringsSep " " (x: x.id) (O.taken listed { inherit ref; origin = O.path ref; });
  marks = c: lib.concatStringsSep " " (builtins.sort builtins.lessThan c.flake.nixosConfigurations.a.config.marks);
  # `list` at the host's kind, and `cut` said by a policy there, by one of the system above, and by two at once
  at = list: cut: lib.genAttrs [ "here" "above" "both" ] (by: marks (eval (a: let w = { placed = a.policy.mkPolicy "w" (body "w"); bare = { __isPolicy = true; name = "b"; fn = body "b"; }; }; in {
    den.schema.host.includes = list (a // w) ++ lib.optional (by != "above") ({ host, ... }: map a.policy.exclude (cut (a // w)));
    den.schema.flake-system.includes = lib.optional (by != "here") ({ system, ... }: map a.policy.exclude (cut (a // w)));
  })));
  all = e: { here = e; above = e; both = e; };
in {
  x-declared = { expr = who v.P; expected = "P elsewhere strict told"; };
  x-other-evaluation = { expr = who v.elsewhere; expected = "P elsewhere strict told"; };
  x-same-name-elsewhere = { expr = who v.held; expected = "held"; };
  x-renamed = { expr = who v.renamed; expected = "renamed"; };
  x-copy = { expr = who v.strict; expected = "strict"; };
  x-in-place = { expr = who v.placed; expected = "placed"; };
  x-undeclared = { expr = who v.bare; expected = "bare"; };
  x-changed = { expr = who v.changed; expected = "changed"; };
  at-declared = { expr = at (a: [ a.den.policies.P a.den.policies.Q ]) (a: [ a.den.policies.P ]); expected = all "Q"; };
  at-renamed = { expr = at (a: [ (a.den.policies.P // { name = "P2"; }) a.den.policies.Q ]) (a: [ a.den.policies.P ]); expected = all "P Q"; };
  # one made strict is its lister's: what is excluded above does not reach it
  at-copy = { expr = at (a: [ (a.policy.strict a.den.policies.P) a.den.policies.Q ]) (a: [ a.den.policies.P ]); expected = all "Q" // { above = "P Q"; }; };
  at-in-place = { expr = at (a: [ a.placed a.den.policies.Q ]) (a: [ a.placed ]); expected = all "Q"; };
  # excluded by two, one of whom is excluded himself: it is gone while one is left
  at-two = { expr = map (others: marks (eval (a: let cut = ref: { host, ... }: [ (a.policy.exclude ref) ]; in {
    den.policies = { one = cut a.den.policies.P; two = cut a.den.policies.P; three = cut a.den.policies.one; };
    den.schema.host.includes = [ a.den.policies.P a.den.policies.Q ] ++ map (n: a.den.policies.${n}) others;
  }))) [ [ "one" "two" ] [ "one" "two" "three" ] [ "one" "three" ] ]; expected = [ "Q" "Q" "P Q" ]; };
  at-undeclared = { expr = at (a: [ a.bare a.den.policies.Q ]) (a: [ a.bare ]); expected = all "Q"; };
  at-other-evaluation = { expr = at (a: [ second.den.policies.P a.den.policies.Q ]) (a: [ a.den.policies.P ]); expected = all "Q"; };
  at-other-evaluation-says = { expr = at (a: [ a.den.policies.P a.den.policies.Q ]) (a: [ second.den.policies.P ]); expected = all "Q"; };
  at-same-name-elsewhere = { expr = at (a: [ a.den.policies.P a.den.policies.Q ]) (a: [ a.den.aspects.holds.policies.P ]); expected = all "P Q"; };
}
