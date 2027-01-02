# When are two things that policies bring one (core/same.nix)? Read on a built host and its user's home; harness/twins/same.nix has the
# same questions beside Den. Something delivered twice reads "twice". Each `arm-*` is one seeded defect and must read otherwise.
{ h }:
let
  np = h.np;
  b = builtins;
  p = (import (h.root + "/core/policy-api.nix") { lib = np; }).policy;
  k = m: { nixos.says.${m} = true; };
  hm = m: { homeManager.says.${m} = true; };
  P = name: xs: p.mkPolicy name ({ host, ... }: map p.include xs);
  D = m: { host, ... }: [ (p.include (k m // hm m)) ];
  once = says: b.concatMap (m: if (b.tryEval (b.deepSeq says.${m} true)).success then [ m ] else [ "twice" ]) (b.attrNames says);
  programs = kernel:
    let
      fleet = args: (import ../membership/fleet.nix { inherit h kernel; }) ({ hosts.igloo = [ "tux" ]; transition = false; } // args);
      see = d: let c = d.config.igloo; in { host = once c.says; home = once (c.home-manager.users.tux.says or { }); };
      of = f: see (fleet { aspects = a: { tux = { }; } // f a; });
      sibling = name: body: let o = other (_: { a.policies.d = body; }); in see (fleet {
        hosts = { igloo = [ "tux" ]; ${name} = [ ]; };
        aspects = a: { tux = { }; a.policies.d = D "own"; igloo.includes = [ a.a.policies.d ]; ${name}.includes = [ o.a.policies.d ]; };
      });
      other = f: (fleet { aspects = f; }).aspects;
    in
    {
      # one declaration by many roads
      aspect = of (a: { b = k "b"; role.includes = [ a.b ]; igloo.includes = [ a.b a.role (P "t" [ a.b ]) (P "u" [ a.role ]) ]; });
      parts = of (a: { b.includes = [ (k "part") ({ host, ... }: k "fn") (P "v" [ (k "v") ]) ]; igloo.includes = [ a.b (P "t" [ a.b ]) (P "u" [ a.b ]) ]; });
      function = of (a: { b = { host, ... }: k host.name // { includes = [ (k "part") ]; }; igloo.includes = [ a.b (P "t" [ a.b ]) ]; });
      policy = of (a: { a.policies.d = D "d"; role.includes = [ a.a.policies.d ]; igloo.includes = [ a.a.policies.d a.role { includes = [ a.a.policies.d ]; } (P "t" [ a.a.policies.d ]) ]; });
      # a host and its user are two
      entities = of (a: { a.policies.d = D "d"; role.includes = [ a.a.policies.d ]; igloo.includes = [ a.role ]; tux.includes = [ a.role ]; });
      default = see (fleet { aspects = _: { igloo = { }; tux = { }; }; default.includes = [ (P "t" [ (k "b" // hm "b") ]) ]; });
      # what can be told apart: both
      renamed = of (a: { b = k "b"; igloo.includes = [ a.b (P "t" [ (a.b // k "bb" // { name = "bb"; }) ]) ]; });
      renamed-function = of (a: { b = { host, ... }: k "b"; igloo.includes = [ (P "t" [ a.b ]) (P "u" [ (a.b // { name = "bb"; }) ]) ]; });
      conflict = let o = other (_: { b = k "other" // { name = "n"; }; }); in of (a: { b = k "own" // { name = "n"; }; igloo.includes = [ a.b (P "t" [ o.b ]) ]; });
      path = let o = other (_: { c = k "other"; }); in of (a: { b = k "own"; igloo.includes = [ a.b (P "t" [ o.c ]) ]; });
      places = of (_: { igloo.includes = [ { includes = [ (P "t" [ (k "1") ]) ]; } { includes = [ (P "t" [ (k "2") ]) ]; } ]; });
      helper = of (a: { a.policies.d = D "1"; c.policies.d = D "2"; igloo.includes = [ a.a.policies.d { includes = [ a.c.policies.d ]; } ]; });
      # a changed copy alone keeps its change
      edited = of (a: { b = k "b"; a.policies.d = D "d"; igloo.includes = [ (P "t" [ (a.b // k "edit") ]) a.a.policies.d (a.a.policies.d // { fn = D "changed"; }) ]; });
      # THE LIMIT: one origin, path and name, two contents. The first stays
      limit = let o = other (_: { b = k "other"; a.policies.d = D "other"; }); in of (a: { b = k "own"; a.policies.d = D "own-p"; igloo.includes = [ a.b (P "t" [ o.b ]) a.a.policies.d o.a.policies.d ]; });
      # the way out for a policy: a name of its own, where it is declared or on the value
      limit-policy-named = let o = other (_: { a.policies.theirs = D "other"; }); in of (a: { a.policies.d = D "own"; igloo.includes = [ a.a.policies.d { includes = [ o.a.policies.theirs ]; } ]; });
      limit-policy-renamed = let o = other (_: { a.policies.d = D "other"; }); in of (a: { a.policies.d = D "own"; igloo.includes = [ a.a.policies.d { includes = [ (o.a.policies.d // { name = "theirs"; }) ]; } ]; });
      # one value nobody declared, written twice: two places (as the base; Den once)
      undeclared = let u = P "u" [ (k "u") ]; in of (_: { igloo.includes = [ u u ]; });
      # an entity has the body it reached: not a sibling host's, sorted before it or after it, nor its host's
      own-first = sibling "aaa" (D "third"); own-last = sibling "zzz" (D "third");
      own-first-throws = sibling "aaa" (_: throw "sibling"); own-last-throws = sibling "zzz" (_: throw "sibling");
      own-user = let o = other (_: { a.policies.d = D "other"; }); in of (a: { a.policies.d = D "own"; igloo.includes = [ a.a.policies.d ]; tux.includes = [ o.a.policies.d ]; });
      # a class nobody delivers is not read
      unread = of (_: { igloo.includes = [ (P "t" [ (k "a" // { homeManager = throw "unread"; }) ]) ]; tux.includes = [ (P "t" [ (hm "a" // { nixos = throw "unread"; }) ]) ]; });
    };
  is = host: home: { inherit host home; };
  expected = {
    aspect = is [ "b" ] [ ]; parts = is [ "fn" "part" "v" ] [ ]; function = is [ "igloo" "part" ] [ ]; policy = is [ "d" ] [ ];
    entities = is [ "d" ] [ "d" ]; default = is [ "b" ] [ "b" ];
    renamed = is [ "b" "bb" ] [ ]; renamed-function = is [ "twice" ] [ ]; conflict = is [ "other" "own" ] [ ]; path = is [ "other" "own" ] [ ]; places = is [ "1" "2" ] [ ]; helper = is [ "1" "2" ] [ ];
    edited = is [ "changed" "d" "edit" ] [ ]; limit = is [ "own" "own-p" ] [ ]; limit-policy-named = is [ "other" "own" ] [ ]; limit-policy-renamed = is [ "other" "own" ] [ ]; undeclared = is [ "twice" ] [ ]; own-first = is [ "own" ] [ ]; own-last = is [ "own" ] [ ]; own-first-throws = is [ "own" ] [ ]; own-last-throws = is [ "own" ] [ ]; own-user = is [ "own" ] [ "other" ]; unread = is [ "a" ] [ "a" ];
  };
  cells = kernel: let ps = programs kernel; in np.mapAttrs (n: e: { expr = ps.${n}; expected = e; }) expected;
  arm = file: cell: from: to: (cells (h.seedTree "kernel-same-${cell}" (h.root + "/core") file from to)).${cell};
in
cells (h.root + "/core/kernel.nix")
// {
  arm-by-place = arm "same.nix" "aspect" "if !(v ? key && v ? id_hash) then" "if true then";
  arm-written = arm "same.nix" "conflict" "namedAt ours != namedAt v" "false";
  arm-applied = arm "same.nix" "function" "written nodeData.\${key} == written v" "false";
  arm-function-name = arm "same.nix" "renamed-function" "(v.name or null) (v.meta.files" "null (v.meta.files";
  arm-undeclared = arm "decide.nix" "policy" "if el.payload.origin or null == null then at else" "if true then at else";
  arm-place = arm "decide.nix" "places" "if el.payload.origin or null == null then at else" "if el.payload.origin or null == null then el.payload.name else";
  arm-origin = arm "policy-origin.nix" "helper" "        inherit loc;" "        loc = [ ];";
  arm-policy-name = arm "policy-origin.nix" "limit-policy-named" "// { inherit (v) name; scope = \"aspect\"; }" "// { loc = [ ]; name = null; scope = \"aspect\"; }";
  arm-changed = arm "policy-origin.nix" "edited" "if replaced v then" "if false then";
  arm-repeated = arm "effects.nix" "entities" "|| a.d.ctor == \"deliver\" && !(a.d.payload ? module)" "";
  arm-host-twice = arm "effects.nix" "default" "hostSide = !repeated && held.hostSide;" "hostSide = held.hostSide;";
  arm-forced = arm "effects.nix" "unread" "has = filter (c: aspect ? \${c}) classNames;" "has = filter (c: aspect.\${c} or null != null) classNames;";
}
