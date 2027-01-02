# One position, one pool. A scope a policy opened holds what is said there, applies the pipes that stand there once, and is what its
# own content reads; what goes up, across or down goes from there. A cell gives what each reader saw, as <reader>:<value>.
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
  # hosts igloo and north, one user on each; a reader and a value at each of them, at jobs a and b and at a team
  fleet =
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
            imports = [ (body { inherit den p q; inherit (p) pipe; from = p.pipe.from "q"; }) ];
            den.schema.job.isEntity = true;
            den.schema.team.isEntity = true;
            den.schema.sub.isEntity = true;
            den.attributes = lib.genAttrs [ "q" "r" ] (n: { description = n; });
            den.hosts.${x} = lib.genAttrs [ "igloo" "north" ] (_: { users.tux = { }; });
            den.schema.host.includes = [ den.batteries.user-aspects ];
            den.aspects.igloo = says "h" // reads "H";
            den.aspects.north = says "n" // reads "N";
            den.aspects.tux = says "u" // reads "U";
            den.aspects.job = { job, ... }: says "j-${job.name}" // reads "J-${job.name}";
            den.aspects.team = says "t" // reads "T";
            den.policies.jobs = { host, ... }: map (n: p.resolve.to "job" { job.name = n; }) [ "a" "b" ];
            den.policies.team = { host, ... }: [ (p.resolve.to "team" { team.name = "t"; }) ];
            den.policies.below = { team, ... }: [ (p.resolve.to "job" { job.name = "a"; }) ];
          }
        )
      ];
    }).config.flake.nixosConfigurations;
  says = v: { q = [ v ]; };
  reads = tag: { nixos = { q, ... }: { marks = map (v: "${tag}:${v}") q; }; };
  marks = c: lib.sort lib.lessThan (c.config.marks or [ ]);
  igloo = body: marks (fleet body).igloo;
  # the stages of each pipe, by the kind whose policy says it
  pipes = at: { q, from, pipe, ... }: {
    imports = map (kind: {
      den.schema.${kind}.includes = [ q."pipe-${kind}" ];
      den.policies."pipe-${kind}" = lib.setFunctionArgs (_: map from (at.${kind} pipe)) { ${kind} = false; };
    }) (builtins.attrNames at);
  };
  jobs = at: { den, q, ... }@a: { imports = [ (pipes at a) ]; den.aspects.igloo.includes = [ q.jobs ]; den.schema.job.includes = [ den.aspects.job ]; };
  deep = at: { den, q, ... }@a: { imports = [ (pipes at a) ]; den.aspects.igloo.includes = [ q.team ]; den.schema.team.includes = [ q.below den.aspects.team ]; den.schema.job.includes = [ den.aspects.job ]; };
  add = s: pipe: pipe.transform (v: "${v}${s}");
  any = kind: lib.setFunctionArgs (_: true) { ${kind} = false; };
  rest = [ "H:h" "U:u" ];
  own = [ "J-a:j-a" "J-b:j-b" ];
  sorted = lib.sort lib.lessThan;
in
{
  # each reader hears its own scope and nobody else's, whatever its host has a pipe on
  own = {
    expr = map (at: igloo (jobs at)) [ { } { job = pipe: [ [ (add "!" pipe) ] [ (add "?" pipe) ] ]; } { host = pipe: [ [ (add "+" pipe) ] ]; } ];
    expected = [
      (sorted (rest ++ own))
      (sorted (rest ++ [ "J-a:j-a!" "J-a:j-a?" "J-b:j-b!" "J-b:j-b?" ]))
      (sorted ([ "H:h+" "U:u" ] ++ own))
    ];
  };
  # up, one step for each pipe that sends it, once for each that said it
  up = {
    expr = [
      (igloo (jobs { job = pipe: [ [ pipe.expose ] [ (pipe.filter (v: v == "j-a")) pipe.expose ] ]; }))
      (igloo (deep { job = pipe: [ [ pipe.expose ] ]; }))
      (igloo (deep { job = pipe: [ [ (add "1" pipe) pipe.expose ] ]; team = pipe: [ [ (add "2" pipe) pipe.expose ] ]; host = pipe: [ [ (add "3" pipe) ] ]; }))
      (igloo (a@{ q, p, from, pipe, ... }: {
        imports = [ (deep { job = pipe: [ [ pipe.expose ] ]; team = pipe: [ [ pipe.expose ] ]; } a) ];
        den.schema.job.includes = [ q.sub ];
        den.policies.sub = { job, ... }: [ (p.resolve.to "sub" { sub.name = "s"; }) ];
        den.schema.sub.includes = [ (says "s") q.send ];
        den.policies.send = { sub, ... }: [ (from [ pipe.expose ]) ];
      }))
    ];
    expected = [
      (sorted (rest ++ own ++ [ "H:j-a" "H:j-b" ]))
      (sorted (rest ++ [ "J-a:j-a" "T:j-a" "T:t" ]))
      (sorted [ "H:h3" "H:j-a123" "H:t23" "J-a:j-a" "T:j-a1" "T:t" "U:u" ])
      (sorted (rest ++ [ "H:j-a" "H:s" "H:t" "J-a:j-a" "J-a:s" "T:j-a" "T:s" "T:t" ]))
    ];
  };
  # across and down: raw values, with the sender's stages only where it pushes
  across = {
    expr = [
      (igloo (jobs { job = pipe: [ [ (pipe.collect (any "job")) ] ]; }))
      (igloo (jobs { job = pipe: [ [ (pipe.collectAll (any "host")) (pipe.collect (any "user")) ] ]; }))
      (igloo (jobs { job = pipe: [ [ (add "!" pipe) (pipe.broadcast (any "job")) ] ]; }))
      (igloo (jobs { host = pipe: [ [ (pipe.collectAll (any "job")) ] ]; user = pipe: [ [ (pipe.broadcast (any "job")) ] ]; }))
      (marks (fleet (jobs { job = pipe: [ [ (pipe.broadcast (any "host")) ] ]; })).north)
    ];
    expected = [
      (sorted (rest ++ own ++ [ "J-a:j-b" "J-b:j-a" ]))
      (sorted (rest ++ own ++ lib.concatMap (j: map (v: "J-${j}:${v}") [ "h" "n" "u" ]) [ "a" "b" ]))
      (sorted (rest ++ [ "J-a:j-a!" "J-a:j-b!" "J-b:j-a!" "J-b:j-b!" ]))
      (sorted ([ "H:h" "H:j-a" "H:j-b" "U:u" ] ++ own ++ [ "J-a:u" "J-a:u" "J-b:u" "J-b:u" ]))
      [ "N:j-a" "N:j-b" "N:n" "U:u" ]
    ];
  };
  # who said it, through every step
  source = {
    expr = igloo (deep { job = pipe: [ [ pipe.expose ] ]; team = pipe: [ [ pipe.expose ] ]; host = pipe: [ [ pipe.withProvenance (pipe.transform (v: "${v.value}@${v.source.job.name or (v.source.team.name or v.source.host.name)}")) ] ]; });
    expected = [ "H:h@igloo" "H:j-a@a" "H:t@t" "J-a:j-a" "T:j-a" "T:t" "U:u" ];
  };
  # a pipe is a registration: it goes with its policy, and what it would send with its aspect
  cut = {
    expr =
      let
        sends = { q, from, pipe, ... }: { den.schema.job.includes = [ q.send ]; den.policies.send = { job, ... }: [ (from [ (add "!" pipe) pipe.expose ]) ]; };
      in
      map (more: igloo (a: { imports = [ (jobs { } a) (sends a) (more a) ]; })) [
        (_: { })
        ({ q, p, ... }: { den.schema.job.includes = [ q.no ]; den.policies.no = { job, ... }: lib.optional (job.name == "b") (p.exclude q.send); })
        ({ q, p, ... }: { den.aspects.igloo.includes = [ q.no ]; den.policies.no = { host, ... }: [ (p.exclude q.send) ]; })
        ({ den, q, p, ... }: { den.schema.job.includes = [ q.no ]; den.policies.no = { job, ... }: lib.optional (job.name == "b") (p.exclude den.aspects.job); })
        ({ q, p, ... }: { den.aspects.igloo.includes = [ q.no ]; den.policies.no = { host, ... }: [ (p.exclude q.jobs) ]; })
        # listed by the host as well, and by two aspects: it stands once
        ({ den, q, p, ... }: { den.aspects.igloo.includes = [ q.send ]; den.schema.job.includes = [ den.aspects.lists ]; den.aspects.lists.includes = [ q.send ]; })
      ];
    expected = [
      (sorted (rest ++ own ++ [ "H:j-a!" "H:j-b!" ]))
      (sorted (rest ++ own ++ [ "H:j-a!" ]))
      (sorted (rest ++ own))
      (sorted (rest ++ [ "H:j-a!" "J-a:j-a" ]))
      rest
      (sorted (rest ++ own ++ [ "H:j-a!" "H:j-b!" ]))
    ];
  };
  # who says nothing hears the nearest scope above that has a pipe on it; a value that asks for an attribute hears what a module hears
  silent = {
    expr = [
      (igloo (a@{ q, ... }: { imports = [ (pipes { host = pipe: [ [ (add "+" pipe) ] ]; } a) ]; den.aspects.igloo.includes = [ q.team ]; den.schema.team.includes = [ (reads "T") ]; den.aspects.tux = lib.mkForce (reads "U"); }))
      (igloo (a: { imports = [ (pipes { host = pipe: [ [ (add "+" pipe) ] ]; } a) ]; den.aspects.igloo.includes = [ { r = { q, ... }: q; nixos = { r, ... }: { marks = map (v: "R:${v}") r; }; } ]; }))
    ];
    expected = [ [ "H:h+" "T:h+" "U:h+" ] [ "H:h+" "R:h+" "U:u" ] ];
  };
  # one module written once reads at each place it stands; one policy includes says and reads there too
  readers = {
    expr = [
      (igloo (a@{ den, ... }: { imports = [ (jobs { } a) ]; den.aspects.shared = reads "S"; den.aspects.igloo.includes = [ den.aspects.shared ]; den.schema.job.includes = [ den.aspects.shared ]; }))
      (igloo (a@{ q, p, ... }: { imports = [ (jobs { } a) ]; den.schema.job.includes = [ q.gives ]; den.policies.gives = { job, ... }: [ (p.include (says "g" // reads "G")) ]; }))
      (igloo ({ q, p, ... }: { den.aspects.igloo.includes = [ q.gives ]; den.policies.gives = { host, ... }: [ (p.include (says "g")) ]; }))
    ];
    expected = [
      (sorted (rest ++ own ++ [ "S:h" "S:j-a" "S:j-b" ]))
      (sorted (rest ++ own ++ [ "J-a:g" "J-b:g" "G:g" "G:g" "G:j-a" "G:j-b" ]))
      [ "H:g" "H:h" "U:u" ]
    ];
  };
  # an entity with a class of its own, made inside a host
  guest = {
    expr = igloo ({ q, p, from, pipe, ... }: {
      den.schema.vm.isEntity = true;
      den.aspects.igloo.includes = [ q.vm ];
      den.policies.vm = { host, ... }: [ (p.resolve.to "vm" { vm = { name = "g"; class = "nixos"; aspect = says "rec" // reads "R"; }; }) ];
      den.schema.vm.includes = [ (says "g") q.send ];
      den.policies.send = { vm, ... }: [ (from [ pipe.expose ]) ];
    });
    expected = [ "H:g" "H:h" "H:rec" "R:g" "R:rec" "U:u" ];
  };
  # hosts below a scope of the flake: one of them is given a user by a policy, and hears the others' users all the same
  region = {
    expr = let
      hosts = fleet (a@{ den, q, p, ... }: {
        imports = [ (pipes { user = pipe: [ [ pipe.expose ] ]; host = pipe: [ [ (pipe.collect (any "host")) ] ]; team = pipe: [ [ (add "!" pipe) (pipe.broadcast (any "host")) ] ]; } a) ];
        den.schema.flake.includes = [ q.region ];
        den.schema.flake-system.excludes = [ q.system-to-os-outputs q.system-to-hm-outputs ];
        den.policies.region = _: [ (p.resolve.to "team" { team.name = "t"; }) ];
        den.schema.team.includes = [ (says "t") q.places ];
        den.policies.places = { team, ... }: lib.concatMap (host: [ (p.resolve.to "host" { inherit host; }) (p.instantiate host) ]) (builtins.attrValues den.hosts.${x});
        den.aspects.igloo.includes = [ q.grants ];
        den.policies.grants = { host, ... }: [ (p.resolve.to "user" { user = { name = "eve"; userName = "eve"; classes = [ ]; aspect = { }; }; }) ];
      });
    in map (n: builtins.filter (m: !(lib.hasPrefix "U:" m)) (marks hosts.${n})) [ "igloo" "north" ];
    expected = [ [ "H:h" "H:n" "H:t!" "H:u" "H:u" ] [ "N:h" "N:n" "N:t!" "N:u" "N:u" ] ];
  };
  # a reader reads at each scope however it is reached: listed, or given by a function, a file, an author's own key; what reads nothing
  # is there once. `flip`: the scopes met and named the other way round
  reached =
    let
      read = { q, ... }: { marks = map (v: "R:${v}") q; };
      plain = { marks = [ "C" ]; };
      forms = {
        direct = read;
        returned = _: { imports = [ read ]; };
        twice = _: { imports = [ (_: { imports = [ read ]; }) ]; };
        beside = { imports = [ read plain ]; };
        besideReturned = { lib, ... }: { imports = [ read plain ]; marks = [ "O" ]; };
        keyed = _: { key = "mine"; imports = [ read plain ]; };
        forced = _: { imports = [ ({ q, ... }: { marks = lib.mkForce (map (v: "R:${v}") q); }) ]; };
        conditional = _: { imports = [ ({ q, ... }: lib.mkIf true { marks = map (v: "R:${v}") q; }) (lib.mkIf true plain) ]; };
        closed = { q, ... }: { imports = [ { marks = map (v: "R:${v}") q; } ]; };
        file = ./reads/returned.nix;
        off = { disabledModules = [ ./reads/returned.nix { key = "gone"; } ]; imports = [ ./reads/returned.nix { key = "gone"; imports = [ read plain ]; } read ]; };
        constant = _: { imports = [ plain (_: { imports = [ plain ]; }) ]; };
      };
      at = flip: module: igloo ({ den, q, p, ... }: {
        den.aspects.igloo = lib.mkForce { includes = [ q.jobs ]; q = [ "h" ]; };
        den.aspects.tux = lib.mkForce { };
        den.policies.jobs = lib.mkForce ({ host, ... }: map (n: p.resolve.to "job" { job.name = n; }) (if flip then [ "b" "a" ] else [ "a" "b" ]));
        den.aspects.shared.nixos = module;
        den.schema.job.includes = [ ({ job, ... }: { q = [ job.name ]; }) den.aspects.shared ];
      });
    in {
      expr = lib.mapAttrs (_: m: let a = at false m; in if a == at true m then a else "by order") forms;
      expected = {
        direct = [ "R:a" "R:b" ];
        returned = [ "R:a" "R:b" ];
        twice = [ "R:a" "R:b" ];
        beside = [ "C" "R:a" "R:b" ];
        besideReturned = [ "C" "O" "R:a" "R:b" ];
        keyed = [ "C" "R:a" "R:b" ];
        forced = [ "R:a" "R:b" ];
        conditional = [ "C" "R:a" "R:b" ];
        closed = [ "R:a" "R:b" ];
        file = [ "C" "R:a" "R:b" ];
        off = [ "R:a" "R:b" ];
        constant = [ "C" "C" ];
      };
    };
  # one aspect at a host, its jobs and a guest: each hears itself, and what the aspect says of itself is there once
  shared = {
    expr = igloo ({ den, q, p, ... }: {
      den.schema.vm.isEntity = true;
      den.aspects.shared.nixos = { lib, ... }: { imports = [ ({ q, ... }: { marks = map (v: "R:${v}") q; }) ]; marks = [ "C" ]; };
      den.aspects.igloo = lib.mkForce { q = [ "h" ]; includes = [ den.aspects.shared q.jobs q.vm ]; };
      den.aspects.tux = lib.mkForce { };
      den.schema.job.includes = [ ({ job, ... }: { q = [ job.name ]; }) den.aspects.shared ];
      den.policies.vm = { host, ... }: [ (p.resolve.to "vm" { vm = { name = "g"; class = "nixos"; }; }) ];
      den.schema.vm.includes = [ { q = [ "g" ]; } den.aspects.shared ];
    });
    expected = [ "C" "R:a" "R:b" "R:g" "R:h" ];
  };
  # an aspect written as a function reads as one written out, by itself, listed by a kind, and brought by a policy as well
  functions = {
    expr = map (body: igloo body) [
      ({ den, ... }: { den.aspects.f = { host, ... }: reads "F"; den.aspects.igloo.includes = [ den.aspects.f ]; })
      ({ ... }: { den.schema.host.includes = [ ({ host, ... }: reads "F") ]; })
      ({ den, q, p, ... }: { den.aspects.f = { host, ... }: reads "F"; den.aspects.igloo.includes = [ den.aspects.f q.gives ]; den.policies.gives = { host, ... }: [ (p.include den.aspects.f) ]; })
      ({ den, q, ... }: { den.aspects.f = { job, ... }: reads "F"; den.aspects.igloo.includes = [ q.jobs ]; den.schema.job.includes = [ ({ job, ... }: { q = [ job.name ]; }) den.aspects.f ]; })
    ];
    expected = map (f: sorted (rest ++ f)) [ [ "F:h" ] [ "F:h" ] [ "F:h" ] [ "F:a" "F:b" ] ];
  };
  # exposed twice, a value arrives once where somebody named what emits it, and once for each expose where nobody did: at a job, a
  # user and a guest alike. One expose reached twice is one
  origin =
    let
      stamp = { q = [ "s" ]; };
      emitters = { den, q, p, call, ... }: {
        named = den.aspects.named;
        inlineName = stamp // { name = "said"; };
        function = den.aspects.function;
        policy = q.gives;
        bare = stamp;
        below = { includes = [ stamp ]; };
        belowNamed = den.aspects.holder;
        conditional = lib.mkIf true stamp;
        lambda = call (_: stamp);
        lambdaBelow = call (_: { includes = [ (call (_: stamp)) ]; });
        lambdaNames = call (_: stamp // { name = "said"; });
        policyBelow = q.givesBelow;
      };
      at = kind: form: sends: builtins.length (builtins.filter (m: m == "H:s") (igloo ({ den, q, p, from, pipe, ... }@a:
        let
          call = f: { job = { job, ... }: f null; user = { user, ... }: f null; vm = { vm, ... }: f null; }.${kind};
          send = _: map (_: from [ pipe.expose ]) (lib.range 1 sends);
        in {
          imports = [ { den.schema.vm.isEntity = true; } ];
          den.aspects.igloo = lib.mkForce (reads "H" // { includes = [ q.make ]; });
          den.aspects.tux = lib.mkForce { };
          den.aspects.named = stamp;
          den.aspects.function = call (_: stamp);
          den.aspects.holder.includes = [ stamp ];
          den.aspects.left.includes = [ q.send ];
          den.policies = {
            make = { host, ... }: lib.optional (kind != "user") (p.resolve.to kind { ${kind} = { name = "one"; } // lib.optionalAttrs (kind == "vm") { class = "nixos"; }; });
            send = call send;
            gives = call (_: [ (p.include stamp) ]);
            givesBelow = call (_: [ (p.include { includes = [ stamp ]; }) ]);
          };
          den.schema = lib.genAttrs [ kind ] (_: { includes = [ (emitters (a // { inherit call; })).${form} q.send den.aspects.left ]; });
        })));
      forms = builtins.attrNames (emitters { den.aspects = lib.genAttrs [ "named" "function" "holder" ] (_: null); q = lib.genAttrs [ "gives" "givesBelow" ] (_: null); p = null; call = _: null; });
    in {
      expr = lib.genAttrs forms (form: map (sends: map (kind: at kind form sends) [ "job" "user" "vm" ]) [ 1 2 ]);
      expected = lib.genAttrs forms (form: [ [ 1 1 1 ] (if builtins.elem form [ "named" "inlineName" "function" "policy" "lambdaNames" ] then [ 1 1 1 ] else [ 2 2 2 ]) ]);
    };
  # a function in what a function gives stands where the first does
  inner = {
    expr = igloo (a@{ den, q, ... }: { imports = [ (jobs { } a) ]; den.schema.job.includes = [ ({ job, ... }: { includes = [ ({ job, ... }: { includes = [ ({ job, ... }: says "i" // reads "I-${job.name}") ]; }) ]; }) ]; });
    expected = sorted (rest ++ own ++ [ "J-a:i" "J-b:i" "I-a:i" "I-a:j-a" "I-b:i" "I-b:j-b" ]);
  };
  # An author's key is the author's, whatever it holds. Every key an evaluation shows is taken in turn as the key of one module more:
  # that module reads at both jobs, met before and after the others; taken out, it alone goes; where nobody has it, nothing does
  keys =
    let
      read = tag: { q, ... }: { marks = map (v: "${tag}:${v}") q; };
      base = [
        { key = "outer"; imports = [ (read "O") { marks = [ "C" ]; } ]; }
        (_: { imports = [ { imports = [ (read "I") ]; marks = [ "D" ]; } ]; })
        ./reads/returned.nix
      ];
      more = key: { q, ... }: { inherit key; config.marks = map (v: "X:${v}") q; };
      at = module: (fleet ({ den, q, p, ... }: {
        den.aspects.igloo = lib.mkForce { includes = [ q.jobs ]; };
        den.aspects.tux = lib.mkForce { };
        den.aspects.shared.nixos = module;
        den.schema.job.includes = [ ({ job, ... }: { q = [ job.name ]; }) den.aspects.shared ];
      })).igloo;
      off = key: { disabledModules = [ { inherit key; } ]; };
      shown = c: let walk = m: [ m.key ] ++ lib.concatMap walk m.imports; in lib.concatMap walk c.graph;
      plain = at { imports = base; };
      # and the keys made round one that was made
      once = lib.unique (shown plain);
      again = lib.unique (lib.concatMap (k: shown (at { imports = base ++ [ (more k) ]; })) (builtins.filter (lib.hasPrefix "den/") once));
      # what is an author's there already
      own = [ "outer" (toString ./reads/returned.nix) ];
      made = lib.subtractLists own (lib.unique (once ++ again)) ++ [ "outer:imports" "outer:file" "outer:anon-1" "${toString ./reads/returned.nix}:file" "${toString ./reads/returned.nix}:anon-1" "den:" "den/" ":anon-" ];
      full = [ "C" "C" "D" "I:a" "I:b" "O:a" "O:b" "R:a" "R:b" ];
      bad = key: lib.optional (
        marks (at { imports = base ++ [ (more key) ]; }) != full ++ [ "X:a" "X:b" ]
        || marks (at { imports = [ (more key) ] ++ base; }) != full ++ [ "X:a" "X:b" ]
        || marks (at { imports = base ++ [ (more key) (off key) ]; }) != full
        || marks (at { imports = base ++ [ (off key) ]; }) != full
      ) key;
    in {
      expr = {
        many = builtins.length made > 40;
        lost = lib.concatMap bad made;
        plain = marks plain;
        # one key and its module, and no other's
        outer = marks (at { imports = base ++ [ (more "outer:imports") (off "outer") ]; });
        file = marks (at { imports = base ++ [ (more "${toString ./reads/returned.nix}:file") { disabledModules = [ ./reads/returned.nix ]; } ]; });
        # an author's key that is a file's path is that file
        path = marks (at { imports = [ (more (toString ./reads/returned.nix)) { disabledModules = [ ./reads/returned.nix ]; } ]; });
        # nor does an aspect's name pass for a part of a key
        aspects = marks (fleet ({ den, q, ... }: {
          den.aspects = lib.genAttrs [ "s" "s:imports" "s:anon-1" ] (n: { nixos.imports = [ (read n) ]; }) // { igloo = lib.mkForce { includes = [ q.jobs ]; }; tux = lib.mkForce { }; };
          den.schema.job.includes = [ ({ job, ... }: { q = [ job.name ]; }) ] ++ map (n: den.aspects.${n}) [ "s" "s:imports" "s:anon-1" ];
        })).igloo;
        apart = marks (at { imports = [ (more "outer::imports") ({ q, ... }: { key = "outer:/imports"; config.marks = map (v: "Y:${v}") q; }) ]; });
      };
      expected = {
        many = true;
        lost = [ ];
        plain = full;
        outer = [ "C" "D" "I:a" "I:b" "R:a" "R:b" "X:a" "X:b" ];
        file = [ "C" "D" "I:a" "I:b" "O:a" "O:b" "X:a" "X:b" ];
        path = [ ];
        aspects = [ "s:a" "s:anon-1:a" "s:anon-1:b" "s:b" "s:imports:a" "s:imports:b" ];
        apart = [ "X:a" "X:b" "Y:a" "Y:b" ];
      };
    };
  # one aspect of several definitions, a function among them, says each of its values
  several = {
    expr = igloo ({ den, ... }: {
      imports = [ { den.aspects.two = { host, ... }: says "fn-${host.name}"; } { den.aspects.two = says "static"; } { den.aspects.two.nixos.marks = [ "own" ]; } ];
      den.aspects.igloo.includes = [ den.aspects.two ];
    });
    expected = sorted (rest ++ [ "H:fn-igloo" "H:static" "own" ]);
  };
  # and its excludes stand, whichever definition says them and under whatever condition: where it is the host's own, and where a policy
  # brings it. Where they come to nothing none is refused
  several-exclude = {
    expr = map igloo (
      map (defs: { den, ... }: { imports = map (d: { den.aspects.igloo = d; }) (defs den); den.aspects.two = says "two"; den.schema.host.includes = [ den.aspects.two ]; }) [
        (den: [ ({ host, ... }: { excludes = [ den.aspects.two ]; }) ])
        (den: [ ({ host, ... }: { excludes = [ den.aspects.two ]; }) (says "static") ])
        (den: [ ({ host, ... }: says "fn") { excludes = [ den.aspects.two ]; } ])
        (den: [ ({ host, ... }: { excludes = lib.mkIf false [ den.aspects.two ]; }) ])
        (den: [ ({ host, ... }: { excludes = [ ]; }) ({ host, ... }: says "fn") ])
      ]
      ++ [
        ({ den, q, p, ... }: {
          imports = [ { den.aspects.role = { host, ... }: says "fn"; } { den.aspects.role = { excludes = [ den.aspects.two ]; includes = [ den.aspects.two den.aspects.three ]; }; } ];
          den.aspects.two = says "two"; den.aspects.three = says "three";
          den.schema.host.includes = [ q.put ]; den.policies.put = { host, ... }: [ (p.include den.aspects.role) ];
        })
        ({ den, ... }: { den.aspects.role = { host, ... }: { excludes = lib.mkIf false [ den.aspects.two ]; includes = [ den.aspects.two { excludes = lib.mkIf false [ den.aspects.two ]; } ]; }; den.aspects.two = says "two"; den.schema.host.includes = [ den.aspects.role ]; })
      ]
    );
    expected = map (more: sorted (rest ++ more)) [ [ ] [ "H:static" ] [ "H:fn" ] [ "H:two" ] [ "H:fn" "H:two" ] [ "H:fn" "H:three" ] [ "H:two" ] ];
  };
  # what no entity can give a function is refused, also where a function returned it
  class-asked = {
    expr = igloo ({ ... }: { den.aspects.igloo.includes = [ ({ user, ... }: { includes = [ ({ class, ... }: { nixos.marks = [ class ]; }) ]; }) ]; });
    expectedError = {
      type = "ThrownError";
      msg = "a function in an aspect function's result asks for `class`";
    };
  };
  # nobody reads `r`: neither its value nor the stages on it are looked at, here or above
  unread = {
    expr = igloo (a@{ q, pipe, ... }: { imports = [ (jobs { } a) ]; den.schema.job.includes = [ { r = [ (throw "a value nobody read") ]; } { r = { job, ... }: throw "a body nobody called"; } q.send ]; den.policies.send = { job, ... }: [ (pipe.from "r" [ (pipe.transform (throw "a stage nobody read")) pipe.expose ]) ]; });
    expected = sorted (rest ++ own);
  };
  # an occurrence exposed twice is one entry of its host's pool; collected from the hosts and then the users it is there twice, in
  # that order, each time the user's; equal values that were written apart are two
  occurrences =
    let
      read = body: builtins.filter (lib.hasPrefix "H:") (fleet body).igloo.config.marks;
      twice = pipe: [ [ pipe.expose ] [ pipe.expose ] ];
    in {
      expr = [
        (igloo (pipes { user = twice; }))
        (read (pipes {
          user = twice;
          host = pipe: [ [ (pipe.collectAll (any "host")) (pipe.collectAll (any "user")) pipe.withProvenance (pipe.transform (v: "${v.value}@${v.source.user.name or "-"}.${v.source.host.name}")) ] ];
        }))
        (igloo (a@{ den, ... }: { imports = [ (pipes { user = twice; } a) ]; den.aspects.one = says "x"; den.aspects.two = says "x"; den.aspects.tux.includes = [ den.aspects.one den.aspects.two ]; }))
      ];
      expected = [
        [ "H:h" "H:u" "U:u" ]
        [ "H:h@-.igloo" "H:u@tux.igloo" "H:n@-.north" "H:u@tux.north" "H:u@tux.igloo" "H:u@tux.north" ]
        (sorted (rest ++ [ "H:u" "H:x" "H:x" "U:x" "U:x" ]))
      ];
    };
  # what a host sends up or is collected from is asked where somebody reads it: another host's producers are never run
  unasked = {
    expr = map (body: igloo body) [
      (a@{ den, ... }: { imports = [ (pipes { user = pipe: [ [ pipe.expose ] ]; } a) ]; den.aspects.north = lib.mkForce { q = throw "north was asked"; }; })
      (a@{ den, ... }: { imports = [ (pipes { host = pipe: [ [ (pipe.collectAll ({ host, ... }: host.name == "igloo")) ] ]; } a) ]; den.aspects.north = lib.mkForce { q = throw "north was asked"; }; })
    ];
    expected = [ [ "H:h" "H:u" "U:u" ] rest ];
  };
  ring = {
    expr = igloo (a@{ pipe, q, ... }: { den.schema.host.includes = [ q.ring ]; den.policies.ring = { host, ... }: [ (pipe.from "q" [ (pipe.as "r") ]) (pipe.from "r" [ (pipe.as "q") ]) ]; });
    expectedError = {
      type = "ThrownError";
      msg = "read each other in a cycle: q → r";
    };
  };
  # a scope that nothing is built from has no configuration to give, also to a host that says nothing and hears it
  configless = {
    expr = igloo (a@{ den, q, p, from, ... }: {
      imports = [ (pipes { team = _: [ [ ] ]; } a) ];
      den.schema.flake.includes = [ q.region ];
      den.schema.flake-system.excludes = [ q.system-to-os-outputs q.system-to-hm-outputs ];
      den.policies.region = _: [ (p.resolve.to "team" { team.name = "t"; }) ];
      den.schema.team.includes = [ { q = { config, ... }: "read-${lib.boolToString (config ? marks)}"; } q.places ];
      den.policies.places = { team, ... }: let host = den.hosts.${x}.igloo; in [ (p.resolve.to "host" { inherit host; }) (p.instantiate host) ];
      den.aspects.igloo = lib.mkForce (reads "H");
    });
    expectedError = {
      type = "ThrownError";
      msg = "a team scope has no config of its own";
    };
  };
}
