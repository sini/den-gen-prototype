# What stands at a place. What a policy has built holds what stands where it fired, and below as far as the next entity, whichever
# place that is; and a list means the same at every place: a condition in it is decided there, and a policy in it fires there. A cell
# gives what each sheet holds, or the marks that reached a host.
{
  h,
  entry ? import h.root {
    gen.lib.roster = h.r;
    nixpkgs = h.nixpkgsPath;
  },
}:
let
  lib = h.np;
  x = "x86_64-linux";
  open.config._module.freeformType = lib.types.lazyAttrsOf (lib.types.listOf lib.types.str);
  flake =
    body:
    (lib.evalModules {
      specialArgs.inputs = {
        den = entry;
        self = { };
        nixpkgs = {
          lib = lib // {
            nixosSystem = args: lib.evalModules { modules = args.modules ++ [ open ]; };
          };
          outPath = h.nixpkgsPath;
          legacyPackages.${x} = { };
        };
      };
      modules = [
        entry.flakeModule
        (
          { den, ... }:
          let
            p = den.lib.policy;
            q = den.policies;
          in
          {
            imports = [ (body { inherit den p q; }) ];
            den.classes.sheet.description = "a sheet";
            den.classes.other.description = "another";
            den.schema = lib.genAttrs [ "job" "step" "guest" "env" ] (_: { isEntity = true; });
            den.migrations.user-host-content.acknowledged = true;
            den.hosts.${x}.igloo.users.tux = { };
            den.policies = {
              job = _: [ (p.resolve.to "job" { job.name = "j"; }) ];
              step = _: [ (p.resolve.to "step" { step.name = "s"; }) ];
              guest = _: [ (p.resolve.to "guest" { guest = { name = "g"; class = "nixos"; }; }) ];
              env = _: [ (p.resolve.to "env" { env.name = "e"; }) ];
              place = { env, ... }: [ (p.resolve.to "host" { host = den.hosts.${x}.igloo; }) ];
              builds = _: [ (sheet p "s") ];
              asks = { host, ... }: [ (sheet p "s") ];
              gives = _: [ (p.include (part "gives")) ];
              touch = { job, ... }: [ (p.include (part "touch")) ];
              binds = { ... }: [ (p.resolve { ready = "r"; }) ];
              chain = _: [ (p.include { includes = [ q.gives (part "link") ]; }) ];
              brings = _: [ (p.include (p.when yes (part "brought"))) ];
              called = _: [ (p.include { includes = [ ({ host, ... }: part "of-${host.name}") ]; }) ];
              calls = _: [ (p.include { includes = [ q.called ]; }) ];
              listed = _: [ (p.include { includes = [ ({ host, ... }: [ (p.include (part "of-${host.name}")) ]) ]; }) ];
              effects = _: [ (p.include { includes = [ q.listed ]; }) ];
              reads = { ready, ... }: [ (p.include (part "ready")) ];
              cuts = _: [ (p.exclude q.touch) ];
            };
          }
        )
      ];
    }).config.flake;
  sheet = p: name: p.instantiate (sheetAt [ "sheets" name ]);
  sheetAt = path: {
    name = lib.last path;
    class = "sheet";
    intoAttr = path;
    instantiate = { modules, ... }: marksOf (lib.evalModules { modules = builtins.filter (m: !(m ? nixpkgs)) modules ++ [ open ]; }).config;
  };
  marksOf = c: lib.sort lib.lessThan (c.marks or [ ]);
  say = s: { sheet.marks = [ s ]; };
  part = s: { nixos.marks = [ s ]; };
  part' = s: { marks = [ s ]; };
  both = s: say s // part s;
  sheets = body: (flake body).sheets or { };
  # each output by itself, and which are refused; `q.open`, a policy that opens a scope of a kind
  claims = body:
    let
      read = v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "refused";
      nested = v: (builtins.tryEval (builtins.isAttrs v)).value;
    in
    builtins.mapAttrs (_: v: if nested v then builtins.mapAttrs (_: read) v else read v) (sheets (a@{ q, p, ... }: {
      imports = [ (body (a // { q = q // { open = kind: { __isPolicy = true; name = "open-${kind}"; fn = { host, ... }: [ (p.resolve.to kind { ${kind}.name = kind; }) ]; }; }; })) ];
      den.schema = lib.genAttrs [ "a" "z" "zone" ] (_: { isEntity = true; });
    }));
  host = body: marksOf (flake body).nixosConfigurations.igloo.config;
  refused = expr: {
    inherit expr;
    expectedError.type = "ThrownError";
  };
  # every place says its own name
  full = { q, ... }: {
    den.aspects.igloo = say "igloo";
    den.aspects.tux = say "tux";
    den.schema.host.includes = [ (say "host") q.job ];
    den.schema.user.includes = [ (say "user") ];
    den.schema.job.includes = [ (say "job") q.step ];
    den.schema.step.includes = [ (say "step") ];
  };
  # the full fleet, and a policy of one kind that builds
  at = kind: effects: sheets (a@{ q, ... }: {
    imports = [ (full a) ];
    den.schema.${kind}.includes = [ q.here ];
    den.policies.here = _: effects a.p;
  });
  yes = _: true;
  no = _: false;
  # one list at every place a kind can stand at: the marks that reach the host
  everywhere = list: lib.genAttrs [ "host" "user" "job" "step" "guest" ] (kind: host (a@{ den, q, ... }: {
    imports = [ { den.schema.${kind}.includes = list a; } ];
    den.schema.host.includes = [ den.batteries.user-aspects q.job q.guest ];
    den.schema.job.includes = [ q.step ];
    den.aspects.named = part "named";
    den.aspects.applied = { host, ... }: { includes = [ (a.p.when yes (part "applied")) (a.p.when no (part "off")) ]; };
  }));
  same = marks: lib.genAttrs [ "host" "user" "job" "step" "guest" ] (_: marks);
  # one list at a job of the host
  job = body: host (a@{ q, ... }: { imports = [ (body a) ]; den.schema.host.includes = [ q.job ]; });
in
{
  # a policy of a user builds from what stands at the user, with or without content there, and so does one of a home
  user = {
    expr = [
      (at "user" (p: [ (sheet p "s") ]))
      (at "user" (p: [ (sheet p "s") (p.include (say "with")) (p.provide { class = "sheet"; module.marks = [ "given" ]; }) ]))
      (sheets ({ q, ... }: { den.schema.user.includes = [ q.builds ]; }))
      (sheets ({ q, ... }: { den.aspects.tux = say "tux" // { includes = [ q.builds ]; }; den.aspects.igloo = say "igloo"; }))
      (sheets ({ q, p, ... }: { den.schema.user.includes = [ q.builds q.stop ]; den.policies.stop = _: [ (p.exclude q.builds) ]; }))
      (sheets ({ q, p, ... }: {
        den.hosts.${x}.igloo.users.pol = { };
        den.aspects.pol = say "pol";
        den.schema.user.includes = [ q.each q.job ];
        den.schema.job.includes = [ (say "job") ];
        den.policies.each = { user, ... }: [ (sheet p user.name) ];
      }))
      (sheets ({ q, ... }: { den.homes.${x}.pam = { }; den.aspects.pam = say "pam"; den.schema.home.includes = [ (say "home") q.builds ]; }))
    ];
    expected = [
      { s = [ "tux" "user" ]; }
      { s = [ "given" "tux" "user" "with" ]; }
      { s = [ ]; }
      { s = [ "tux" ]; }
      { }
      { pol = [ "job" "pol" ]; tux = [ "job" ]; }
      { s = [ "home" "pam" ]; }
    ];
  };
  # a scope a policy opened: its own and what is below it, nothing of the host above or of a scope beside it
  opened = {
    expr = [
      (at "job" (p: [ (sheet p "s") ]))
      (at "job" (p: [ (sheet p "s") (p.include (say "with")) (p.provide { class = "sheet"; module.marks = [ "given" ]; }) ]))
      (at "step" (p: [ (sheet p "s") ]))
      (sheets ({ q, p, ... }: {
        den.aspects.igloo = say "igloo" // { includes = [ q.two ]; };
        den.policies.two = _: map (name: p.resolve.to.withIncludes "job" [ (say "with-${name}") ] { job = { inherit name; aspect = say "own-${name}"; }; }) [ "a" "b" ];
        den.schema.job.includes = [ ({ job, host, ... }: say "${job.name}-${host.name}") q.each ];
        den.policies.each = { job, ... }: [ (sheet p job.name) ];
      }))
      (sheets ({ q, ... }: { den.aspects.igloo = say "igloo" // { includes = [ q.guest ]; }; den.schema.guest.includes = [ (say "guest") q.builds ]; }))
      (sheets ({ q, p, ... }: {
        den.schema.host.includes = [ q.job ];
        den.schema.job.includes = [ (say "job") q.builds q.up ];
        den.policies.up = { host, ... }: [ (p.provide { receiver = host; class = "sheet"; module.marks = [ "up" ]; }) ];
      }))
    ];
    expected = [
      { s = [ "job" "step" ]; }
      { s = [ "given" "job" "step" "with" ]; }
      { s = [ "step" ]; }
      (lib.genAttrs [ "a" "b" ] (n: [ "${n}-igloo" "own-${n}" "with-${n}" ]))
      { s = [ "guest" ]; }
      { s = [ "job" ]; }
    ];
  };
  # a host: what is opened below it, not an isolated scope, and of its users what it takes
  host = {
    expr = [
      (at "host" (p: [ (sheet p "s") ]))
      (sheets (a@{ den, q, ... }: { imports = [ (full a) ]; den.schema.host.includes = [ den.batteries.user-aspects q.builds ]; }))
      (sheets ({ q, ... }: { den.schema.host.includes = [ (say "host") q.job q.builds ]; den.schema.job = { isolated = true; includes = [ (say "job") ]; }; }))
      (sheets ({ q, ... }: { den.schema.host.includes = [ (say "host") q.guest q.builds ]; den.schema.guest.includes = [ (say "guest") ]; }))
    ];
    expected = [
      { s = [ "host" "igloo" "job" "step" ]; }
      { s = [ "host" "igloo" "job" "step" "tux" "user" ]; }
      { s = [ "host" ]; }
      { s = [ "guest" "host" ]; }
    ];
  };
  # a system holds what is written at itself, and an entity a policy names is built from that entity
  above = {
    expr = [
      (sheets ({ q, ... }: { den.aspects.igloo = say "igloo"; den.schema.flake-system.includes = [ (say "system") q.builds ]; }))
      (sheets (a@{ den, p, q, ... }: {
        imports = [ (full a) ];
        den.schema.flake-system.includes = [ q.named ];
        den.policies.named = _: [ (p.instantiate (den.hosts.${x}.igloo // { class = "sheet"; intoAttr = [ "sheets" "s" ]; instantiate = { modules, ... }: marksOf (lib.evalModules { modules = modules ++ [ open { options.nixpkgs = lib.mkOption { type = lib.types.raw; }; } ]; }).config; })) ];
      }))
      (sheets ({ q, ... }: {
        den.aspects.igloo = say "igloo";
        den.schema.flake.includes = [ q.env ];
        den.schema.env.includes = [ (say "env") q.place ];
        den.schema.host.includes = [ q.job ];
        den.schema.job.includes = [ (say "job") q.builds ];
      }))
    ];
    expected = [ { s = [ "igloo" "system" ]; } { s = [ "host" "igloo" "job" "step" ]; } { s = [ "job" ]; } ];
  };
  # a plain route brings to a sheet what it brings to a host; any other is refused by name
  routed = {
    expr = map (kind: sheets ({ q, p, ... }: {
      imports = [ { den.schema.host.includes = [ q.job ]; } ];
      den.schema.${kind}.includes = [ { other.marks = [ "other" ]; } q.builds q.route ];
      den.policies.route = _: [ (p.route { fromClass = "other"; intoClass = "sheet"; path = [ ]; }) ];
    })) [ "host" "user" "job" ];
    expected = lib.genList (_: { s = [ "other" ]; }) 3;
  };
  routedAsk = refused (sheets ({ q, p, ... }: {
    den.schema.host.includes = [ { other.marks = [ "other" ]; } q.builds q.route ];
    den.policies.route = _: [ (p.route { fromClass = "other"; intoClass = "sheet"; path = [ ]; guard = _: true; }) ];
  }));

  # One application of a policy, reached on several ways, asks for its output once: it is built from the place above, whatever the lists'
  # order and the scopes' names, with the sheet of every place below that lists it (a user's, too, which the host takes nothing of). An application is the policy, what its header takes of the scope, and which effect it is.
  claimedOnce = {
    expr = map (body: claims (a@{ q, ... }: { imports = [ (body a) ]; den.aspects.igloo = say "igloo"; den.aspects.tux = say "tux"; })) (
      lib.concatMap (kind: map (list: { q, p, ... }: {
        den.schema.host.includes = list [ (q.open kind) q.job q.asks ];
        den.schema.${kind}.includes = list [ (say "below") q.asks ];
        den.schema.job.includes = [ q.asks ];
      }) [ lib.id lib.reverseList ]) [ "a" "z" ]
      ++ [
        ({ q, ... }: { den.default.includes = [ q.asks ]; })
        ({ q, ... }: { den.default.includes = [ q.builds ]; den.schema.host.includes = [ q.job ]; den.schema.job.includes = [ q.builds (say "below") ]; })
        ({ den, q, ... }: { den.aspects.role.includes = [ q.asks ]; den.schema.host.includes = [ q.asks den.aspects.role q.job ]; den.schema.job.includes = [ den.aspects.role ({ host, ... }: { includes = [ q.asks ]; }) ]; })
        # another scope of the policy, but nothing of it that the policy asks for
        ({ q, p, ... }: { den.schema.host.includes = [ q.asksAll q.job ]; den.policies.asksAll = { host, ... }@c: [ (sheet p "s") ]; den.schema.job.includes = [ q.asksAll (say "below") ]; })
      ]
    );
    expected = lib.genList (_: { s = [ "below" "igloo" ]; }) 4 ++ [ { s = [ "igloo" "tux" ]; } { s = [ "below" "igloo" "tux" ]; } { s = [ "igloo" ]; } { s = [ "below" "igloo" ]; } ];
  };
  # the flake, a system and a host stand below each other as a host and its scopes do
  claimedOuter = {
    expr = map (lists: claims ({ q, p, ... }: {
      den.aspects.igloo = say "igloo";
      den.policies.wide = _: [ (p.instantiate (sheetAt [ "sheets" "s" ] // { system = x; })) ];
      den.schema = lib.genAttrs lists (_: { includes = [ q.wide ]; });
    })) [ [ "flake" ] [ "flake" "flake-system" ] [ "flake-system" "host" ] [ "flake" "flake-system" "host" "user" ] ];
    expected = lib.genList (_: { s = [ "igloo" ]; }) 4;
  };
  # Distinct requests for one output: each gives one finished thing, and two are refused by name where the output is read (Den keeps the last by the names of the places). One policy at two places is one request with what both hold, built in the
  # higher, unless its header names what only one of them binds. No output beside it is touched.
  claimedTwice = {
    expr = map (body: claims (a@{ q, p, ... }: {
      imports = [ (body a) ];
      den.schema.host.includes = [ q.free q.job (q.open "zone") (say "host") ];
      den.schema.job.includes = [ (say "job") ];
      den.schema.zone.includes = [ (say "zone") ];
      den.policies.free = { host, ... }: [ (sheet p "free") ];
      den.policies.other = { host, ... }: [ (sheet p "s") ];
      den.policies.third = { zone, ... }: [ (sheet p "s") ];
      den.policies.fourth = { job, ... }: [ (sheet p "s") ];
    })) [
      # at one place; at the host and at a scope of it; at the host and at two
      ({ q, ... }: { den.schema.host.includes = [ q.asks q.other ]; })
      ({ q, ... }: { den.schema.host.includes = [ q.asks ]; den.schema.job.includes = [ q.fourth ]; })
      ({ q, ... }: { den.schema.host.includes = [ q.asks ]; den.schema.job.includes = [ q.fourth ]; den.schema.zone.includes = [ q.third ]; })
      # one policy where it can read more: an optional name, its own place, the whole of its argument
      ({ q, p, ... }: { den.schema.host.includes = [ q.more ]; den.schema.job.includes = [ q.more ]; den.policies.more = { host, job ? null, ... }: [ (sheet p "s") ]; })
      ({ q, p, ... }: { den.schema.host.includes = [ q.more ]; den.schema.job.includes = [ q.more ]; den.policies.more = { self, ... }: [ (sheet p "s") ]; })
      ({ q, p, ... }: { den.schema.host.includes = [ q.more ]; den.schema.job.includes = [ q.more ]; den.policies.more = c: [ (sheet p "s") ]; })
      # side by side, in either order
      ({ q, ... }: { den.schema.job.includes = [ q.fourth ]; den.schema.zone.includes = [ q.third ]; })
      ({ q, ... }: { den.schema.job.includes = [ q.asks ]; den.schema.zone.includes = [ q.asks ]; })
      # what a user has the host does not hold, but where it takes it
      ({ q, p, ... }: { den.schema.host.includes = [ q.asks ]; den.schema.user.includes = [ (say "user") q.mine ]; den.policies.mine = { user, ... }: [ (sheet p "s") ]; })
      ({ den, q, p, ... }: { den.schema.host.includes = [ den.batteries.user-aspects q.asks ]; den.schema.user.includes = [ (say "user") q.mine ]; den.policies.mine = { user, ... }: [ (sheet p "s") ]; })
    ];
    expected =
      let all = [ "host" "job" "zone" ]; in
      lib.genList (_: { free = all; s = "refused"; }) 4 ++ lib.genList (_: { free = all; s = all; }) 2 ++ [ { free = all; s = "refused"; } ]
      ++ [ { free = all; s = [ "job" "zone" ]; } { free = all; s = "refused"; } { free = [ "host" "job" "user" "zone" ]; s = "refused"; } ];
  };
  # What a policy returns is one finished thing, whatever it is made with: two are refused (Den keeps the last). Where each says by its type
  # that it gives a part, they stand beside each other whatever the order, and one field given twice is refused where it is read.
  returned = {
    expr = map (body: claims (a@{ q, p, ... }: { imports = [ (body a) ]; den.schema.host.includes = [ q.one q.other ]; })) (
      let
        gives = p: v: p.instantiate (sheetAt [ "sheets" "s" ] // { contributionType = lib.types.lazyAttrsOf lib.types.raw; instantiate = _: v; });
        builds = p: v: p.instantiate (sheetAt [ "sheets" "s" ] // { instantiate = { modules, ... }: v; });
        two = one: other: { p, ... }: { den.policies.one = { host, ... }: [ (one p) ]; den.policies.other = { host, ... }: [ (other p) ]; };
        a = p: gives p { a = 1; };
        b = p: gives p { b = 2; };
      in
      [
        (two a b)
        (two b a)
        (two (p: builds p { a = 1; }) b)
        (two b (p: builds p { a = 1; }))
        (two (p: gives p { a = 1; b = 2; }) b)
        (two a (p: gives p { b = throw "a field nobody asked for"; }))
        # two that say nothing of it, whatever the fields they come to
        (two (p: builds p { a = 1; }) (p: builds p { b = 2; }))
      ]
    );
    expected = lib.genList (_: { s = { a = 1; b = 2; }; }) 2 ++ lib.genList (_: { s = "refused"; }) 2 ++ [ { s = { a = 1; b = "refused"; }; } { s = { a = 1; b = "refused"; }; } { s = "refused"; } ];
  };
  # an entity's own output is a finished thing as well: nothing else stands there, and no other builder takes its place
  returnedHost = {
    expr = map (spec: let f = flake ({ q, p, ... }: {
      den.aspects.igloo = part "igloo";
      den.schema.host.includes = [ q.asks' ];
      den.policies.asks' = { host, ... }: [ (p.instantiate (spec host)) ];
    }); r = builtins.tryEval (let c = f.nixosConfigurations.igloo; v = { marks = marksOf (c.config or { }); extra = c.extra or null; }; in builtins.deepSeq v v); in if r.success then r.value else "refused") (
      let at = { name = "extra"; class = "nixos"; intoAttr = [ "nixosConfigurations" "igloo" ]; }; in
      [
        (_: at // { instantiate = _: { extra = 1; }; })
        (_: at // { instantiate = { modules, ... }: { extra = 1; }; })
        (host: host // { instantiate = args: { extra = 1; }; })
      ]
    );
    expected = [ "refused" "refused" "refused" ];
  };
  # the output is the whole path, a segment at a time, with the system it is given where several share it
  claimedPath = {
    expr = map claims [
      ({ q, p, ... }: { den.schema.host.includes = [ q.dots q.dot ]; den.policies.dots = { host, ... }: map (path: p.instantiate (sheetAt ([ "sheets" ] ++ path))) [ [ "a.b" ] [ "a" "b" ] ]; den.policies.dot = { host, ... }: [ (sheet p "a.b") ]; })
      ({ q, p, ... }: {
        den.hosts.aarch64-linux.berg.users.tux = { };
        den.hosts.${x}.cold.users.tux = { };
        den.schema.host.includes = [ q.each ({ host, ... }: say host.name) ];
        den.policies.each = { host, ... }: [ (p.instantiate (sheetAt [ "sheets" "s" ] // { inherit (host) system; })) ];
      })
      # with the system written in the path, what is built is given none
      ({ q, p, ... }: { den.schema.host.includes = [ q.each ]; den.policies.each = { host, ... }: [ (p.instantiate (sheetAt [ "sheets" "s-${host.system}" ] // { instantiate = { modules, ... }: builtins.length (builtins.filter (m: m ? nixpkgs) modules); })) ]; })
      # what one policy asks for at each place by another name is not one output
      ({ q, p, ... }: { den.default.includes = [ q.each ]; den.aspects.igloo = say "igloo"; den.aspects.tux = say "tux"; den.policies.each = c: [ (sheet p (c.user.name or c.host.name)) ]; })
    ];
    expected = [ { a.b = [ ]; "a.b" = "refused"; } { "s@aarch64-linux" = [ "berg" ]; "s@${x}" = "refused"; } { "s-${x}" = 0; } { igloo = [ "igloo" ]; tux = [ "tux" ]; } ];
  };
  # a user's policy that cannot be read hides no other output from who lists them
  unread = {
    expr = lib.attrNames (sheets ({ q, p, ... }: {
      den.hosts.${x}.north.users.tux = { };
      den.schema.user.includes = [ q.each ];
      den.policies.each = { host, user, ... }: if host.name == "north" then throw "not read" else [ (sheet p host.name) ];
    }));
    expected = [ "igloo" ];
  };

  # a condition over a part, an aspect, an effect or a list means the same at every place
  when = {
    expr = map everywhere [
      ({ p, ... }: [ (p.when yes (part "when")) (part "beside") ])
      ({ p, ... }: [ (p.when no (part "when")) (part "beside") ])
      ({ p, den, ... }: [ (p.when yes den.aspects.named) (p.when yes (p.include (part "effect"))) ])
      ({ p, ... }: p.when yes [ (part "a") (part "b") ])
      ({ p, ... }: [ (p.when yes (p.when yes (part "twice"))) (p.when yes (p.when no (part "half"))) ])
      ({ p, ... }: [ { includes = [ (p.when yes (part "inside")) ]; } ])
      ({ p, ... }: [ ({ host, ... }: { includes = [ (p.when yes (part "returned")) ]; }) ])
      ({ p, ... }: [ (p.when no { nixos = throw "a part nobody asked for"; includes = throw "nor its list"; }) (part "cold") ])
      ({ den, ... }: [ den.aspects.applied ])
      ({ p, ... }: [ ({ host, ... }: { includes = [ (p.when yes (p.when yes (part "deep"))) (p.when yes (p.when no (part "off"))) (p.when yes { includes = [ (p.when yes (part "deeper")) ]; }) ]; }) ])
      # what a function returns may be the condition itself, a list, or a function that returns one
      ({ p, ... }: [ ({ host, ... }: p.when yes (part "bare")) ({ host, ... }: p.when no (part "off")) ])
      ({ p, ... }: [ ({ host, ... }: [ (p.include (part "effect")) (p.include { includes = [ ({ host, ... }: part "within") ]; }) ]) ])
      # another kind's name is not here, and that decides it
      ({ p, ... }: [ (p.when ({ env, ... }: true) (part "env")) (p.when ({ host, ... }: host.name == "igloo") (part "igloo")) ])
    ];
    expected = map same [ [ "beside" "when" ] [ "beside" ] [ "effect" "named" ] [ "a" "b" ] [ "twice" ] [ "inside" ] [ "returned" ] [ "cold" ] [ "applied" ] [ "deep" "deeper" ] [ "bare" ] [ "effect" "within" ] [ "igloo" ] ];
  };
  # at a scope also what a function returned by a function returns
  whenInner = {
    expr = lib.getAttrs [ "job" "step" "guest" ] (everywhere ({ p, ... }: [ ({ host, ... }: { includes = [ ({ host, ... }: { includes = [ (p.when yes (p.when yes (part "inner"))) ]; }) ]; }) ]));
    expected = lib.genAttrs [ "job" "step" "guest" ] (_: [ "inner" ]);
  };
  # and by every road a policy has to bring one
  whenGiven = {
    expr = [
      (everywhere ({ q, ... }: [ q.brings ]))
      (map (resolve: host ({ p, q, ... }: { den.schema.host.includes = [ q.opens ]; den.policies.opens = _: [ (resolve p) ]; })) [
        (p: p.resolve.to.withIncludes "job" [ (p.when yes (part "with")) ] { job.name = "w"; })
        (p: p.resolve.to "job" { job = { name = "w"; includes = [ (p.when yes (part "record")) ]; }; })
        (p: p.resolve.to "job" { job = { name = "w"; aspect.includes = [ (p.when yes (part "aspect")) ]; }; })
      ])
      (sheets ({ p, q, ... }: {
        den.schema.flake-system.includes = [ q.gives' (p.when ({ system, ... }: system == x) (say "system")) q.builds ];
        den.policies.gives' = _: [ (p.include (p.when yes (say "given"))) ];
      }))
    ];
    expected = [ (same [ "brought" ]) [ [ "with" ] [ "record" ] [ "aspect" ] ] { s = [ "given" "system" ]; } ];
  };
  # what stands behind a condition that holds acts as if it stood there: a policy, one that opens, binds or excludes, a function
  whenBehind = {
    expr = map (thing: map (wrap: job (a@{ p, q, ... }: {
      den.schema.job.includes = [ (wrap p { includes = [ (thing a) ]; }) q.reads q.touch ];
      den.schema.step.includes = [ (part "step") ];
    })) [ (p: v: p.when yes v) (_: v: v) ]) [ ({ q, ... }: q.gives) ({ q, ... }: q.step) ({ q, ... }: q.binds) ({ q, ... }: q.cuts) (_: { job, ... }: part "of-${job.name}") ];
    expected = map (marks: [ marks marks ]) [ [ "gives" "touch" ] [ "step" "touch" ] [ "ready" "touch" ] [ "touch" ] [ "of-j" "touch" ] ];
  };
  whenAsked = {
    expr = job ({ p, den, ... }: {
      den.aspects.named = part "named";
      den.aspects.igloo.includes = [ den.aspects.named ];
      den.schema.job.includes = [ (p.when ({ host, ... }: host.hasAspect den.aspects.named) (part "asked")) ];
    });
    expected = [ "asked" "named" ];
  };
  # What a scope asks of its host, user or a scope above before all is settled is answered yes where the aspects' own graph has it, and
  # refused by name elsewhere: it is never told no. A class module there asks when all is settled, and gets either answer.
  askedEarly = {
    expr = map (body: let v = job (a@{ den, q, p, ... }: {
      imports = [ (body a) ];
      den.aspects.named = part "named";
      den.policies.brings' = _: [ (p.include den.aspects.named) ];
      den.policies.cuts' = { host, ... }: [ (p.exclude den.aspects.named) ];
      den.aspects.other = part "other";
      den.aspects.role.includes = [ den.aspects.named ];
      den.aspects.applied = { host, ... }: { includes = [ den.aspects.named ]; };
      den.policies.cutsRole = { host, ... }: [ (p.exclude den.aspects.role) (p.exclude den.aspects.applied) ];
      den.policies.cutsOther = { host, ... }: [ (p.exclude den.aspects.other) ];
    }); r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "refused") (
      let
        ask = { den, p, ... }: p.when ({ host, ... }: host.hasAspect den.aspects.named) (part "yes");
        no = { den, p, ... }: p.when ({ host, ... }: !(host.hasAspect den.aspects.named)) (part "no");
        module = { den, ... }: { nixos = { host, ... }: part' (if host.hasAspect den.aspects.named then "yes" else "no"); };
      in
      [
        (a: { den.schema.job.includes = [ (ask a) ]; den.aspects.igloo.includes = [ a.den.aspects.named ]; })
        (a: { den.schema.job.includes = [ (ask a) ]; })
        (a: { den.schema.job.includes = [ (no a) ]; })
        (a: { den.schema.job.includes = [ (ask a) a.den.aspects.named ]; })
        (a: { den.schema.job.includes = [ (ask a) ]; den.schema.host.includes = [ a.q.brings' ]; })
        (a: { den.schema.job.includes = [ (ask a) ]; den.schema.host.includes = [ a.q.env ]; den.schema.env.includes = [ a.den.aspects.named ]; })
        (a: { den.schema.job.includes = [ a.q.told ]; den.policies.told = { host, ... }: lib.optional (host.hasAspect a.den.aspects.named) (a.p.include (part "yes")); })
        (a: { den.schema.job.includes = [ ({ host, ... }: { includes = lib.optional (host.hasAspect a.den.aspects.named) (part "yes"); }) ]; })
        (a: { den.schema.job.includes = [ a.q.step ]; den.schema.step.includes = [ (a.p.when ({ job, ... }: job.hasAspect a.den.aspects.named) (part "yes")) ]; })
        # of what the host's own policy excludes: by a condition, a policy, and at a step; not of another aspect, or by a scope's exclude
        (a: { den.schema.job.includes = [ (ask a) ]; den.schema.host.includes = [ a.den.aspects.named a.q.cuts' ]; })
        (a: { den.schema.job.includes = [ a.q.told ]; den.schema.host.includes = [ a.den.aspects.named a.q.cuts' ]; den.policies.told = { host, ... }: lib.optional (host.hasAspect a.den.aspects.named) (a.p.include (part "yes")); })
        (a: { den.schema.job.includes = [ a.q.step ]; den.schema.step.includes = [ (ask a) ]; den.schema.host.includes = [ a.den.aspects.named a.q.cuts' ]; })
        (a: { den.schema.job = { includes = [ a.q.step ]; excludes = [ a.den.aspects.named ]; }; den.schema.step.includes = [ (ask a) ]; den.aspects.igloo.includes = [ a.den.aspects.named ]; den.schema.host.includes = [ a.den.aspects.other a.q.cutsOther ]; })
        # nor of what only an excluded role brought: a role, asked by a condition, a policy and a function, a role in a role, a function, a user's; but of what is listed beside it
        (a: { den.schema.job.includes = [ (ask a) ]; den.schema.host.includes = [ a.den.aspects.role a.q.cutsRole ]; })
        (a: { den.schema.job.includes = [ a.q.told ]; den.schema.host.includes = [ a.den.aspects.role a.q.cutsRole ]; den.policies.told = { host, ... }: lib.optional (host.hasAspect a.den.aspects.named) (a.p.include (part "yes")); })
        (a: { den.schema.job.includes = [ ({ host, ... }: { includes = lib.optional (host.hasAspect a.den.aspects.named) (part "yes"); }) ]; den.schema.host.includes = [ a.den.aspects.role a.q.cutsRole ]; })
        (a: { den.schema.job.includes = [ (ask a) ]; den.schema.host.includes = [ { includes = [ a.den.aspects.role ]; } a.q.cutsRole ]; })
        (a: { den.schema.job.includes = [ (ask a) ]; den.schema.host.includes = [ a.den.aspects.applied a.q.cutsRole ]; })
        (a: { den.schema.job.includes = [ (ask a) ]; den.aspects.tux.includes = [ a.den.aspects.role ]; den.schema.host.includes = [ a.q.cutsRole ]; })
        (a: { den.schema.job.includes = [ (ask a) ]; den.schema.host.includes = [ a.den.aspects.role a.den.aspects.named a.q.cutsRole ]; })
        (a: { den.schema.job.includes = [ (module a) ]; })
        (a: { den.schema.job.includes = [ (module a) ]; den.schema.host.includes = [ a.q.env ]; den.schema.env.includes = [ a.q.brings' ]; })
      ]
    );
    expected = [ [ "named" "yes" ] ] ++ lib.genList (_: "refused") 11 ++ [ [ "named" "yes" ] "refused" "refused" "refused" "refused" "refused" "refused" [ "named" "yes" ] [ "no" ] [ "named" "yes" ] ];
  };
  # what lands in a class is known at the end alone, so it is refused by name, whatever is excluded
  askedClass = refused (job ({ den, p, ... }: { den.aspects.named = part "named"; den.schema.host.includes = [ den.aspects.named ]; den.schema.job.includes = [ (p.when ({ host, ... }: host.hasAspect.forClass "nixos" den.aspects.named) (part "yes")) ]; }));
  askedAnyClass = refused (job ({ den, p, q, ... }: {
    den.aspects.named = part "named";
    den.aspects.other = part "other";
    den.policies.cuts' = { host, ... }: [ (p.exclude den.aspects.other) ];
    den.schema.host.includes = [ den.aspects.named q.cuts' ];
    den.schema.job.includes = [ (p.when ({ host, ... }: host.hasAspect.forAnyClass den.aspects.named) (part "yes")) ];
  }));
  # An isolated scope holds what it holds, and its host's system nothing of it: by its list, its record, a function, a policy, a late
  # one, a module, and from a scope below it. What names the host arrives.
  isolated = {
    expr = map (body: let f = flake (a@{ q, p, ... }: {
      imports = [ (body a) ];
      den.schema.job.isolated = true;
      den.schema.host.includes = [ (part "host") (say "host") q.job ];
      den.schema.job.includes = [ q.builds ];
    }); in [ (marksOf f.nixosConfigurations.igloo.config) f.sheets.s ]) [
      (_: { den.schema.job.includes = [ (both "list") ({ job, ... }: both "fn") ]; })
      ({ q, p, ... }: { den.schema.job.includes = [ q.give ]; den.policies.give = _: [ (p.include (both "given")) (p.provide { class = "nixos"; module.marks = [ "module" ]; }) ]; })
      ({ q, p, ... }: { den.schema.job.includes = [ q.late ]; den.policies.late = _: [ (p.include { includes = [ q.give ]; }) ]; den.policies.give = _: [ (p.include (both "given")) ]; })
      ({ q, ... }: { den.schema.job.includes = [ q.step ]; den.schema.step.includes = [ (both "step") q.gives ]; })
      ({ q, p, ... }: { den.schema.job.includes = [ q.up ]; den.policies.up = { host, ... }: [ (p.include.at host (part "up")) (p.provide { receiver = host; class = "nixos"; module.marks = [ "named" ]; }) ]; })
    ];
    expected = [ [ [ "host" ] [ "fn" "list" ] ] [ [ "host" ] [ "given" ] ] [ [ "host" ] [ "given" ] ] [ [ "host" ] [ "step" ] ] [ [ "host" "named" "up" ] [ ] ] ];
  };
  # what decides nothing is refused by name: a name nobody gives, and membership of a scope that is still being read
  whenUnknown = refused (job ({ p, ... }: { den.schema.job.includes = [ (p.when ({ nothere, ... }: true) (part "when")) ]; }));
  whenUnknownHost = refused (host ({ p, ... }: { den.schema.host.includes = [ (p.when ({ nothere, ... }: true) (part "when")) ]; }));
  whenPending = refused (job ({ p, den, ... }: {
    den.aspects.named = part "named";
    den.schema.job.includes = [ (p.when ({ job, ... }: job.hasAspect den.aspects.named) (part "when")) ];
  }));

  # a policy that another policy or a function brings to an opened scope fires there, once, and not where it fired above
  brought = {
    expr = [
      (everywhere ({ p, q, ... }: [ q.chain ]))
      # what a function in it returns arrives once
      (everywhere ({ q, ... }: [ q.calls ]))
      (everywhere ({ q, ... }: [ ({ host, ... }: { includes = [ q.calls ]; }) ]))
      (everywhere ({ q, ... }: [ q.effects ]))
      (job ({ p, q, ... }: { den.schema.job.includes = [ ({ job, ... }: { includes = [ q.gives ]; }) q.again ]; den.policies.again = _: [ (p.include { includes = [ q.gives ]; }) ]; }))
      (job ({ den, q, ... }: { den.aspects.applied = { host, ... }: { includes = [ q.gives ]; }; den.schema.job.includes = [ den.aspects.applied ]; }))
      (job ({ p, q, ... }: { den.schema.job.includes = [ q.gives q.again ]; den.policies.again = _: [ (p.include { includes = [ q.gives ]; }) ]; }))
      (job ({ p, q, ... }: { den.schema.host.includes = [ q.gives ]; den.schema.job.includes = [ q.again ]; den.policies.again = _: [ (p.include { includes = [ q.gives ]; }) ]; }))
      (job ({ p, q, ... }: { den.schema.job.includes = [ q.again q.step ]; den.schema.step.includes = [ q.again' ]; den.policies = lib.genAttrs [ "again" "again'" ] (_: _: [ (p.include { includes = [ q.gives ]; }) ]); }))
      (job ({ p, q, ... }: { den.schema.job = { includes = [ q.again ]; excludes = [ q.gives ]; }; den.policies.again = _: [ (p.include { includes = [ q.gives ]; }) ]; }))
      (job ({ p, q, ... }: { den.schema.job.includes = [ q.ring ]; den.policies = { ring = _: [ (p.include { includes = [ q.back (part "ring") ]; }) ]; back = _: [ (p.include { includes = [ q.ring (part "back") ]; }) ]; }; }))
    ];
    expected = [ (same [ "gives" "link" ]) (same [ "of-igloo" ]) (same [ "of-igloo" ]) (same [ "of-igloo" ]) [ "gives" ] [ "gives" ] [ "gives" ] [ "gives" ] [ "gives" ] [ ] [ "back" "ring" ] ];
  };
  broughtOpens = {
    expr = job ({ p, q, ... }: { den.schema.job.includes = [ q.again ]; den.schema.step.includes = [ (part "step") ]; den.policies.again = _: [ (p.include { includes = [ q.step ]; }) ]; });
    expected = [ "step" ];
  };
  # an exclude that comes late has no effect where it names nothing that stands there, and beside it the policy gives what it gives
  broughtCutsNothing = {
    expr = map (body: everywhere (a@{ q, p, ... }: [ (part "beside") (p.mkPolicy "late" (_: [ (p.include { includes = [ (p.mkPolicy "no" (_: [ (p.exclude (body a)) (p.include (part "with")) ])) ]; }) ])) ])) [
      ({ den, ... }: den.aspects.named)
      ({ q, ... }: q.gives)
    ];
    expected = [ (same [ "beside" "with" ]) (same [ "beside" "with" ]) ];
  };
  # It is said in an unnamed part, so it acts below that part and nowhere else (an exclude acts below its place): what the scope itself
  # lists stays, by a role, a function, a policy, or in a scope below
  broughtCutsSome = {
    expr = map (body: job (a@{ den, q, p, ... }: {
      imports = [ (body a) { den.schema.job.includes = [ (part "beside") ]; } ];
      den.aspects.named = part "named";
      den.aspects.role.includes = [ den.aspects.named ];
      den.aspects.applied = { host, ... }: part "applied";
      den.schema.job.includes = [ q.late ];
      den.policies.late = _: [ (p.include { includes = [ q.no ]; }) ];
      den.policies.no = _: [ (p.exclude den.aspects.named) (p.exclude den.aspects.applied) ];
      den.policies.gives' = _: [ (p.include den.aspects.named) ];
    })) [
      ({ den, ... }: { den.schema.job.includes = [ den.aspects.role ]; })
      ({ den, ... }: { den.schema.job.includes = [ den.aspects.applied ]; })
      ({ q, ... }: { den.schema.job.includes = [ q.gives' ]; })
      ({ den, ... }: { den.schema.job.includes = [ ({ job, ... }: { includes = [ den.aspects.named ]; }) ]; })
      ({ q, den, ... }: { den.schema.job.includes = [ q.step ]; den.schema.step.includes = [ den.aspects.named ]; })
      ({ p, den, ... }: { den.schema.job.includes = [ (p.when no den.aspects.named) ]; })
    ];
    expected = [ [ "beside" "named" ] [ "applied" "beside" ] [ "beside" "named" ] [ "beside" "named" ] [ "beside" "named" ] [ "beside" ] ];
  };
  # a policy that another brings is a registration of the place: what it opens is opened, and what it excludes is excluded where it is said
  broughtCuts = {
    expr = job ({ p, q, ... }: { den.schema.job.includes = [ q.touch q.gives q.again ]; den.policies.again = _: [ (p.include { includes = [ q.cuts ]; }) ]; });
    expected = [ "gives" "touch" ];
  };

  # control: a static aspect that a host and its user both list is read once, at the host
  readOnce = {
    expr = host ({ den, ... }: {
      den.attributes.ink.description = "ink";
      den.schema.host.includes = [ den.batteries.user-aspects ];
      den.aspects.reads.nixos = { ink, ... }: { marks = map (i: "saw-${i}") ink; };
      den.aspects.igloo = { ink = [ "host" ]; includes = [ den.aspects.reads ]; };
      den.aspects.tux = { ink = [ "user" ]; includes = [ den.aspects.reads ]; };
    });
    expected = [ "saw-host" ];
  };
}
