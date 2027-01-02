# Where the joined lines meet: a called aspect and a reserved key at a host handed over changed and at a placed one; an exclude of a called aspect
# in a host's function; the settings of a host a policy changes
{ lib }:
let
  say' = s: { nixos.marks = [ s ]; homeManager.marks = [ s ]; };
  x = "x86_64-linux"; own = k: { den.reservedKeys = [ k ]; };
  m = mods: ask: _: { mod = mods; inherit ask; }; host = { host, tux, ... }: { inherit host tux; };
  # the host handed over again, changed
  changed = f: ({ den, ... }: { den.policies.hand = { host, ... }: [ (den.lib.policy.resolve.to "host" { host = host // f host; }) ]; den.schema.host.includes = [ den.policies.hand ]; });
  fleet = f: ({ den, ... }: { den.policies.hosts = { ... }: lib.concatMap (n: let h = den.hosts.${x}.${n}; h' = h // f h; in [ (den.lib.policy.resolve.to "host" { host = h'; }) (den.lib.policy.instantiate h') ]) (builtins.attrNames den.hosts.${x}); den.schema.flake-system.includes = [ den.policies.hosts ]; den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs den.policies.system-to-hm-outputs ]; });
  tag = { den.schema.host.options.tag = lib.mkOption { default = "plain"; }; }; tagged = _: { tag = "new"; };
  make = { den.aspects.a.provides.make = { name }: { nixos = { host, ... }: { marks = [ "${name}-${host.tag}" ]; }; }; };
  called = ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.a.provides.make { name = "c"; }) ]; });
  waits = { den.aspects.w = { host, ... }: say' "w-${host.tag}"; }; listed = ({ den, ... }: { den.aspects.igloo.includes = [ den.aspects.w ]; });
  root = ({ den, ... }: { den.aspects.r = { host, size }: say' "r${toString size}-${host.tag}"; den.aspects.igloo.includes = [ (den.aspects.r { size = 3; }) ]; });
  res = { den.aspects.igloo = { k.x = throw "read"; nixos.marks = [ "i" ]; }; };
  opts = { den.aspects.web."den:settings".p = lib.mkOption { type = lib.types.int; default = 1; }; den.aspects.igloo.nixos = { host, ... }: { marks = [ "p${toString host.settings.web.p}" ]; }; };
in
lib.concatMapAttrs (n: way: {
  "${n}-called" = m [ tag make called way ] host;
  "${n}-waits" = m [ tag waits listed way ] host;
  "${n}-root" = m [ tag root way ] host;
  "${n}-reserved" = m [ tag (own "k") res way ] host;
  "${n}-bundle" = m [ tag { den.aspects.b.c.nixos = { host, ... }: { marks = [ "b-${host.tag}" ]; }; } ({ den, ... }: { den.aspects.igloo.includes = [ den.aspects.b._ ]; }) way ] host;
}) { plain = { }; changed = changed tagged; fleet = fleet tagged; }
// {
  set-plain = m [ opts { den.hosts.${x}.igloo.settings.web.p = 5; } ] host;
  set-changed = m [ opts { den.hosts.${x}.igloo.settings.web.p = 5; } (changed (h: { settings = { web.p = 7; }; })) ] host;
  set-fleet = m [ opts { den.hosts.${x}.igloo.settings.web.p = 5; } (fleet (h: { settings = { web.p = 7; }; })) ] host;
  set-other-field = m [ opts tag { den.hosts.${x}.igloo.settings.web.p = 5; } (changed tagged) ] host;
  set-own-changed = m [ { den.schema.host.options.settings = lib.mkOption { type = lib.types.lazyAttrsOf lib.types.raw; default = { }; }; den.hosts.${x}.igloo.settings.a = 5; den.aspects.igloo.nixos = { host, ... }: { marks = [ (toString host.settings.a) ]; }; } (changed (h: { settings = h.settings // { a = 7; }; })) ] host;
  set-own-fleet = m [ { den.schema.host.options.settings = lib.mkOption { type = lib.types.lazyAttrsOf lib.types.raw; default = { }; }; den.hosts.${x}.igloo.settings.a = 5; den.aspects.igloo.nixos = { host, ... }: { marks = [ (toString host.settings.a) ]; }; } (fleet (h: { settings = h.settings // { a = 7; }; })) ] host;
  cut-uncalled = m [ { den.aspects.a.provides.make = { user, ... }: say' "m-${user.name}"; } ({ den, ... }: { den.aspects.tux.includes = [ den.aspects.a.provides.make ]; den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ ({ host, user, ... }: { excludes = [ den.aspects.a.provides.make ]; }) ]; }; }) ] host;
  cut-called = m [ { den.aspects.a.provides.make = { name }: say' "m-${name}"; } ({ den, ... }: let c = den.aspects.a.provides.make { name = "z"; }; in { den.aspects.tux.includes = [ c ]; den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ ({ host, user, ... }: { excludes = [ den.aspects.a.provides.make ]; }) ]; }; }) ] host;
  cut-root = m [ { den.aspects.m = { user, ... }: say' "m-${user.name}"; } ({ den, ... }: { den.aspects.tux.includes = [ den.aspects.m ]; den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ ({ host, user, ... }: { excludes = [ den.aspects.m ]; }) ]; }; }) ] host;
  cut-plain = m [ { den.aspects.a.provides.make = { user, ... }: say' "m-${user.name}"; } ({ den, ... }: { den.aspects.tux.includes = [ den.aspects.a.provides.make ]; den.aspects.igloo = { nixos.marks = [ "i" ]; excludes = [ den.aspects.a.provides.make ]; }; }) ] host;
  cut-host-listed = m [ { den.aspects.a.provides.make = { user, ... }: say' "m-${user.name}"; } ({ den, ... }: { den.aspects.igloo = { nixos.marks = [ "i" ]; includes = [ den.aspects.a.provides.make ({ host, user, ... }: { excludes = [ den.aspects.a.provides.make ]; }) ]; }; }) ] host;
  policy-list-if = m [ ({ den, ... }: { den.policies.q = { host, ... }: [ (den.lib.policy.include (say' "q")) ]; den.aspects.igloo.includes = lib.mkIf true [ den.policies.q ]; }) ] host;
  policy-list-before = m [ ({ den, ... }: { den.policies.q = { host, ... }: [ (den.lib.policy.include (say' "q")) ]; den.aspects.igloo.includes = lib.mkMerge [ (lib.mkBefore [ den.policies.q ]) [ (say' "z") ] ]; }) ] host;
}
