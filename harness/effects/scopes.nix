# One position, one environment: what is cut there gives nothing, what is bound there is seen by all that stands there, and a
# registration fires once, for the scope its header names. A cell gives the marks that reached a host, or a system's packages.
{
  h,
  entry ? import h.root {
    gen.lib.roster = h.r;
    nixpkgs = h.nixpkgsPath;
  },
}:
let
  lib = h.np;
  a = "x86_64-linux";
  b = "aarch64-linux";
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
          legacyPackages = lib.genAttrs [ a b ] (_: { });
        };
      };
      modules = [
        entry.flakeModule
        entry.flakeOutputs.packages
        (
          { den, ... }:
          let
            p = den.lib.policy;
          in
          {
            den.schema.job.isEntity = true;
            den.schema.team.isEntity = true;
            den.policies.job = { host, ... }: [ (p.resolve.to "job" { job.name = "x"; }) ];
            den.policies.team = { host, ... }: [ (p.resolve.to "team" { team.name = "t"; }) ];
            den.policies.below = { team, ... }: [ (p.resolve.to "job" { job.name = "x"; }) ];
            den.policies.relay = { host, ... }: [ (p.resolve.to "relay" { inherit host; }) ];
            den.policies.first = { job, ... }: [ (mark p "first") ];
            den.policies.second = { job, ... }: [ (p.exclude den.policies.first) (mark p "second") ];
            den.policies.third = { job, ... }: [ (p.exclude den.policies.second) (mark p "third") ];
            den.policies.needs = { ready, ... }: [ (mark p "needs-${ready}") ];
            den.policies.binds = { host, ... }: [ (p.resolve { ready = "yes"; }) ];
            den.policies.touch = { host, ... }: [ (mark p "touch") ];
            den.policies.no = { host, ... }: [ (p.resolve { ready = "no"; }) ];
            den.policies.stop = lib.mkDefault ({ host, ... }: [ (p.exclude den.policies.touch) (mark p "stop") ]);
            den.policies.next = lib.mkDefault ({ host, ... }: [ (p.resolve.to "middle" { inherit host; }) ]);
          }
        )
        ({ den, ... }: body { inherit den; q = den.policies; p = den.lib.policy; })
      ];
    }).config.flake;
  mark = p: s: p.include (part s);
  part = s: { nixos.marks = [ s ]; };
  gives = p: host: s: p.provide { receiver = host; class = "nixos"; module.marks = [ s ]; };
  hosts = names: body: map (n: lib.sort lib.lessThan ((flake (args: {
    imports = [ (body args) ];
    den.hosts.${a} = lib.genAttrs names (_: { });
  })).nixosConfigurations.${n}.config.marks or [ ])) names;
  host = body: builtins.head (hosts [ "igloo" ] body);
  opens = kinds: { host, ... }: map (kind: (import (h.root + "/core/policy-api.nix") { inherit lib; }).policy.resolve.to kind { inherit host; }) kinds;
  elsewhere = (lib.evalModules {
    specialArgs.inputs = { den = entry; self = { }; nixpkgs = { inherit lib; outPath = h.nixpkgsPath; legacyPackages = lib.genAttrs [ a b ] (_: { }); }; };
    modules = [ entry.flakeModule ({ den, ... }: {
      den.aspects.worker.policies.echo = { host, ... }: [ (mark den.lib.policy "there") ];
      den.aspects.worker.policies.later = { job, ... }: [ (mark den.lib.policy "there") ];
      den.aspects.worker.policies.user = { user, host, ... }: [ (gives den.lib.policy host "there") ];
    }) ({ den, ... }: { options.found = lib.mkOption { default = den.aspects.worker.policies; }; }) ];
  }).config.found;
  ring = { rings ? [ "alpha" ], at ? null, more ? (_: { }) }: host (args@{ q, p, ... }: {
    imports = [ (more args) ] ++ map (kind: { den.schema.${kind}.includes = [ q.red q.blue ]; }) rings
      ++ lib.optional (at != null) { den.schema.${at}.includes = [ q.job ]; den.schema.job.includes = [ q.first ]; };
    den.aspects.igloo.includes = [ q.open ];
    den.policies.open = opens (rings ++ [ "free" "spare" ]);
    den.schema.free.includes = [ q.red ];
    den.schema.spare.includes = [ q.blue ];
    den.policies.red = { host, ... }: [ (p.exclude q.blue) (mark p "red") ];
    den.policies.blue = { host, ... }: [ (p.exclude q.red) (mark p "blue") ];
  });
  packages = body: (flake (args: {
    imports = [ (body args) ];
    den.systems = [ a b ];
  })).packages or { };
  refused = expr: {
    inherit expr;
    expectedError.type = "ThrownError";
  };
in
{
  cut = {
    expr = map (includes: host ({ q, ... }: {
      den.aspects.igloo.includes = [ q.job ];
      den.schema.job.includes = includes q;
    })) [
      (q: [ q.first ])
      (q: [ q.first q.second ])
      (q: [ q.first q.second q.third ])
      (q: [ q.third q.second q.first ])
    ];
    expected = [ [ "first" ] [ "second" ] [ "first" "third" ] [ "first" "third" ] ];
  };
  # a long chain, each cutting the one before, in either order; and one where each waits for the one before, and all cut the first
  cutLong = {
    expr = let
      is = lib.range 1 12;
      n = i: "c${toString i}";
      chain = order: host ({ q, p, ... }: {
        den.aspects.igloo.includes = [ q.job ];
        den.schema.job.includes = map (i: q.${n i}) (order is);
        den.policies = lib.genAttrs' is (i: lib.nameValuePair (n i) ({ job, ... }: [ (mark p (n i)) ] ++ lib.optional (i > 1) (p.exclude q.${n (i - 1)})));
      });
    in [
      (chain lib.id)
      (chain lib.reverseList)
      (host ({ q, p, ... }: {
        den.aspects.igloo.includes = [ q.job ];
        den.schema.job.includes = [ q.first ] ++ map (i: q.${n i}) is;
        den.policies = lib.genAttrs' is (i: lib.nameValuePair (n i) (lib.setFunctionArgs (_: [ (p.resolve { ${"r${toString i}"} = "v"; }) (p.exclude q.first) ] ++ lib.optional (i == 12) (mark p "last"))
          ({ job = false; } // lib.optionalAttrs (i > 1) { ${"r${toString (i - 1)}"} = false; })));
      }))
    ];
    expected = let even = lib.sort lib.lessThan (map (i: "c${toString i}") [ 2 4 6 8 10 12 ]); in [ even even [ "last" ] ];
  };
  cutDeep = {
    expr = host ({ q, ... }: {
      den.aspects.igloo.includes = [ q.team ];
      den.schema.team.includes = [ q.below ];
      den.schema.job.includes = [ q.first q.second q.third ];
    });
    expected = [ "first" "third" ];
  };
  cutSibling = {
    expr = host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.two ];
      den.schema.job.includes = [ q.named q.one ];
      den.policies.two = { host, ... }: map (name: p.resolve.to "job" { job = { inherit name; }; }) [ "x" "y" ];
      den.policies.named = { job, ... }: [ (mark p job.name) ];
      den.policies.one = { job, ... }: lib.optional (job.name == "x") (p.exclude q.named);
    });
    expected = [ "y" ];
  };
  # a registration of the host that waits for the job is cut there, and what a cut policy binds wakes nobody
  cutWaiting = {
    expr = host ({ q, ... }: {
      den.aspects.igloo.includes = [ q.job q.first q.touch ];
      den.schema.job.includes = [ q.second ];
    });
    expected = [ "second" "touch" ];
  };
  cutBinding = {
    expr = host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.job ];
      den.schema.job.includes = [ q.gives q.trap q.stop ];
      den.policies.gives = { job, ... }: [ (p.resolve { ready = "no"; }) ];
      den.policies.trap = { ready, ... }: throw "a body nobody woke";
      den.policies.stop = { job, ... }: [ (p.exclude q.gives) (mark p "stop") ];
    });
    expected = [ "stop" ];
  };
  # one that a binding wakes can cut what fired before it, on the host itself too
  cutWoken = {
    expr = host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.binds q.touch q.late ];
      den.policies.late = { ready, ... }: [ (p.exclude q.touch) (mark p "late") ];
    });
    expected = [ "late" ];
  };
  cutSelf = refused (host ({ q, p, ... }: {
    den.aspects.igloo.includes = [ q.job ];
    den.schema.job.includes = [ q.gives q.late ];
    den.policies.gives = { job, ... }: [ (p.resolve { ready = "yes"; }) ];
    den.policies.late = { ready, ... }: [ (p.exclude q.gives) ];
  }));
  cutAspect = {
    expr = host ({ q, p, den, ... }: {
      den.aspects.igloo.includes = [ q.job ];
      den.aspects.plain = { includes = [ q.first ]; } // part "plain";
      den.aspects.asks = { job, ... }: part "asks-${job.name}";
      den.schema.job.includes = [ den.aspects.plain den.aspects.asks q.stop (part "kept") ];
      den.policies.stop = { job, ... }: [ (p.exclude den.aspects.plain) (p.exclude den.aspects.asks) ];
    });
    expected = [ "kept" ];
  };

  peer = {
    expr = map (body: host body) [
      ({ q, ... }: { den.aspects.igloo.includes = [ q.relay q.needs q.binds ]; })
      ({ q, ... }: { den.aspects.igloo.includes = [ q.relay q.needs ]; den.schema.relay.includes = [ q.binds ]; })
      ({ q, ... }: { den.aspects.igloo.includes = [ q.relay q.binds ]; den.schema.relay.includes = [ q.needs ]; })
      ({ q, ... }: { den.aspects.igloo.includes = [ q.relay q.needs ]; den.schema.relay.includes = [ q.touch ]; })
    ];
    expected = [ [ "needs-yes" ] [ "needs-yes" ] [ "needs-yes" ] [ "touch" ] ];
  };
  # a further kind's exclude holds for what that kind brings
  peerCut = {
    expr = map (includes: host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.relay ] ++ includes q;
      den.schema.relay.includes = [ q.other q.stop ];
      den.policies.other = { host, ... }: [ (mark p "other") ];
      den.policies.stop = { host, ... }: [ (p.exclude q.other) (p.exclude q.touch) (mark p "stop") ];
    })) [ (_: [ ]) (q: [ q.touch ]) ];
    expected = [ [ "stop" ] [ "stop" "touch" ] ];
  };
  # listed twice, it goes with its last listing, whatever the kinds are called; so do an aspect's two ways in and a scope's two makers
  twoSupports = {
    expr = lib.concatMap (first: map (stops: host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.open ];
      den.policies.open = { host, ... }: map (kind: p.resolve.to kind { inherit host; }) [ first "middle" ];
      den.schema.${first}.includes = [ q.touch ] ++ lib.optional (stops > 0) q.stop;
      den.schema.middle.includes = [ q.touch ] ++ lib.optional (stops > 1) q.stop;
      den.policies.stop = { host, ... }: [ (p.exclude q.touch) (mark p "stop") ];
    })) [ 0 1 2 ]) [ "alpha" "zulu" ];
    expected = lib.concatLists (lib.genList (_: [ [ "touch" ] [ "stop" "touch" ] [ "stop" ] ]) 2);
  };
  twoWays = {
    expr = map (stops: host ({ q, p, den, ... }: {
      den.aspects.igloo.includes = [ q.job ];
      den.aspects.left.includes = [ q.first ];
      den.aspects.right.includes = [ q.first ];
      den.schema.job.includes = [ den.aspects.left den.aspects.right q.stop ];
      den.policies.stop = { job, ... }: map (n: p.exclude den.aspects.${n}) stops;
    })) [ [ ] [ "left" ] [ "right" ] [ "left" "right" ] ];
    expected = [ [ "first" ] [ "first" ] [ "first" ] [ ] ];
  };
  # on the host itself: listed by two aspects, by one below another, and waiting for a scope that excludes one of them
  waysOnHost = {
    expr = map (body: host body) (map (stops: { q, p, den, ... }: {
      den.aspects.igloo.includes = [ den.aspects.left den.aspects.right q.drop ];
      den.aspects.left.includes = [ den.aspects.mid ];
      den.aspects.mid.includes = [ q.touch ];
      den.aspects.right.includes = [ q.touch ];
      den.policies.drop = { host, ... }: map (n: p.exclude den.aspects.${n}) stops;
    }) [ [ ] [ "left" ] [ "right" ] [ "mid" ] [ "left" "right" ] ]
    ++ [ ({ q, p, den, ... }: {
      den.aspects.igloo.includes = [ den.aspects.left den.aspects.right q.job ];
      den.aspects.left.includes = [ q.first ];
      den.aspects.right.includes = [ q.first ];
      den.schema.job.includes = [ q.drop ];
      den.policies.drop = { job, ... }: [ (p.exclude den.aspects.left) ];
    }) ]);
    expected = [ [ "touch" ] [ "touch" ] [ "touch" ] [ "touch" ] [ ] [ "first" ] ];
  };
  twoMakers = {
    expr = map (last: host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.open ];
      den.policies.open = { host, ... }: map (kind: p.resolve.to kind { inherit host; }) [ "alpha" "zulu" ];
      den.schema.alpha.includes = [ q.job q.stop ];
      den.schema.zulu.includes = [ q.again ] ++ lib.optional last q.stop;
      den.schema.job.includes = [ q.first ];
      den.policies.again = { host, ... }: [ (p.resolve.to "job" { job.name = "x"; }) ];
      den.policies.stop = { host, ... }: [ (p.exclude q.first) ];
    })) [ false true ];
    expected = [ [ "first" ] [ ] ];
  };
  # what a kind is called decides nothing: a listing that comes a round later, a reader cut at one of two kinds, a name bound by both
  naming = {
    expr = map (first: map host [
      ({ q, ... }: {
        den.aspects.igloo.includes = [ q.open ];
        den.policies.open = opens [ first "bridge" ];
        den.schema.${first}.includes = [ q.touch q.stop ];
        den.schema.bridge.includes = [ q.next ];
        den.schema.middle.includes = [ q.touch ];
      })
      ({ q, p, ... }: {
        den.aspects.igloo.includes = [ q.open ];
        den.policies.open = opens [ first "middle" ];
        den.schema.${first}.includes = [ q.needs q.binds q.deaf ];
        den.schema.middle.includes = [ q.needs ];
        den.policies.deaf = { host, ... }: [ (p.exclude q.needs) ];
      })
      ({ q, p, ... }: {
        den.aspects.igloo.includes = [ q.open q.needs ];
        den.policies.open = opens [ first "middle" ];
        den.schema.${first}.includes = [ q.binds ];
        den.schema.middle.includes = [ q.also ];
        den.policies.also = { host, ... }: [ (p.resolve { ready = "yes"; }) ];
      })
      ({ q, p, ... }: {
        den.aspects.igloo.includes = [ q.open q.deaf ];
        den.policies.open = opens [ first "middle" ];
        den.schema.${first}.includes = [ q.binds ];
        den.schema.middle.includes = [ q.no ];
        den.policies.deaf = { ready, ... }: [ (mark p "unread") ];
      })
    ]) [ "alpha" "zulu" ];
    expected = lib.genList (_: [ [ "stop" "touch" ] [ "needs-yes" ] [ "needs-yes" ] [ "unread" ] ]) 2;
  };
  # two values for one name are refused where it is read, also when the second comes after the reader fired
  namingRefused = {
    expr = lib.concatMap (first: map (late: (builtins.tryEval (host ({ q, ... }: {
      den.aspects.igloo.includes = [ q.open q.needs ];
      den.policies.open = opens [ first (if late then "bridge" else "middle") ];
      den.schema.bridge.includes = [ q.next ];
      den.schema.${first}.includes = [ q.binds ];
      den.schema.middle.includes = [ q.no ];
    }))).success) [ false true ]) [ "alpha" "zulu" ];
    expected = lib.genList (_: false) 4;
  };
  # two policies at one address, written in two places: side by side both stand, of two depths the nearer, and that one cut the other
  copies = {
    expr = lib.concatMap (first: map (body: host (args@{ den, q, p, ... }: {
      imports = [ (body first args) ];
      den.aspects.worker.policies.echo = { host, ... }: [ (mark p "here") ];
      den.aspects.worker.policies.later = { job, ... }: [ (mark p "here") ];
    })) [
      (first: { den, q, ... }: {
        den.aspects.igloo.includes = [ q.open ];
        den.policies.open = opens [ first "middle" ];
        den.schema.${first}.includes = [ den.aspects.worker.policies.echo ];
        den.schema.middle.includes = [ elsewhere.echo ];
      })
      (_: { den, q, ... }: { den.aspects.igloo.includes = [ q.job den.aspects.worker.policies.later ]; den.schema.job.includes = [ elsewhere.later ]; })
      (_: { den, q, p, ... }: {
        den.aspects.igloo.includes = [ q.job den.aspects.worker.policies.later ];
        den.schema.job.includes = [ elsewhere.later q.deaf ];
        den.policies.deaf = { job, ... }: [ (p.exclude elsewhere.later) ];
      })
    ]) [ "alpha" "zulu" ];
    expected = lib.concatLists (lib.genList (_: [ [ "here" "there" ] [ "there" ] [ "here" ] ]) 2);
  };
  # and at a host, where the farther stands at its system or at the flake; at a user, where it stands at the host
  copiesAbove = {
    expr = map (body: host (args@{ den, p, ... }: {
      imports = [ (body args) ];
      den.hosts.${a}.igloo.users.tux.classes = [ "user" ];
      den.aspects.worker.policies.echo = { host, ... }: [ (mark p "here") ];
      den.aspects.near.policies.echo = { host, ... }: [ (mark p "here") ];
      den.aspects.worker.policies.user = { user, host, ... }: [ (gives p host "here") ];
    })) [
      ({ den, ... }: { den.schema.flake-system.includes = [ elsewhere.echo ]; den.aspects.igloo.includes = [ den.aspects.near.policies.echo ]; })
      ({ den, ... }: { den.schema.flake.includes = [ elsewhere.echo ]; den.aspects.igloo.includes = [ den.aspects.worker.policies.echo ]; })
      ({ den, ... }: { den.schema.host.includes = [ elsewhere.echo ]; den.aspects.igloo.includes = [ den.aspects.worker.policies.echo ]; })
      ({ den, ... }: { den.aspects.igloo.includes = [ elsewhere.user ]; den.aspects.tux.includes = [ den.aspects.worker.policies.user ]; })
      ({ den, q, p, ... }: {
        den.aspects.igloo.includes = [ elsewhere.user ];
        den.aspects.tux.includes = [ den.aspects.worker.policies.user q.drop ];
        den.policies.drop = { user, ... }: [ (p.exclude den.aspects.worker.policies.user) ];
      })
    ];
    expected = [ [ "here" "there" ] [ "here" ] [ "here" "there" ] [ "here" ] [ "there" ] ];
  };
  # one of two is sure somewhere, the other nowhere: both are named
  halfDecided = {
    expr = host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.open ];
      den.policies.open = opens [ "alpha" "middle" ];
      den.schema.alpha.includes = [ q.red q.blue q.green ];
      den.schema.middle.includes = [ q.red q.blue ];
      den.policies.red = { host, ... }: [ (p.exclude q.blue) ];
      den.policies.blue = { host, ... }: [ (p.exclude q.red) ];
      den.policies.green = { host, ... }: [ (p.exclude q.blue) ];
    });
    expectedError.type = "ThrownError";
    expectedError.msg = "self-dependent policy cut at igloo through red, blue$";
  };
  # a ring of excludes at some kinds, and each of the ring once more where nothing cuts it: all fire, and who made a scope at the ring
  # has no part in it, whatever is surely excluded there beside. What only the ring may cut is refused, with the ring's names.
  ringRoutes = {
    expr = map (args: ring args) [
      { }
      { rings = [ "alpha" "middle" "zulu" ]; }
      { rings = [ "alpha" "middle" "zulu" ]; at = "middle"; }
      { rings = [ "alpha" "middle" ]; at = "alpha"; more = { q, p, den, ... }: {
        den.schema.alpha.includes = [ q.stop den.policies.dropPlain q.touch ];
        den.schema.free.includes = [ den.policies.dropPlain ];
        den.schema.job.includes = [ q.touch ];
        den.aspects.plain = part "plain";
        den.policies.dropPlain = { host, ... }: [ (p.exclude den.aspects.plain) ];
      }; }
      # excluded for certain where one of the ring stands for certain, and not where it may stand: not what it brings, so no matter
      { more = { q, p, den, ... }: {
        den.schema.free.includes = [ den.policies.dropPlain ];
        den.aspects.plain = part "plain";
        den.policies.dropPlain = { host, ... }: [ (p.exclude den.aspects.plain) ];
      }; }
    ];
    expected = [ [ "blue" "red" ] [ "blue" "red" ] [ "blue" "first" "red" ] [ "blue" "first" "red" "stop" ] [ "blue" "red" ] ];
  };
  ringBelow = {
    expr = ring { at = "alpha"; more = { q, ... }: { den.schema.job.includes = [ q.red ]; }; };
    expectedError.type = "ThrownError";
    expectedError.msg = "self-dependent policy cut at igloo through red, blue$";
  };
  ringBrings = {
    expr = ring { more = { q, p, den, ... }: {
      den.schema.free.includes = [ den.policies.dropPlain ];
      den.aspects.plain = part "plain";
      den.policies.dropPlain = { host, ... }: [ (p.exclude den.aspects.plain) ];
      den.policies.red = lib.mkForce ({ host, ... }: [ (p.exclude q.blue) (p.include den.aspects.plain) ]);
    }; };
    expectedError.type = "ThrownError";
    expectedError.msg = "self-dependent policy cut at igloo through red, blue$";
  };
  siblingHost = {
    expr = hosts [ "igloo" "other" ] ({ q, ... }: {
      den.aspects.igloo.includes = [ q.relay q.needs ];
      den.aspects.other.includes = [ q.needs q.touch ];
      den.schema.relay.includes = [ q.binds ];
    });
    expected = [ [ "needs-yes" ] [ "touch" ] ];
  };

  # what the flake or a system binds or excludes holds for its hosts, and in its own system alone
  above = {
    expr = map (kind: host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.needs q.touch ];
      den.schema.${kind}.includes = [ q.gives q.stop ];
      den.policies.gives = { ... }: [ (p.resolve { ready = kind; }) ];
      den.policies.stop = _: [ (p.exclude q.touch) ];
    })) [ "flake" "flake-system" ];
    expected = [ [ "needs-flake" ] [ "needs-flake-system" ] ];
  };
  aboveWaiting = {
    expr = packages ({ q, p, ... }: {
      den.schema.flake.includes = [ q.mark q.gone q.stop ];
      den.policies.mark = { system, ... }: [ (p.include { packages.mark = [ system ]; }) ];
      den.policies.gone = { system, ... }: [ (p.include { packages.gone = [ system ]; }) ];
      den.policies.stop = _: [ (p.exclude q.gone) ];
    });
    expected = { ${a}.mark = [ a ]; ${b}.mark = [ b ]; };
  };

  # an aspect may ask for what its scope holds
  asks = {
    expr = packages ({ q, p, den, ... }: {
      den.schema.flake-system.includes = [ q.gives den.aspects.asks ];
      den.policies.gives = { system, ... }: [ (p.resolve { gift = "of-${system}"; }) ];
      den.aspects.asks = { system, gift, ... }: { packages.mark = [ system gift ]; };
    });
    expected = { ${a}.mark = [ a "of-${a}" ]; ${b}.mark = [ b "of-${b}" ]; };
  };
  asksCreated = {
    expr = host ({ q, p, den, ... }: {
      den.aspects.igloo.includes = [ q.job den.aspects.sys ];
      den.aspects.sys = { host, system, ... }: part "${host.name}-${system}";
      den.aspects.asks = { job, ready, ... }: part "${job.name}-${ready}";
      den.schema.job.includes = [ q.gives den.aspects.asks ];
      den.policies.gives = { job, ... }: [ (p.resolve { ready = "yes"; }) ];
    });
    expected = [ "igloo-${a}" "x-yes" ];
  };
  # a name that one system gives and another lacks: the function is not for the other, and nothing of it is listed there. A name
  # nobody gives is refused, by who reads that system; the hosts are listed and built.
  asksOneSystem = {
    expr = lib.concatMap (created: map (given: let
      out = flake ({ q, p, den, ... }: {
        den.systems = [ a b ];
        den.hosts = { ${a}.igloo = { }; ${b}.north = { }; };
        den.aspects.igloo = part "igloo";
        den.schema.flake-system.includes = if created then [ q.scope ] else [ q.gives den.aspects.asks ];
        den.policies.scope = { system, ... }: [ (p.resolve.to "team" { team.name = "t"; }) ];
        den.schema.team.includes = [ q.gives den.aspects.asks ];
        den.policies.gives = { system, ... }: lib.optional (given && system == a) (p.resolve { gift = throw "a value nobody read"; });
        den.aspects.asks = { gift, ... }: { packages.mark = [ "asked" ]; };
      });
    in [
      (lib.mapAttrs (_: p: let r = builtins.tryEval (builtins.deepSeq p.mark p.mark); in if r.success then r.value else "refused") out.packages)
      (builtins.attrNames out.nixosConfigurations)
      out.nixosConfigurations.igloo.config.marks
    ]) [ true false ]) [ false true ];
    expected = lib.concatLists (lib.genList (_: [
      [ { ${a} = [ "asked" ]; } [ "igloo" "north" ] [ "igloo" ] ]
      [ { ${a} = "refused"; ${b} = "refused"; } [ "igloo" "north" ] [ "igloo" ] ]
    ]) 2);
  };
  # a function that asks for a name nobody gives there is not for that scope, as in Den, and nobody is given one unread
  asksAbsent = {
    expr = host ({ q, den, ... }: {
      den.aspects.igloo.includes = [ q.job ];
      den.aspects.asks = { nowhere, ... }: part "never";
      den.schema.job.includes = [ den.aspects.asks ];
    });
    expected = [ ];
  };
  asksUnread = {
    expr = host ({ q, p, den, ... }: {
      den.aspects.igloo.includes = [ q.job ];
      den.aspects.asks = { ready, ... }: part "asked";
      den.schema.job.includes = [ q.gives den.aspects.asks ];
      den.policies.gives = { job, ... }: [ (p.resolve { ready = throw "a value nobody read"; }) ];
    });
    expected = [ "asked" ];
  };
  # a question about one host holds that host and its own: a home beside it, bound to it or not, is not part of the answer
  rootedQuestion = {
    expr = map (homes: hosts [ "igloo" "other" ] ({ den, ... }: {
      den.homes.${a} = homes;
      den.aspects.flag = part "flag";
      den.aspects.igloo.includes = [ den.aspects.flag ];
      den.aspects.other.nixos.marks = map (n: lib.boolToString (den.hosts.${a}.${n}.hasAspect den.aspects.flag)) [ "igloo" "other" ];
    })) [ { } { tux = { }; } { "ann@igloo" = { }; } ];
    expected = lib.genList (_: [ [ "flag" ] [ "false" "true" ] ]) 3;
  };
  # a scope a policy created below a system gives the system's outputs
  createdBelowSystem = {
    expr = packages ({ q, p, ... }: {
      den.schema.flake-system.includes = [ q.scope ];
      den.policies.scope = { system, ... }: [ (p.resolve.to "team" { team.name = "t"; }) ];
      den.schema.team.includes = [ q.next ];
      den.policies.next = { team, ... }: [ (p.resolve.to "job" { job.name = "x"; }) ];
      den.schema.job.includes = [ ({ job, system, ... }: { packages.mark = [ job.name system ]; }) ];
    });
    expected = { ${a}.mark = [ "x" a ]; ${b}.mark = [ "x" b ]; };
  };
  # a function in what a policy includes gets the names its header asks for, and no other the scope holds
  headers = {
    expr = map (fn: host ({ q, p, ... }: {
      den.aspects.igloo.includes = [ q.job q.whole ];
      den.schema.job.includes = [ q.nested ];
      den.policies.whole = { host, ... }: [ (p.include { includes = [ fn ]; }) ];
      den.policies.nested = { job, ... }: [ (p.include { includes = [ ({ job }: part "in-${job.name}") ]; }) ];
    })) [
      ({ host }: part host.name)
      ({ system }: part system)
      ({ host, never ? "no" }: part "${host.name}-${never}")
      (args@{ host, ... }: part (builtins.concatStringsSep "+" (builtins.attrNames args)))
    ];
    expected = [ [ "igloo" "in-x" ] [ "in-x" a ] [ "igloo-no" "in-x" ] [ "host" "in-x" ] ];
  };
  # what a policy has built stands beside whatever else it returns, and says nothing of a scope itself
  built = {
    expr = map (more: let
      out = flake ({ den, q, p, ... }: {
        den.classes.sheet.description = "a sheet";
        den.hosts.${a}.igloo = { };
        den.aspects.igloo = { includes = [ q.sheet ]; sheet.marks = [ "own" ]; };
        den.policies.sheet = { host, ... }: [ (p.instantiate {
          name = "s"; class = "sheet"; intoAttr = [ "sheets" "s" ];
          instantiate = { modules, ... }: (lib.evalModules { modules = modules ++ [ open ]; }).config.marks;
        }) ] ++ more { inherit p host; };
      });
    in [ out.sheets.s (out.nixosConfigurations.igloo.config.marks or [ ]) ]) [
      (_: [ ])
      ({ p, ... }: [ (mark p "beside") ])
      ({ p, ... }: [ (p.resolve { ready = "r"; }) ])
      ({ p, ... }: [ (p.resolve.to "job" { job.name = "x"; }) (mark p "beside") ])
    ];
    expected = [ [ [ "own" ] [ ] ] [ [ "own" ] [ "beside" ] ] [ [ "own" ] [ ] ] [ [ "own" ] [ "beside" ] ] ];
  };
}
