# What each node of the aspect graph is called, as its author wrote it (core/authored.nix): `core.graph.identityOf`, `formalsOf`,
# the tree's `identity`, and `meta.aspect-chain` as it reads back. Den's values stand in harness/twins/authored.nix. Each
# `arm-*` is one seeded defect and must read otherwise.
{ h }:
let
  np = h.np;
  sys = "x86_64-linux";
  defs = value: [ { file = "cell.nix"; inherit value; } ];
  freeform = { config._module.freeformType = np.types.lazyAttrsOf np.types.raw; };
  marks = { options.marks = np.mkOption { type = np.types.listOf np.types.str; default = [ ]; }; };
  den = kernel: aspects: denFrom kernel [ aspects ] { };
  # `aspects`: one set for each module that declares some
  denFrom = kernel: aspects: more: import kernel ({
    gen = h.r;
    lib = np;
    env = { nixosSystem = { modules, ... }: np.evalModules { modules = modules ++ [ freeform marks ]; }; };
    transition = false;
    schema = defs { };
    registries = { hosts = defs { ${sys} = { igloo = { }; iceberg = { }; }; }; };
    aspects = map (value: { file = "cell.nix"; inherit value; }) aspects;
  } // more);
  m = n: { nixos.marks = [ n ]; };
  visible = { name = "visible"; } // m "v";
  # a path in one line: `.` for a slot of Gen's, `#<i>` for an unnamed part
  line = path: builtins.concatStringsSep " " (map (s: if s.structural then "." else if s.authorName != null then s.authorName else "#${toString s.unnamedIndex}") path);
  ownOnly = np.filterAttrs (id: path: !(np.hasPrefix "den:" id) && !(np.hasPrefix "den:" (builtins.head path).authorName or ""));
  sorted = np.sort np.lessThan;
  listed = d: host: sorted (map (a: "${a.identityKey} ${np.boolToString a.isNamed}") d.registry.hosts.${sys}.${host}.hasAspect.aspects);
  cells = kernel: {
    resolved-root = {
      expr = let
        d = den kernel {};
        r = d.resolveProjection "nixos" {
          name = "ice";
          __scopeHandlers.host = {state, ...}: { inherit state; resume.name = "igloo"; };
          includes = [ ({host, ...}: { name = "seen"; nixos.marks = [ host.name ]; }) ];
        };
      in [
        (sorted (map (a: a.identityKey) r.hasAspect.aspects))
        (builtins.filter (x: x != {}) (builtins.attrValues r.formalsOf))
        ((np.evalModules { modules = [ marks ] ++ r.imports; }).config.marks)
      ];
      expected = [ [ "ice" "seen" ] [ { host = "igloo"; } ] [ "igloo" ] ];
    };
    unbound = {
      expr = let
        d = den kernel { "den:unbound".includes = [ root ]; };
        root = { name = "ice"; includes = [ visible (m "u") ]; };
        r = d.resolveRun "nixos" {};
        ask = name: r.hasAspect { inherit name; meta.aspect-chain = []; };
      in [
        (sorted (map (a: a.identityKey) r.hasAspect.aspects))
        (sorted (map line (builtins.attrValues r.identityOf))) (r.hasAspect root)
        (ask "ice") (ask "absent") (builtins.attrNames ((den (h.root + "/core/kernel.nix") {}).resolve "nixos" root))
      ];
      expected = [ [ "ice" "ice/<anon>:1" "ice/visible" ] [ "" "ice" "ice #1" "ice visible" ] true true false [ "imports" ] ];
    };
    paths = {
      expr = let
        d = den kernel {
          igloo.includes = [ visible (m "b") { includes = [ ({ name = "inner"; } // m "c") (m "d") ]; } "foo/provides/bar" "provides" "x%2F{id}" ];
          foo = { name = "renamed"; provides.bar = { name = "ruby"; includes = [ (m "h") ]; }; };
          provides = m "p";
          "x/{id}" = m "x";
        };
      in sorted (map line (builtins.attrValues (ownOnly d.graph.identityOf)));
      expected = [ "igloo" "igloo #1" "igloo #2" "igloo #2 #1" "igloo #2 inner" "igloo visible" "provides" "renamed" "renamed ." "renamed . ruby" "renamed . ruby #0" "x/{id}" ];
    };
    # what a function returned: its parts stand below it, a result's name is the unnamed function's, and the entities bound
    applied = {
      expr = let
        d = den kernel { igloo.includes = [ ({ host, ... }: { includes = [ ({ name = "late"; } // m "e") (m "f") ]; }) ({ host, ... }: visible) ]; };
        bound = np.filterAttrs (_: f: f != { }) d.graph.formalsOf;
      in {
        listed = listed d "igloo";
        bound = sorted (map (id: "${line d.graph.identityOf.${id}} ${builtins.toJSON bound.${id}}") (builtins.attrNames bound));
      };
      expected = {
        listed = [ "default true" "igloo true" "igloo/<anon>:0 false" "igloo/<anon>:0/<anon>:1 false" "igloo/<anon>:0/late false" "visible true" ];
        bound = [ "igloo #0 {\"host\":\"igloo\"}" "visible {\"host\":\"igloo\"}" ];
      };
    };
    # an aspect that is a function keeps its name, and what the function returned stands below `<anon>:0`; so does a function
    # inside its result. A function whose result has a name is called by it alone
    function-places = {
      expr = let
        fn = result: { host, ... }: result;
        inner = { name = "inner"; } // m "i";
        d = den kernel { igloo.includes = [ "role" "foo/provides/bar" "called" ]; role = fn { includes = [ inner (fn { includes = [ inner ]; }) (fn { name = "mid"; includes = [ inner ]; }) ]; }; foo.provides.bar = fn { includes = [ inner ]; }; called = fn { name = "ruby"; }; };
      in listed d "igloo";
      expected = [ "called true" "default true" "foo/bar true" "foo/bar/inner true" "igloo true" "mid true" "mid/inner true" "role true" "role/<anon>:0 false" "role/<anon>:0/<anon>:1 false" "role/<anon>:0/<anon>:1/inner false" "role/<anon>:0/inner false" "ruby true" ];
    };
    # an aspect defined at several places: each function is one entry of the one list. A kernel is handed the last definition first
    several = {
      expr = let
        fn = result: { host, ... }: result;
        d = denFrom kernel (np.reverseList [
          { igloo.includes = [ "role" ]; }
          { role = fn { includes = [ visible ]; }; }
          { role.includes = [ (m "a") (visible // { name = "static"; }) ]; }
          { role = { user, ... }: { includes = [ visible ]; }; }
          { role = fn { name = "own"; includes = [ (m "b") ]; }; }
        ]) { };
      in listed d "igloo";
      expected = [ "default true" "igloo true" "own/<anon>:0 false" "role true" "role/<anon>:0 false" "role/<anon>:0/visible false" "role/<anon>:1 false" "role/<anon>:4 false" "role/static true" ];
    };
    # `den.default`, a kind and an entity's record are called as Den calls them; an entry stands once, whoever brings it
    places = {
      expr = let
        d = denFrom kernel [ { } ] {
          default = defs { includes = [ visible ]; };
          schema = defs { host.includes = [ { name = "kind"; } ]; };
          registries.hosts = defs { ${sys}.igloo = { includes = [ { name = "record"; } (m "r") ]; users.tux = { }; }; };
        };
      in listed d "igloo";
      expected = [ "default true" "default/visible true" "host/<anon>:2 false" "host/kind true" "host/record true" "igloo true" "tux true" ];
    };
    # a reference written by hand finds what a function returned, at the place it is called by and at no other
    asked = {
      expr = let
        d = den kernel { igloo.includes = [ "role" ]; role = { host, ... }: { includes = [ visible ]; }; };
        has = d.registry.hosts.${sys}.igloo.hasAspect;
        ask = chain: { name = "visible"; meta.aspect-chain = chain; };
        all = [ (ask [ "role" "<anon>:0" ]) (ask [ "role" ]) { name = "<anon>:0"; meta.aspect-chain = [ "role" ]; } ];
              delivered = (d.graph.hasAspect "host/${sys}/igloo").forClass "nixos";
      in [ (map has all) (map delivered all) (map has.forAnyClass all) (map has has.aspects) ];
      expected = [ [ true false true ] [ true false true ] [ true false true ] [ true true true true true ] ];
    };
    # an exclude on another host keeps the names here (excludes.nix puts the parts into nodes of its own)
    gated = {
      expr = let
        d = den kernel {
          igloo.includes = [ "role" ];
          iceberg = { includes = [ "role" ]; excludes = [ (d.aspects.role) ]; };
          role = { name = "renamed"; includes = [ visible (m "b") ]; };
        };
      in { igloo = listed d "igloo"; iceberg = listed d "iceberg"; };
      expected = { igloo = [ "default true" "igloo true" "renamed true" "renamed/<anon>:1 false" "renamed/visible true" ]; iceberg = [ "default true" "iceberg true" ]; };
    };
    chain = {
      expr = let
        d = den kernel { foo = { name = "renamed"; provides.bar = { name = "ruby"; provides.baz = m "z"; }; in' = m "i"; }; provides.bar = m "b"; carried.provides.here = d.aspects.foo.provides.bar; }; a = d.aspects;
      in map (x: x.meta.aspect-chain) [ a.foo a.foo.provides.bar a.foo._.bar.provides.baz a.foo.in' a.provides.bar a.carried.provides.here ];
      expected = [ [ ] [ "renamed" ] [ "renamed" "ruby" ] [ "renamed" ] [ "provides" ] [ "renamed" ] ];
    };
    # a reference written by hand names an aspect by that chain
    by-hand = {
      expr = let
        d = den kernel { igloo.includes = [ "foo/provides/bar" ]; foo = { name = "renamed"; provides.bar = m "a"; provides.other = m "o"; }; };
        ask = name: d.registry.hosts.${sys}.igloo.hasAspect { inherit name; meta.aspect-chain = [ "renamed" ]; };
      in [ (ask "bar") (ask "other") ];
      expected = [ true false ];
    };
  };
  arm = file: cell: from: to: (cells (h.seedTree "kernel-no-${cell}" (h.root + "/core") file from to)).${cell};
in
cells (h.root + "/core/kernel.nix")
// {
  arm-unbound = arm "membership.nix" "unbound" "if unbound != null then\n      id == unbound\n    else if" "if";
  arm-paths = arm "authored.nix" "paths" "if key == \"provides\" && builtins.length loc > 1 then" "if key == \"provides\" then";
  arm-applied = arm "authored.nix" "applied" "result == null then" "true then";
  arm-function-places = arm "authored.nix" "function-places" "functions = path ++ [ (unnamed 0) ];" "functions = path;";
  arm-function-places-inner = arm "kernel.nix" "function-places" "__returned = true;" "__returned = false;";
  arm-several = arm "kernel.nix" "several" "located reg.id (prepare result)" "prepare result";
  arm-several-required = arm "membership.nix" "several" "builtins.all (n: formals ? \${n}) (requiredBy f)" "true";
  arm-places = arm "kernel.nix" "places" "\"den:default\" = { name = \"default\"; };" "";
  arm-places-before = arm "kernel.nix" "places" "before = builtins.length kinds.\${n.kind}.includes - " "before = 0 - ";
  arm-places-once = arm "membership.nix" "places" "builtins.attrValues (lib.listToAttrs (map (e: lib.nameValuePair e.identityKey e) (" "lib.id (lib.id (map lib.id (";
  arm-asked = arm "membership.nix" "asked" "if written then called.\${node} ? \${builtins.concatStringsSep \"/\" (pathOf ref)} else" "id != null &&";
  arm-asked-class = arm "membership.nix" "asked" "|| written && (let e = eidOf l.items.\${k}; in e != null && authored.render paths.\${e} == wanted)" "";
  arm-gated = arm "excludes.nix" "gated" "id: parts.\${id} or id;" "id: id;";
  arm-chain = arm "kernel.nix" "chain" "if slot then names else names ++ [ v.name ]" "names ++ [ v.name ]";
  arm-by-hand = arm "membership.nix" "by-hand" "if ref.meta.aspect-chain or null == null then [ ] else ref.meta.aspect-chain" "[ ]";
}
