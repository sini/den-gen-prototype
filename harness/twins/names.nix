# Two definitions of one name, and two declarations that claim one name. `expected` is what Den reads.
{ denTest, lib, ... }:
let
  kp = v: { boot.kernelParams = [ "tw-${v}" ]; };
  ours = igloo: lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "tw-") igloo.boot.kernelParams);
  host.den.hosts.x86_64-linux.igloo.users.tux = { };
  named =
    mods: read: expected:
    denTest (
      { den, ... }:
      {
        imports = mods;
        expr = read den.aspects;
        inherit expected;
      }
    );
  shared = {
    name = "shared";
    nixos = kp "shared";
  };
  unread = v: m: {
    name = "unread";
    nixos = kp m;
    homeManager.home.sessionVariables.UNREAD = throw v;
  };
  # `a` and `b` each bring one; what the host and its user include
  brings =
    of: hosts: users: expected:
    denTest (
      { den, igloo, ... }:
      {
        imports = [ host ];
        den.aspects.a.includes = [ (of "a") ];
        den.aspects.b.includes = [ (of "b") ];
        den.aspects.igloo.includes = map (n: den.aspects.${n}) hosts;
        den.aspects.tux.includes = map (n: den.aspects.${n}) users;
        expr = ours igloo;
        inherit expected;
      }
    );
  mk = v: {
    name = "made";
    nixos = kp v;
  };
in
{
  flake.tests.names = {
    imports-root = named [ { den.aspects.a.name = "n1"; } { den.aspects.a.name = lib.mkForce "n2"; } ] (a: a.a.name) "n2";
    imports-nested = named [ { den.aspects.a.b.name = "n1"; } { den.aspects.a.b.name = "n2"; } ] (a: a.a.b.name) "n2";
    imports-nested-three = named [ { den.aspects.a.b.name = "n1"; } { den.aspects.a.b.name = "n2"; } { den.aspects.a.b.name = "n3"; } ] (a: a.a.b.name) "n3";
    merge-nested = named [ { den.aspects.a = lib.mkMerge [ { b.name = "n1"; } { b.name = "n2"; } ]; } ] (a: a.a.b.name) "n1";
    imports-description = named [ { den.aspects.a.b.description = "n1"; } { den.aspects.a.b.description = "n2"; } ] (a: a.a.b.description) "n2";
    imports-root-description = named [ { den.aspects.a.description = "n1"; } { den.aspects.a.description = lib.mkForce "n2"; } ] (a: a.a.description) "n2";
    imports-root-name-refused = named [ { den.aspects.a.name = "n1"; } { den.aspects.a.name = "n2"; } ] (a: (builtins.tryEval a.a.name).success) false;
    provides-beats-underscore = named [ { den.aspects.a.b = { _.c.name = "n1"; provides.c.name = "n2"; }; } ] (a: a.a.b.provides.c.name) "n2";
    merge-root-description = named [ { den.aspects.a = lib.mkMerge [ { description = "n1"; } { description = "n2"; } ]; } ] (a: (builtins.tryEval a.a.description).success) false;
    # a class nobody reads that fails, in two values of one place: reached alone; one by the user, where Den fails with `b`
    # and the core does not, since nothing the user brings lands on the host; both; both, and what is read differs
    unread-one = brings (n: unread n "ok") [ "a" ] [ ] [ "tw-ok" ];
    unread-other = brings (n: unread n "ok") [ "b" ] [ ] [ "tw-ok" ];
    unread-user = brings (n: unread n "ok") [ "a" ] [ "b" ] [ "tw-ok" ];
    user-differ = brings (n: { name = "same"; nixos = kp "ok"; homeManager.home.sessionVariables.N = n; }) [ "a" ] [ "b" ] "how often it lands without its host's consent";
    unread-both = brings (n: unread n "ok") [ "a" "b" ] [ ] "Den fails with `b`";
    unread-differ = brings (n: unread n n) [ "a" "b" ] [ ] [ "tw-a" "tw-b" ];
    # the class itself fails
    unread-whole = brings (n: { name = "unread"; nixos = kp "ok"; homeManager = throw n; }) [ "a" ] [ ] [ "tw-ok" ];
    # only a class nobody reads tells them apart
    differ-unread = brings (n: { name = "same"; nixos = kp "ok"; homeManager.home.sessionVariables.N = n; }) [ "a" "b" ] [ ] [ "tw-ok" "tw-ok" ];
    # equal literals at two places
    two-places = brings (n: if n == "a" then { name = "same"; nixos = kp "ok"; } else { name = "same"; nixos = kp "ok"; }) [ "a" "b" ] [ ] [ "tw-ok" "tw-ok" ];
    # one value twice under one owner, and under two
    value-twice = denTest (
      { den, igloo, ... }:
      {
        imports = [ host ];
        den.aspects.igloo.includes = [ shared shared ];
        expr = ours igloo;
        expected = [ "tw-shared" ];
      }
    );
    value-two-owners = denTest (
      { den, igloo, ... }:
      {
        imports = [ host ];
        den.aspects.o1.includes = [ shared ];
        den.aspects.o2.includes = [ shared ];
        den.aspects.igloo.includes = [ den.aspects.o1 den.aspects.o2 ];
        expr = ours igloo;
        expected = [ "tw-shared" ];
      }
    );
    # a value the host and its user both include is one on the host
    value-host-and-user = denTest (
      { den, igloo, ... }:
      {
        imports = [ host ];
        den.schema.host.includes = [ den.batteries.user-aspects ];
        den.aspects.tux.includes = [ shared ];
        den.aspects.igloo.includes = [ shared ];
        expr = ours igloo;
        expected = [ "tw-shared" ];
      }
    );
    # two different values made by one factory, under two owners: both arrive
    factory-two-owners = denTest (
      { den, igloo, ... }:
      {
        imports = [ host ];
        den.aspects.o1.includes = [ (mk "x") ];
        den.aspects.o2.includes = [ (mk "y") ];
        den.aspects.igloo.includes = [ den.aspects.o1 den.aspects.o2 ];
        expr = ours igloo;
        expected = [ "tw-x" "tw-y" ];
      }
    );
  };
}
