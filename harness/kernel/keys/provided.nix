# What `_` and `provides` of an aspect hold: what was provided, and a call that gives all that is nested in it
{ lib }:
let
  say' = s: { nixos.marks = [ s ]; homeManager.marks = [ s ]; };
  m = mods: ask: _: { mod = mods; inherit ask; };
  two = { den.aspects.a = say' "a" // { provides = { x = say' "x"; y = say' "y"; }; z = say' "z"; }; };
  host = { host, ... }: { inherit host; };
  inc = f: ({ den, ... }: { den.aspects.igloo.includes = f den; });
  mixed = { den.aspects.a.settings = { f = lib.mkOption { default = 1; }; b = say' "sb"; }; };
in
{
  names = m [ two ] ({ A, ... }: { u = builtins.attrNames A.a._; p = builtins.attrNames A.a.provides; n = builtins.length (builtins.attrValues A.a._); });
  none = m [ { den.aspects.a = say' "a"; } ] ({ A, ... }: { u = builtins.attrNames (A.a._ or { no = 1; }); p = builtins.attrNames (A.a.provides or { no = 1; }); });
  deep = m [ { den.aspects.a.b.provides.x = say' "x"; } ] ({ A, ... }: { u = builtins.attrNames A.a.b._; });
  prov-deep = m [ { den.aspects.a.provides.b.provides.x = say' "x"; } ] ({ A, ... }: { u = builtins.attrNames A.a._.b._; w = builtins.attrNames A.a.b._; });
  fn-child = m [ { den.aspects.a.provides.x = { name }: say' "x-${name}"; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.a._.x { name = "q"; }) ]; }) ] ({ A, host, ... }: { inherit host; u = builtins.attrNames A.a._; });
  factory-child = m [ { den.aspects.a.provides.x = args: say' "x-${args.name}"; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.a._.x { name = "q"; }) ]; }) ] ({ A, host, ... }: { inherit host; u = builtins.attrNames A.a._; });
  child-include = m [ two (inc (den: [ den.aspects.a._.x ])) ] host;
  child-exclude = m [ two ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a._.x den.aspects.a.provides.y ]; excludes = [ den.aspects.a._.x ]; }; }) ] host;
  child-has = m [ two (inc (den: [ den.aspects.a._.x { nixos = { host, ... }: { marks = [ (lib.boolToString (host.hasAspect den.aspects.a._.x)) ]; }; } ])) ] host;
  all-values = m [ two (inc (den: builtins.attrValues den.aspects.a._)) ] host;
  all-children = m [ two (inc (den: builtins.filter (v: !(builtins.isFunction v)) (builtins.attrValues den.aspects.a._))) ] host;
  bundle = m [ two (inc (den: [ den.aspects.a._ ])) ] host;
  bundle-provides = m [ two (inc (den: [ den.aspects.a.provides ])) ] host;
  copy = m [ two ({ den, ... }: { den.aspects.c = den.aspects.a; den.aspects.igloo.includes = [ den.aspects.c den.aspects.c._.x ]; }) ] ({ A, host, ... }: { inherit host; u = builtins.attrNames A.c._; });
  copy-provides = m [ two ({ den, ... }: { den.aspects.c.provides = den.aspects.a.provides; den.aspects.igloo.includes = [ den.aspects.c._.x ]; }) ] host;
  copy-short = m [ two ({ den, ... }: { den.aspects.c._ = den.aspects.a._; den.aspects.igloo.includes = [ den.aspects.c._.x ]; }) ] host;
  copy-merge = m [ two ({ den, ... }: { den.aspects.c.provides = den.aspects.a.provides // { w = say' "w"; }; den.aspects.igloo.includes = [ den.aspects.c._.x den.aspects.c._.w ]; }) ] host;
  edit = m [ two ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.a // { nixos.marks = [ "e" ]; }) ]; }) ] host;
  to-users = m [ { den.aspects.igloo.provides.to-users.homeManager.marks = [ "q" ]; } ] ({ tux, ... }: { inherit tux; });
  to-users-copied = m [ ({ den, ... }: { den.aspects.a.provides.to-users.homeManager.marks = [ "q" ]; den.aspects.igloo.provides = den.aspects.a.provides; }) ] ({ tux, ... }: { inherit tux; });
  values-unread = m [ { den.aspects.a = { provides.x = say' "x"; nixos.marks = throw "read"; }; } ] ({ A, ... }: { n = builtins.length (builtins.attrValues A.a._); });
  class-child = m [ { den.aspects.a.provides.nixos = say' "k"; den.aspects.a.provides.x = say' "x"; } ] ({ A, ... }: { u = builtins.attrNames A.a._; });
  inline-exclude = m [ (let z = say' "z"; in { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ z ]; excludes = [ z ]; }; }) ] host;
  fn-includes = m [ two (inc (den: [ ({ host, ... }: { includes = [ den.aspects.a.z den.aspects.a ]; }) ])) ] host;
  lambda-includes = m [ two (inc (den: [ (_: { includes = [ den.aspects.a.z ]; }) ])) ] host;
  lambda-twice = m [ two (inc (den: [ (_: _: { includes = [ den.aspects.a.z ]; }) ])) ] host;
  lambda-twice-inline = m [ two (inc (den: [ (_: _: { includes = [ (say' "w") ]; }) ])) ] host;
}
