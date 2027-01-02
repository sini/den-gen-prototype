# A class that an aspect declares for itself (`den.aspects.<name>.classes.<class>`), or a namespace or an aspect in one
{ lib }:
let
  m = s: { nixos.marks = [ s ]; };
  base = { den.aspects.gui.classes.way.description = "W"; };
  bring = { den, ... }: { den.policies.bring = { host, ... }: [ (den.lib.policy.route { fromClass = "way"; intoClass = "nixos"; path = [ ]; }) ]; den.schema.host.includes = [ den.policies.bring ]; };
  desc = { cfg, host, ... }: { inherit host; d = cfg.den.classes.way.description or "none"; };
  p = mods: _: { mod = mods; ask = desc; };
  inc = f: { den, ... }: { den.aspects.igloo.includes = f den.aspects; };
in {
  under = p [ base { den.aspects.x.way = m "child"; den.aspects.x.sib = m "sib"; } (inc (A: [ A.x._ ])) ];
  whole = p [ base { den.aspects.x.way = m "child"; den.aspects.x.nixos.marks = [ "x" ]; } (inc (A: [ A.x ])) ];
  routed = p [ base bring { den.aspects.igloo.way.marks = [ "w" ]; } ];
  routed-nested = p [ base bring { den.aspects.x.way.marks = [ "w" ]; } (inc (A: [ A.x ])) ];
  routed-fn = p [ base bring { den.aspects.igloo.way = { host, ... }: { marks = [ "w-${host.name}" ]; }; } ];
  routed-stated = p [ { den.classes.way.description = "W"; } bring { den.aspects.igloo.way = { host, ... }: { marks = [ "w-${host.name}" ]; }; } ];
  routed-in-fn = p [ base bring (inc (A: [ ({ host, ... }: { way.marks = [ "w-${host.name}" ]; }) ])) ];
  routed-user = p [ base { den.aspects.tux.way.marks = [ "w" ]; } ({ den, ... }: { den.policies.bring = { host, user, ... }: [ (den.lib.policy.route { fromClass = "way"; intoClass = "homeManager"; path = [ ]; }) ]; den.schema.user.includes = [ den.policies.bring ]; })  ];
  two = p [ base { den.aspects.zui.classes.way.description = "Z"; } ];
  two-files = p [ base { den.aspects.gui.classes.wax.description = "X"; } ({ den, ... }: { den.aspects.igloo.nixos.marks = [ den.classes.wax.description ]; }) ];
  both-same = p [ base { den.classes.way.description = "W"; } ];
  both-force = p [ base { den.classes.way.description = lib.mkForce "O"; } ];
  on-aspect = p [ { den.aspects.gui = lib.mkIf true { classes.way.description = "W"; }; } { den.aspects.gui.nixos.marks = [ "g" ]; } (inc (A: [ A.gui ])) ];
  in-fn = p [ { den.aspects.gui = { host, ... }: { classes.way.description = "W"; nixos.marks = [ "g" ]; }; } (inc (A: [ A.gui ])) ];
  in-module = p [ { den.aspects.gui = { ... }: { classes.way.description = "W"; nixos.marks = [ "g" ]; }; } (inc (A: [ A.gui ])) ];
  entity = p [ { den.aspects.igloo.classes.way.description = "W"; } { den.aspects.igloo.nixos.marks = [ "h" ]; } ];
  alias = p [ { den.aspects.a1.a2.c = { nixos.marks = [ "c" ]; classes.way.description = "W"; }; } ({ den, ... }: { den.aspects.zz = den.aspects.a1.a2.c; }) (inc (A: [ A.zz ])) ];
  alias-beside = p [ base { den.aspects.a1.a2.c = m "c"; den.aspects.a1.way.marks = [ "no" ]; } ({ den, ... }: { den.aspects.zz = den.aspects.a1.a2.c; }) (inc (A: [ A.zz ])) ];
  alias-settings = p [ base { den.aspects.a1.a2.c = m "c"; den.aspects.a1.settings.x = lib.mkOption { default = 1; }; } ({ den, ... }: { den.aspects.zz = den.aspects.a1.a2.c; }) (inc (A: [ A.zz ])) ];
  alias-reserved = p [ base { den.reservedKeys = [ "tags" ]; den.aspects.a1.a2.c = m "c"; den.aspects.a1.tags = [ 1 ]; } ({ den, ... }: { den.aspects.zz = den.aspects.a1.a2.c; }) (inc (A: [ A.zz ])) ];
  alias-of-fn = p [ base { den.aspects.a1.a2.c = { host, ... }: m "c"; } ({ den, ... }: { den.aspects.zz = den.aspects.a1.a2.c; }) (inc (A: [ A.zz ])) ];
  alias-root-fn = p [ base { den.aspects.f = { host, ... }: m "c"; } ({ den, ... }: { den.aspects.zz = den.aspects.f; }) (inc (A: [ A.zz ])) ];
  battery = p [ base ({ den, ... }: { den.aspects.zz = den.batteries.hostname; }) (inc (A: [ A.zz ])) ];
  by-hosts = p [ base ({ den, ... }: { den.aspects = lib.mapAttrs' (n: h: lib.nameValuePair "of-${h.name}" (m "h-${h.class}")) den.hosts.x86_64-linux; }) (inc (A: [ A.of-igloo ])) ];
  raw-none = _: { mod = [ { den.aspects.igloo.nixos.marks = [ "w" ]; } ]; ask = { cfg, ... }: { k = builtins.toJSON (cfg.den.aspects.igloo.classes or null); }; };
  has = _: { mod = [ base { den.aspects.x.way.marks = [ "w" ]; den.aspects.x.sub.nixos.marks = [ "s" ]; } (inc (A: [ A.x ])) ({ den, ... }: { den.schema.host.includes = [ { nixos = { host, ... }: { marks = [ (if host.hasAspect den.aspects.x then "has" else "not") ]; }; } ]; }) ]; };
  ful = p [ { den.ful.ns.classes.way.description = "F"; } ];
  ful-aspect = p [ { den.ful.ns.gui.classes.way.description = "F"; } ];
  ful-way = p [ { den.ful.ns.gui.classes.way.description = "F"; den.ful.ns.x.way.marks = [ "w" ]; } bring ({ den, ... }: { den.aspects.igloo.includes = [ den.ful.ns.x ]; }) ];
  ful-under = p [ { den.ful.ns.gui.classes.way.description = "F"; den.ful.ns.x.way = m "child"; den.ful.ns.x.sib = m "sib"; } ({ den, ... }: { den.aspects.igloo.includes = [ den.ful.ns.x._ ]; }) ];

  policy-inc = p [ base { den.aspects.x.way = m "child"; } ({ den, ... }: { den.policies.pp = { host, ... }: [ (den.lib.policy.include den.aspects.x.way) ]; den.schema.host.includes = [ den.policies.pp ]; }) ];
  edited-fn = p [ base bring { den.aspects.x.way = { host, ... }: { marks = [ "w" ]; }; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.x // { nixos.marks = [ "e" ]; }) ]; }) ];
  way-list = p [ base bring { den.aspects.igloo.way = [ { marks = [ "l" ]; } { marks = [ "l2" ]; } ]; } ];
  parent = p [ { den.aspects.gui.classes.way = { description = "W"; parentArg = "osWay"; }; den.aspects.igloo.nixos.marks = [ "h" ]; } ];
  strict = p [ base { den.schema.aspect.isStrict = true; den.aspects.igloo.way.marks = [ "w" ]; } bring ];
  default-way = p [ base bring { den.default.way.marks = [ "d" ]; } ];
  # a class module that names the host, in a target that supplies `host` too and has no `warnings`: refused; the policy may stand in another definition
  collision = { api, ... }: let frag = { den, ... }: { den.classes.frag.description = "f";
      den.policies.cap = { host, ... }: [ (den.lib.policy.instantiate { name = "${host.name}-s"; class = "frag"; instantiate = { modules, ... }: modules; intoAttr = [ "caught" host.name ]; }) ];
      den.schema.host.includes = [ den.policies.cap ]; den.aspects.igloo.frag = { host, lib, ... }: { hostName = lib.toUpper host.name; }; };
      reads = target: cfg: let r = builtins.tryEval (builtins.deepSeq (lib.evalModules { modules = cfg.flake.caught.igloo ++ [ target ]; }).config.hostName true); in if r.success then "served" else "refused";
      open = { freeformType = lib.types.attrsOf lib.types.anything; }; in {
    mod = frag; ask = { cfg, ... }: { free = reads open cfg; sys = reads (open // { config._module.args.host = "s"; }) cfg; typed = reads { options.hostName = lib.mkOption { type = lib.types.str; }; config._module.args.host = "s"; } cfg; }; };
  policy-nested = _: { mod = [ { den.aspects.x.sub.nixos = { host, lib, ... }: { marks = [ host.name ]; }; } { den.aspects.x.sub.meta.collisionPolicy = "den-wins"; } { den.aspects.igloo.nixos._module.args.host = "s"; } ({ den, ... }: { den.aspects.igloo.includes = [ den.aspects.x.sub ]; }) ]; };
  policy-provided = _: { mod = [ { den.aspects.x.provides.sub.nixos = { host, lib, ... }: { marks = [ host.name ]; }; } { den.aspects.x.provides.sub.meta.collisionPolicy = "den-wins"; } { den.aspects.igloo.nixos._module.args.host = "s"; } ({ den, ... }: { den.aspects.igloo.includes = [ den.aspects.x.provides.sub ]; }) ]; };
  policy-default = _: { mod = [ { den.default.nixos = { host, lib, ... }: { marks = [ host.name ]; }; } { den.default.meta.collisionPolicy = "den-wins"; } { den.aspects.igloo.nixos._module.args.host = "s"; } ]; };
  policy-in-fn = _: { mod = [ { den.aspects.igloo.includes = [ ({ host, ... }: { meta.collisionPolicy = "den-wins"; nixos = { host, lib, ... }: { marks = [ host.name ]; }; }) ]; den.aspects.igloo.nixos._module.args.host = "s"; } ]; };
}
