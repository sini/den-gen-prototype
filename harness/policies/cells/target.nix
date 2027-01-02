# ONE TARGET, ONE BUILD: an entity asked for from several places; a custom result, whole or a part by its declared type.
# `answers`: what each says here, and beside it what Den says, as text; null is a refusal. They differ on purpose: who asks
# for a host from below it gets the host's content and his own; a custom result is one finished thing unless its type is declared; and two
# finished things are never put into one output, nor one of them dropped.
{ denTest, lib, ... }:
let
  T = lib.types; x = "x86_64-linux"; a = "aarch64-linux";
  marksOf = modules: lib.sort lib.lessThan (lib.evalModules { modules = builtins.filter (m: !(m ? nixpkgs)) modules ++ [ { config._module.check = false; options.marks = lib.mkOption { type = T.listOf T.str; default = [ ]; }; } ]; }).config.marks;
  say = s: { sheet.marks = [ s ]; };
  o = n: [ "out" n ];
  builder = { modules, ... }: builtins.trace "BUILD" { marks = marksOf modules; };
  base = { den.classes.sheet.description = "a sheet"; den.schema.job.isEntity = true; den.schema.zone.isEntity = true; den.schema.cell = { isEntity = true; isolated = true; }; };
  t = f: denTest ({ den, config, ... }@s: let b = f (s // { p = den.lib.policy; q = den.policies; h = den.hosts.${x}.igloo; out = config.flake.out; }); in builtins.removeAttrs b [ "expr" ] // { imports = b.imports or [ ] ++ [ base ]; inherit (b) expr; });
  # igloo is a `sheet` itself; below it a job, a cell and a user. `asks`: where its record is asked for, and what of it is changed
  ent = { at ? [ ], change ? (_: { }), more ? (_: { }), read }: t ({ p, q, den, h, out, ... }@s: {
    imports = [ (more s) ] ++ map (k: { den.schema.${k}.includes = [ q.ask ]; }) at;
    den.hosts.${x}.igloo = { class = "sheet"; intoAttr = o "igloo"; instantiate = builder; home-manager.enable = false; users.tux.classes = [ "user" ]; };
    den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) (p.resolve.to "cell" { cell.name = "c"; }) ];
    den.policies.ask = { ... }@c: lib.optional ((c.system or x) == x) (p.instantiate (h // change h));
    den.schema.host.includes = [ q.open ({ host, ... }: say host.name) ]; den.schema.job.includes = [ (say "job") ]; den.schema.cell.includes = [ (say "cell") ]; den.schema.user.includes = [ (say "user") ]; den.schema.flake-system.includes = [ (say "system") ];
    expr = read out;
  });
  own = r: r.igloo.marks; to = n: _: { intoAttr = o n; };
  # custom results of one policy at one system
  give = vs: t ({ p, q, out, ... }: {
    den.policies.c = { system, ... }: lib.optionals (system == x) (map (v: p.instantiate ({ name = v.n or "c"; class = "sheet"; intoAttr = v.at or (o "one"); instantiate = _: v.v; } // lib.optionalAttrs (v ? s) { system = v.s; } // lib.optionalAttrs (v ? t) { contributionType = v.t; })) vs);
    den.schema.flake-system.includes = [ q.c ]; expr = out;
  });
  read = r: f: r // { expr = f r.expr; };
  fields = T.lazyAttrsOf T.raw;
  drv = n: derivation { name = n; system = x; builder = "/bin/sh"; };
  hostJob = type: hostJobAs type lib.id;
  hostJobAs = type: made: t ({ p, q, den, out, ... }: let sheet = _: [ (p.instantiate ({ name = "one"; class = "sheet"; intoAttr = o "one"; instantiate = { modules, ... }: made (marksOf modules); } // type)) ]; in {
    den.hosts.${x}.igloo = { }; den.policies = { toJob = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; s = sheet; s2 = sheet; };
    den.schema.host.includes = [ q.toJob q.s (say "hk") ]; den.schema.job.includes = [ (say "job") q.s2 ]; expr = out.one;
  });
  # a host and its job both ask by one policy; `reads` is its header, and what of the scope its builder is given
  readers = reads: t ({ p, q, out, ... }: {
    den.hosts.${x}.igloo = { }; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ];
    den.policies.s = reads (job: [ (p.instantiate { name = "s"; class = "sheet"; intoAttr = o "one"; instantiate = { modules, ... }: builtins.trace "BUILD" { marks = marksOf modules; job = job.name or "none"; }; }) ]);
    den.schema.host.includes = [ (say "hk") q.open q.s ]; den.schema.job.includes = [ (say "job") q.s ]; expr = out.one;
  });
  home = body: t ({ p, q, den, config, ... }@s: let b = body (s // { home = den.homes.${x}.tux; }); in { inherit (b) expr; imports = [ (removeAttrs b [ "expr" ]) ]; den.homes.${x}.tux = { pkgs.mine = "declared"; instantiate = { pkgs, modules }: builtins.trace "BUILD" { used = pkgs.mine; }; intoAttr = o "tux"; }; den.schema.flake-system.includes = [ q.ask ]; });
  answers = {
    from.cell = [ ''["cell","igloo","job"]'' ''["cell"]'' ];
    from.host = [ ''["igloo","job"]'' ''["igloo","job"]'' ];
    from.job = [ ''["igloo","job"]'' ''["job"]'' ];
    from.system = [ ''["igloo","job"]'' ''["igloo","job"]'' ];
    from.user = [ ''["igloo","job","user"]'' ''["user"]'' ];
    target.alias = [ ''{"b":["igloo","job"],"own":["igloo","job"]}'' ''{"b":["igloo","job"],"own":["igloo","job"]}'' ];
    target.alias-job = [ ''{"b":["igloo","job","user"],"own":["igloo","job","user"]}'' ''{"b":["user"],"own":["igloo","job"]}'' ];
    target.alias-of-many = [ ''{"b":["igloo","job","user"],"own":["igloo","job","user"]}'' ''{"b":["igloo","job"],"own":["igloo","job"]}'' ];
    target.alone = [ ''["igloo","job"]'' ''["igloo","job"]'' ];
    target.builder-merged = [ ''{"b":["new"],"own":["igloo","job"]}'' null ];
    target.cell = [ ''["cell","igloo","job"]'' ''["igloo","job"]'' ];
    target.everywhere = [ ''["cell","igloo","job","user"]'' ''["igloo","job"]'' ];
    target.home-pkgs = [ ''{"b":{"used":"replaced"},"tux":{"used":"declared"}}'' ''{"b":{"used":"replaced"},"tux":{"used":"declared"}}'' ];
    target.home-pkgs-mapped = [ ''{"b":{"used":"replaced"},"tux":{"used":"declared"}}'' ''{"b":{"used":"replaced"},"tux":{"used":"declared"}}'' ];
    target.home-pkgs-own-path = [ null ''{"tux":{"used":"declared"}}'' ];
    target.home-twice = [ ''{"b":{"used":"declared"},"tux":{"used":"declared"}}'' ''{"b":{"used":"declared"},"tux":{"used":"declared"}}'' ];
    target.host = [ ''["igloo","job"]'' ''["igloo","job"]'' ];
    target.job = [ ''["igloo","job"]'' ''["igloo","job"]'' ];
    target.listed-twice = [ ''["igloo","job","user"]'' ''["user"]'' ];
    target.other-builder = [ ''{"b":["igloo","job"],"own":["igloo","job"]}'' ''{"b":["job"],"own":["igloo","job"]}'' ];
    target.other-class = [ ''{"b":["ho","uo"],"own":["igloo","job"]}'' ''{"b":["uo"],"own":["igloo","job"]}'' ];
    target.other-host = [ ''{"b":["igloo","job"],"berg":["berg","job"],"own":["igloo","job"]}'' ''{"b":["berg","job"],"berg":["berg","job"],"own":["igloo","job"]}'' ];
    target.system = [ ''["igloo","job"]'' ''["igloo","job"]'' ];
    target.unasked-host = [ ''{"names":["berg","igloo"],"own":["igloo","job"]}'' ''{"names":["berg","igloo"],"own":["igloo","job"]}'' ];
    target.unread-request = [ ''{"names":["b","igloo"],"own":["igloo","job"]}'' null ];
    target.user = [ ''["igloo","job","user"]'' ''["igloo","job"]'' ];
    owners.caught = [ ''{"names":["one"],"success":false}'' ''{"names":["one"],"success":true}'' ];
    owners.caught-swapped = [ ''{"names":["one"],"success":false}'' ''{"names":["one"],"success":true}'' ];
    owners.one-owner = [ ''["marks"]'' ''["marks"]'' ];
    owners.namespaces = [ ''[["one"],["one"],[]]'' null ];
    owners.parts = [ ''{"one":{"a":1,"b":2}}'' ''{"one":{"b":2}}'' ];
    owners.said = [ null ''{"marks":[]}'' ];
    owners.said-swapped = [ null ''{"marks":[]}'' ];
    owners.two-supports = [ ''["igloo","job"]'' ''["igloo","job"]'' ];
    part.named-used = [ null ''{"job":"none","marks":["hk","job"]}'' ];
    part.named-unused = [ null ''{"job":"none","marks":["hk","job"]}'' ];
    part.whole-used = [ ''{"job":"none","marks":["hk","job"]}'' ''{"job":"none","marks":["hk","job"]}'' ];
    part.whole-unused = [ ''{"job":"none","marks":["hk","job"]}'' ''{"job":"none","marks":["hk","job"]}'' ];
    part.args-used = [ ''{"job":"none","marks":["hk","job"]}'' ''{"job":"none","marks":["hk","job"]}'' ];
    part.self-used = [ ''{"job":"none","marks":["hk","job"]}'' ''{"job":"none","marks":["hk","job"]}'' ];
    part.whole-beside = [ null ''["zone"]'' ];
    part.behind-conditions = [ ''["hk","job"]'' ''["hk","job"]'' ];
    part.above-and-below = [ ''["host","system"]'' ''["host","system"]'' ];
    part.beside-host = [ null ''{"one":{"marks":[]}}'' ];
    part.beside-inside-whole = [ ''{"names":["ok","web"],"ok":3}'' ''{"names":["ok","web"],"ok":3}'' ];
    part.custom-specs = [ ''{"fromA":true,"fromB":true}'' ''{"fromA":true,"fromB":true}'' ];
    part.fields = [ ''{"one":{"fromA":true,"fromB":true}}'' ''{"one":{"fromB":true}}'' ];
    part.host-job = [ null ''["hk","job"]'' ];
    part.host-job-set = [ ''{"hk":true,"job":true}'' ''{"hk":true,"job":true}'' ];
    part.host-job-typed = [ ''["hk","job","job"]'' ''["hk","job"]'' ];
    part.inside-typed = [ ''{"web":{"meta":1,"prod":2}}'' ''{"web":{"meta":1,"prod":2}}'' ];
    part.inside-whole = [ null ''{"web":{"meta":1,"prod":2}}'' ];
    part.list = [ ''{"one":["b","a"]}'' ''{"one":["b"]}'' ];
    part.nested = [ ''{"one":{"meta":{"a":1,"b":2}}}'' ''{"one":{"meta":{"b":2}}}'' ];
    part.nested-flat = [ null ''{"one":{"meta":{"b":2}}}'' ];
    part.not-its-type = [ null ''{"one":{"a":1}}'' ];
    part.one-system = [ ''{"one":{"a":1,"b":1}}'' ''{"one":{"b":1}}'' ];
    part.one-typed = [ null ''{"one":{"b":1}}'' ];
    part.opaque = [ ''{"one":{"config":{"a":1}}}'' ''{"one":{"config":{"a":1}}}'' ];
    part.opaque-same = [ null ''{"one":1}'' ];
    part.opaque-two = [ null ''{"one":{"b":1}}'' ];
    part.other-field = [ ''{"names":["x","y","z"],"y":1,"z":1}'' null ];
    part.package = [ ''"p"'' ''"p"'' ];
    part.package-beside = [ ''{"p":"p","q":"q"}'' ''{"q":"q"}'' ];
    part.packages = [ null ''{"one":"/nix/store/vhmjqjd88fi6h0v3hhf0ww6dajwsz5rg-q"}'' ];
    part.poison = [ ''{"fields":["x","y"],"names":["bad","one"],"y":1}'' ''{"fields":["y"],"names":["bad","one"],"y":1}'' ];
    part.scalar-apart = [ null ''{"one":2}'' ];
    part.scalar-same = [ ''{"one":1}'' ''{"one":1}'' ];
    part.side-by-side = [ ''["job","zone"]'' ''["zone"]'' ];
    part.system-and-none = [ ''{"one":{"c":1},"one@aarch64-linux":{"b":1},"one@x86_64-linux":{"a":1}}'' null ];
    part.systems = [ ''{"one@aarch64-linux":{"b":1},"one@x86_64-linux":{"a":1}}'' ''{"one@aarch64-linux":{"b":1},"one@x86_64-linux":{"a":1}}'' ];
    part.systems-typed = [ ''{"one@aarch64-linux":{"b":1},"one@x86_64-linux":{"a":1}}'' ''{"one@aarch64-linux":{"b":1},"one@x86_64-linux":{"a":1}}'' ];
    part.twice-one-field = [ null ''{"one":{"x":2}}'' ];
    part.two-hosts = [ null ''{"one":{"marks":[]}}'' ];
    part.two-hosts-names = [ ''["one"]'' ''["one"]'' ];
    part.two-systems = [ null ''{"one":1}'' ];
    part.types-apart = [ null ''{"one":{"b":1}}'' ];
  };
  cells = builtins.mapAttrs (g: builtins.mapAttrs (n: c: let a = builtins.head answers.${g}.${n}; in { inherit (c) expr; } // (if a == null then { expectedError = { type = "ThrownError"; } // lib.optionalAttrs (c ? msg) { inherit (c) msg; }; } else { expected = builtins.fromJSON a; })));
in
{
  flake.tests = cells {
  target = {
    alone = ent { read = own; };
    system = ent { at = [ "flake-system" ]; read = own; }; host = ent { at = [ "host" ]; read = own; };
    job = ent { at = [ "job" ]; read = own; }; cell = ent { at = [ "cell" ]; read = own; }; user = ent { at = [ "user" ]; read = own; };
    everywhere = ent { at = [ "flake-system" "host" "job" "cell" "user" ]; read = own; };
    alias = ent { at = [ "flake-system" ]; change = to "b"; read = r: { own = own r; b = r.b.marks; }; };
    alias-job = ent { at = [ "job" "user" ]; change = to "b"; read = r: { own = own r; b = r.b.marks; }; };
    alias-of-many = ent { at = [ "job" "user" "host" "flake-system" ]; change = to "b"; read = r: { own = own r; b = r.b.marks; }; };
    other-builder = ent { at = [ "job" ]; change = _: { intoAttr = o "b"; instantiate = { modules, ... }: { vm = marksOf modules; }; }; read = r: { own = own r; b = r.b.vm; }; };
    other-class = ent { at = [ "user" ]; change = _: { intoAttr = o "b"; class = "other"; }; more = _: { den.classes.other.description = "o"; den.schema.host.includes = [ { other.marks = [ "ho" ]; } ]; den.schema.user.includes = [ { other.marks = [ "uo" ]; } ]; }; read = r: { own = own r; b = r.b.marks; }; };
    other-host = ent { change = to "b"; more = { q, ... }: { den.hosts.${x}.berg = { class = "sheet"; intoAttr = o "berg"; instantiate = builder; }; den.aspects.berg.includes = [ q.ask ]; }; read = r: { own = own r; b = r.b.marks; berg = r.berg.marks; }; };
    # a policy listed at a host and at its user; what a policy adds to the user
    listed-twice = ent { at = [ "host" "user" ]; change = to "b"; read = r: r.b.marks; };
    unasked-host = ent { at = [ "job" ]; more = _: { den.hosts.${x}.berg = { class = "sheet"; intoAttr = o "berg"; instantiate = throw "BERG"; }; den.aspects.berg.sheet.marks = throw "BERG"; }; read = r: { names = builtins.attrNames r; own = own r; }; };
    unread-request = ent { at = [ "job" ]; change = _: { intoAttr = o "b"; instantiate = throw "POISON"; class = throw "POISON"; }; read = r: { names = builtins.attrNames r; own = own r; }; };
    home-twice = home ({ p, home, config, ... }: { den.policies.ask = { system, ... }: lib.optionals (system == x) [ (p.instantiate home) (p.instantiate (home // { intoAttr = o "b"; })) ]; expr = config.flake.out; });
    home-pkgs = home ({ p, home, config, ... }: { den.policies.ask = { system, ... }: lib.optionals (system == x) [ (p.instantiate (home // { intoAttr = o "b"; pkgs.mine = "replaced"; })) ]; expr = config.flake.out; });
    home-pkgs-mapped = home ({ p, home, config, ... }: { den.policies.ask = { system, ... }: lib.optionals (system == x) [ (p.instantiate (home // builtins.mapAttrs (_: v: v // { mine = "replaced"; }) { inherit (home) pkgs; } // { intoAttr = o "b"; })) ]; expr = config.flake.out; });
    builder-merged = ent { at = [ "flake-system" ]; change = h: { intoAttr = o "b"; instantiate = h.instantiate // { __functor = _: _: { marks = [ "new" ]; }; }; }; read = r: { own = own r; b = r.b.marks; }; };
    home-pkgs-own-path = home ({ p, home, config, ... }: { den.policies.ask = { system, ... }: lib.optionals (system == x) [ (p.instantiate (home // { pkgs = home.pkgs // { mine = "replaced"; }; })) ]; expr = config.flake.out; });
  };
  # two hosts that claim one output: refused where it is read, and nowhere else; the text names both, the output and the way out
  owners = let
    two = a: b: body: t ({ config, out, ... }@s: { den.hosts.${x} = { ${a} = { class = "sheet"; intoAttr = o "one"; instantiate = builder; }; ${b} = { class = "sheet"; intoAttr = o "one"; instantiate = builder; }; }; imports = [ (body s).more or { } ]; expr = (body s).read or (let r = builtins.tryEval (builtins.deepSeq out.one true); in { inherit (r) success; names = builtins.attrNames out; }); });
  in {
    caught = two "igloo" "berg" (_: { }); caught-swapped = two "berg" "igloo" (_: { });
    said = two "igloo" "berg" ({ out, ... }: { read = out.one; }) // { msg = "flake\\.out\\.one is asked for by host `berg` and host `igloo`.*path of its own.*one owner"; };
    said-swapped = two "berg" "igloo" ({ out, ... }: { read = out.one; }) // { msg = "flake\\.out\\.one is asked for by host `berg` and host `igloo`.*path of its own.*one owner"; };
    one-owner = two "igloo" "berg" ({ out, ... }: { more.den.hosts.${x}.berg.intoAttr = lib.mkForce [ ]; read = builtins.attrNames out.one; });
    namespaces = two "igloo" "berg" ({ config, ... }: { more.den.hosts.${x}.berg.intoAttr = lib.mkForce [ "other" "one" ]; read = [ (builtins.attrNames config.flake.out) (builtins.attrNames config.flake.other) config.flake.other.one.marks ]; });
    two-supports = ent { at = [ "flake-system" "host" ]; read = own; };
    parts = give [ { n = "a"; t = fields; v.a = 1; } { n = "b"; t = fields; v.b = 2; } ];
  };
  from = lib.genAttrs [ "system" "host" "job" "user" "cell" ] (at: ent { at = [ (if at == "system" then "flake-system" else at) ]; change = _: { intoAttr = o "b"; instantiate = { modules, ... }: marksOf modules; }; read = r: r.b; });
  part = {
    # Den's own two programs, each producer saying what it gives: test-custom-specs-unchanged, and a host and its job
    custom-specs = t ({ p, q, config, ... }: {
      den.hosts.${x}.igloo = { }; den.hosts.${a}.penguin.intoAttr = [ "nixosConfigurations" "shared" ];
      den.policies.custom-shared = { system, ... }: lib.optionals (system == x) (map (n: p.instantiate { name = "custom-${n}"; class = "nixos"; system = x; intoAttr = [ "nixosConfigurations" "shared" ]; contributionType = fields; instantiate = _: { ${"from${n}"} = true; }; }) [ "A" "B" ]);
      den.schema.flake-system.includes = [ q.custom-shared ]; expr = config.flake.nixosConfigurations."shared@${x}";
    });
    # one policy at two scopes of a host, and at a system and the flake above it, with no system said
    side-by-side = t ({ p, q, out, ... }: { den.hosts.${x}.igloo = { }; den.policies.open = { host, ... }: map (k: p.resolve.to k { ${k}.name = k; }) [ "job" "zone" ]; den.policies.s = { host, ... }: [ (p.instantiate { name = "s"; class = "sheet"; intoAttr = o "one"; instantiate = builder; }) ]; den.schema.host.includes = [ q.open ]; den.schema.job.includes = [ (say "job") q.s ]; den.schema.zone.includes = [ (say "zone") q.s ]; expr = out.one.marks; });
    above-and-below = t ({ p, q, out, ... }: { den.hosts.${x}.igloo = { }; den.policies.s = _: [ (p.instantiate { name = "s"; class = "sheet"; intoAttr = o "one"; instantiate = builder; }) ]; den.schema.host.includes = [ (say "host") ]; den.schema.flake.includes = [ q.s ]; den.schema.flake-system.includes = [ (say "system") q.s ]; expr = out.one.marks; });
    # One policy listed at a host and at its job. A name that its header takes and only the job binds makes two requests, whether the builder uses it
    # or not. Who takes the whole scope is applied once, in the scope that holds the other: what its builder would have read at the job is not read.
    named-used = readers (give: { host, job ? null, ... }: give job); named-unused = readers (give: { host, job ? null, ... }: give null);
    whole-used = readers (give: c: give (c.job or null)); whole-unused = readers (give: c: give null); args-used = readers (give: { host, ... }@c: give (c.job or null)); self-used = readers (give: { self, ... }: give (self.job or null));
    # with no scope above that asks as well, nobody's reading stands for the others
    whole-beside = t ({ p, q, out, ... }: { den.hosts.${x}.igloo = { }; den.policies.open = { host, ... }: map (k: p.resolve.to k { ${k}.name = k; }) [ "job" "zone" ]; den.policies.s = c: [ (p.instantiate { name = "s"; class = "sheet"; intoAttr = o "one"; instantiate = builder; }) ]; den.schema.host.includes = [ q.open ]; den.schema.job.includes = [ (say "job") q.s ]; den.schema.zone.includes = [ (say "zone") q.s ]; expr = out.one.marks; });
    # the same declared policy behind two conditions
    behind-conditions = t ({ p, q, out, ... }: { den.hosts.${x}.igloo = { }; den.policies = { open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; s = { host, ... }: [ (p.instantiate { name = "s"; class = "sheet"; intoAttr = o "one"; instantiate = builder; }) ]; }; den.schema.host.includes = [ (say "hk") q.open (p.when (_: true) q.s) ]; den.schema.job.includes = [ (say "job") (p.when (_: true) q.s) ]; expr = out.one.marks; });
    two-systems = t ({ p, q, out, ... }: { den.systems = [ x a ]; den.policies.s = _: [ (p.instantiate { name = "s"; class = "sheet"; intoAttr = o "one"; instantiate = _: 1; }) ]; den.schema.flake-system.includes = [ q.s ]; expr = out; });
    fields = give [ { t = fields; v.fromA = true; } { t = fields; v.fromB = true; } ];
    nested = give [ { t = T.lazyAttrsOf fields; v.meta.a = 1; } { t = T.lazyAttrsOf fields; v.meta.b = 2; } ];
    nested-flat = give [ { t = fields; v.meta.a = 1; } { t = fields; v.meta.b = 2; } ];
    list = give [ { t = T.listOf T.str; v = [ "a" ]; } { t = T.listOf T.str; v = [ "b" ]; } ];
    scalar-same = give [ { t = T.int; v = 1; } { t = T.int; v = 1; } ];
    scalar-apart = give [ { t = T.int; v = 1; } { t = T.int; v = 2; } ];
    package = read (give [ { t = T.package; v = drv "p"; } ]) (r: r.one.name);
    packages = give [ { t = T.package; v = drv "p"; } { t = T.package; v = drv "q"; } ];
    package-beside = read (give [ { t = T.lazyAttrsOf T.package; v.p = drv "p"; } { t = T.lazyAttrsOf T.package; v.q = drv "q"; } ]) (r: builtins.mapAttrs (_: d: d.name) r.one);
    opaque = give [ { v.config.a = 1; } ]; opaque-two = give [ { v.a = 1; } { v.b = 1; } ]; opaque-same = give [ { v = 1; } { v = 1; } ];
    one-typed = give [ { n = "whole"; v.a = 1; } { n = "part"; t = fields; v.b = 1; } ];
    types-apart = give [ { t = T.listOf T.str; v = [ "a" ]; } { t = fields; v.b = 1; } ];
    not-its-type = give [ { t = T.listOf T.str; v.a = 1; } ];
    twice-one-field = give [ { n = "first"; t = fields; v.x = 1; } { n = "second"; t = fields; v.x = 2; } ];
    other-field = read (give [ { t = fields; v = { x = 1; y = 1; }; } { t = fields; v = { x = 2; z = 1; }; } ]) (r: { inherit (r.one) y z; names = builtins.attrNames r.one; });
    poison = read (give [ { t = fields; v = { x = throw "POISON"; }; } { t = fields; v.y = 1; } { at = o "bad"; v = throw "POISON"; } ]) (r: { names = builtins.attrNames r; inherit (r.one) y; fields = builtins.attrNames r.one; });
    systems = give [ { s = x; v.a = 1; } { s = a; v.b = 1; } ]; systems-typed = give [ { s = x; t = fields; v.a = 1; } { s = a; t = fields; v.b = 1; } ]; one-system = give [ { s = x; t = fields; v.a = 1; } { s = x; t = fields; v.b = 1; } ];
    system-and-none = give [ { s = x; v.a = 1; } { s = a; v.b = 1; } { t = fields; v.c = 1; } ];
    inside-typed = give [ { at = [ "out" "web" ]; t = fields; v.meta = 1; } { at = [ "out" "web" "prod" ]; t = T.int; v = 2; } ]; inside-whole = give [ { at = [ "out" "web" ]; v.meta = 1; } { at = [ "out" "web" "prod" ]; t = T.int; v = 2; } ];
    beside-inside-whole = read (give [ { at = [ "out" "web" ]; v.meta = 1; } { at = [ "out" "web" "prod" ]; v = 2; } { at = o "ok"; v = 3; } ]) (r: { names = builtins.attrNames r; inherit (r) ok; });
    host-job = hostJob { }; host-job-typed = hostJob { contributionType = T.listOf T.str; };
    host-job-set = hostJobAs { contributionType = T.lazyAttrsOf T.bool; } (ms: lib.genAttrs ms (_: true));
    beside-host = t ({ p, q, out, ... }: { den.hosts.${x}.igloo = { class = "sheet"; intoAttr = o "one"; instantiate = builder; }; den.policies.c = { system, ... }: lib.optional (system == x) (p.instantiate { name = "c"; class = "sheet"; system = x; intoAttr = o "one"; contributionType = fields; instantiate = _: { b = 1; }; }); den.schema.flake-system.includes = [ q.c ]; expr = out; });
    two-hosts = t ({ out, ... }: { den.hosts.${x} = lib.genAttrs [ "igloo" "berg" ] (_: { class = "sheet"; intoAttr = o "one"; instantiate = builder; }); expr = out; });
    two-hosts-names = t ({ out, ... }: { den.hosts.${x} = lib.genAttrs [ "igloo" "berg" ] (_: { class = "sheet"; intoAttr = o "one"; instantiate = builder; }); expr = builtins.attrNames out; });
  };
  };
}
