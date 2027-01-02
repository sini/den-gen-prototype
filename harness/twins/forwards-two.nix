# Two occurrences of one written policy, or of two policies with one name, are two policies: each delivers.
# `expected` is what Den 614dec5e gives.
{ denTest, lib, ... }:
let
  # a list of its own, for boot.kernelModules does not show that a value came twice
  mods = igloo: builtins.sort builtins.lessThan igloo.seen;
  cell =
    f: expected:
    denTest (
      { den, igloo, ... }:
      {
        imports = [ (f den) ];
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.default.nixos.options.seen = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
        den.classes = { ca.description = "a"; cb.description = "b"; };
        den.aspects.igloo = {
          ca.seen = [ "x-a" ];
          cb.seen = [ "x-b" ];
        };
        expr = mods igloo;
        inherit expected;
      }
    );
  fwd =
    den: from: extra:
    den.batteries.forward (
      {
        each = lib.singleton true;
        fromClass = _: from;
        intoClass = _: "nixos";
        intoPath = _: [ ];
        fromAspect = _: den.aspects.igloo;
      }
      // extra
    );
  guard = { guard = _: _: lib.mkIf true; };
  send = den: x: den.lib.policy.mkPolicy "same" (_: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ x ]; }) ]);
  sendHost = den: x: den.lib.policy.mkPolicy "same" ({ host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ x ]; }) ]);
in
{
  flake.tests.ten-forwards = {
    simple-two = cell (den: { den.aspects.igloo.includes = [ (fwd den "ca" { }) (fwd den "cb" { }) ]; }) [ "x-a" "x-b" ];
    guarded-one = cell (den: { den.aspects.igloo.includes = [ (fwd den "ca" guard) ]; }) [ "x-a" ];
    guarded-two = cell (den: { den.aspects.igloo.includes = [ (fwd den "ca" guard) (fwd den "cb" guard) ]; }) [ "x-a" "x-b" ];
    guarded-two-schema = cell (den: { den.schema.host.includes = [ (fwd den "ca" guard) (fwd den "cb" guard) ]; }) [ "x-a" "x-b" ];
    guarded-two-nested = cell (den: { den.aspects.igloo.includes = [ { includes = [ (fwd den "ca" guard) ]; } { includes = [ (fwd den "cb" guard) ]; } ]; }) [ "x-a" "x-b" ];
    guarded-two-aspects = cell (den: { den.aspects.p.includes = [ (fwd den "ca" guard) ]; den.aspects.q.includes = [ (fwd den "cb" guard) ]; den.aspects.igloo.includes = [ den.aspects.p den.aspects.q ]; }) [ "x-a" "x-b" ];
    same-name-two = cell (den: { den.aspects.igloo.includes = [ (send den "x-1") (send den "x-2") ]; }) [ "x-1" "x-2" ];
    same-name-two-host = cell (den: { den.aspects.igloo.includes = [ (sendHost den "x-1") (sendHost den "x-2") ]; }) [ "x-1" "x-2" ];
    same-name-schema = cell (den: { den.schema.host.includes = [ (send den "x-1") (send den "x-2") ]; }) [ "x-1" "x-2" ];
    same-name-host-schema = cell (den: { den.schema.host.includes = [ (sendHost den "x-1") ]; den.aspects.igloo.includes = [ (sendHost den "x-2") ]; }) [ "x-1" "x-2" ];
    same-name-returned = cell (den: { den.aspects.igloo.includes = [ (den.lib.policy.mkPolicy "outer" ({ host, ... }: [ (den.lib.policy.include (send den "x-1")) (den.lib.policy.include (send den "x-2")) ])) ]; }) [ "x-1" "x-2" ];
    in-parts = cell (den: { den.aspects.igloo.includes = [ { includes = [ (send den "x-1") ]; } { includes = [ (send den "x-2") ]; } ]; }) [ "x-1" "x-2" ];
    in-parts-host = cell (den: { den.aspects.igloo.includes = [ { includes = [ (sendHost den "x-1") ]; } { includes = [ (sendHost den "x-2") ]; } ]; }) [ "x-1" "x-2" ];
    in-parts-named = cell (den: { den.aspects.igloo.includes = [ { name = "n1"; includes = [ (send den "x-1") ]; } { name = "n2"; includes = [ (send den "x-2") ]; } ]; }) [ "x-1" "x-2" ];
    in-parts-content = cell (den: { den.aspects.igloo.includes = [ { nixos.seen = [ "x-3" ]; includes = [ (send den "x-1") ]; } { nixos.seen = [ "x-4" ]; includes = [ (send den "x-2") ]; } ]; }) [ "x-1" "x-2" "x-3" "x-4" ];
    in-parts-schema = cell (den: { den.schema.host.includes = [ { includes = [ (send den "x-1") ]; } { includes = [ (send den "x-2") ]; } ]; }) [ "x-1" "x-2" ];
    in-parts-routes = cell (den: let r = c: den.lib.policy.mkPolicy "same" (_: [ (den.lib.policy.route { fromClass = c; intoClass = "nixos"; path = [ ]; }) ]); in { den.aspects.igloo.includes = [ { includes = [ (r "ca") ]; } { includes = [ (r "cb") ]; } ]; }) [ "x-a" "x-b" ];
    list-routes = cell (den: let r = c: den.lib.policy.mkPolicy "same" (_: [ (den.lib.policy.route { fromClass = c; intoClass = "nixos"; path = [ ]; }) ]); in { den.aspects.igloo.includes = [ (r "ca") (r "cb") ]; }) [ "x-a" "x-b" ];
    in-applied-parts = cell (den: { den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ { includes = [ (send den "x-1") ]; } { includes = [ (send den "x-2") ]; } ]; }) ]; }) [ "x-1" "x-2" ];
    in-applied-two = cell (den: { den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ (send den "x-1") ]; }) ({ host, ... }: { includes = [ (send den "x-2") ]; }) ]; }) [ "x-1" "x-2" ];
    default-parts-plain = cell (den: { den.default.includes = [ { includes = [ (sendHost den "x-1") ]; } { includes = [ (sendHost den "x-2") ]; } ]; }) [ "x-1" "x-2" ];
    default-applied-plain = cell (den: { den.default.includes = [ ({ host, ... }: { includes = [ (sendHost den "x-1") ]; }) ({ host, ... }: { includes = [ (sendHost den "x-2") ]; }) ]; }) [ "x-1" "x-2" ];
    # Antigravity's program: two forwards that need the receiver's arguments, to two places
    adapted-two = denTest (
      { den, igloo, ... }:
      let
        to = c: p: den.batteries.forward { each = [ true ]; fromClass = _: c; intoClass = _: "nixos"; intoPath = _: [ "environment" "etc" p ]; fromAspect = _: den.aspects.igloo; adaptArgs = lib.id; };
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.classes = { ca.description = "a"; cb.description = "b"; };
        den.aspects.igloo = { ca.text = "from-a"; cb.text = "from-b"; includes = [ (to "ca" "fwd-a") (to "cb" "fwd-b") ]; };
        expr = map (n: igloo.environment.etc.${n}.text or null) [ "fwd-a" "fwd-b" ];
        expected = [ "from-a" "from-b" ];
      }
    );
    # once at the host and once in a role
    host-and-role = cell (den: { den.aspects.role.includes = [ (fwd den "cb" guard) ]; den.aspects.igloo.includes = [ (fwd den "ca" guard) den.aspects.role ]; }) [ "x-a" "x-b" ];
    host-and-role-policy = cell (den: { den.aspects.role.includes = [ (sendHost den "x-2") ]; den.aspects.igloo.includes = [ (sendHost den "x-1") den.aspects.role ]; }) [ "x-1" "x-2" ];
    parts-and-role = cell (den: { den.aspects.role.includes = [ { includes = [ (sendHost den "x-2") ]; } ]; den.aspects.igloo.includes = [ { includes = [ (sendHost den "x-1") ]; } den.aspects.role ]; }) [ "x-1" "x-2" ];
    # one role by two roads: its policies once
    role-twice = cell (den: { den.aspects.role.includes = [ { includes = [ (sendHost den "x-r") ]; } ]; den.aspects.p.includes = [ den.aspects.role ]; den.aspects.igloo.includes = [ den.aspects.role den.aspects.p ]; }) [ "x-r" ];
    declared-in-parts = cell (den: { den.policies.d = { host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ "x-d" ]; }) ]; den.aspects.igloo.includes = [ { includes = [ den.policies.d ]; } { includes = [ den.policies.d ]; } ]; }) [ "x-d" ];
    aspect-policy-two-roles = cell (den: { den.aspects.own.policies.d = { host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ "x-d" ]; }) ]; den.aspects.p.includes = [ den.aspects.own.policies.d ]; den.aspects.q.includes = [ den.aspects.own.policies.d ]; den.aspects.igloo.includes = [ den.aspects.p den.aspects.q ]; }) [ "x-d" ];
    # one helper declares a policy on each of two aspects: one source place, two policies
    aspect-policies-one-helper = cell (den: let mk = x: { host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ x ]; }) ]; in { den.aspects.a.policies.d = mk "x-1"; den.aspects.b.policies.d = mk "x-2"; den.aspects.igloo.includes = [ den.aspects.a.policies.d den.aspects.b.policies.d ]; }) [ "x-1" "x-2" ];
    aspect-policies-one-helper-parts = cell (den: let mk = x: { host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ x ]; }) ]; in { den.aspects.a.policies.d = mk "x-1"; den.aspects.b.policies.d = mk "x-2"; den.aspects.igloo.includes = [ { includes = [ den.aspects.a.policies.d ]; } { includes = [ den.aspects.b.policies.d ]; } ]; }) [ "x-1" "x-2" ];
    aspect-policy-twice = cell (den: { den.aspects.own.policies.d = { host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ "x-d" ]; }) ]; den.aspects.igloo.includes = [ { includes = [ den.aspects.own.policies.d ]; } { includes = [ den.aspects.own.policies.d ]; } ]; }) [ "x-d" ];
    # one declared policy in two places still fires once at the host
    declared-twice = cell (den: { den.policies.d = { host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ "x-d" ]; }) ]; den.aspects.p.includes = [ den.policies.d ]; den.aspects.igloo.includes = [ den.policies.d den.aspects.p ]; }) [ "x-d" ];
  };
}
