# who asks for a target from a host's function of one of its users, and from scopes opened below; at a declared host and at one that was handed over changed
{ denTest, lib, ... }:
let
  x = "x86_64-linux"; T = lib.types; o = n: [ "out" n ]; tagOf = r: r.tag or "lost";
  made = { modules, ... }: lib.sort lib.lessThan (lib.evalModules { modules = builtins.filter (m: !(m ? nixpkgs)) modules ++ [ { config._module.check = false; options.marks = lib.mkOption { type = T.listOf T.str; default = [ ]; }; } ]; }).config.marks;
  say = s: { sheet.marks = [ s ]; };
  t = f: denTest ({ den, config, ... }@s: let b = f (s // { p = den.lib.policy; q = den.policies; h = den.hosts.${x}.igloo; out = config.flake.out; }); in {
    imports = [ (removeAttrs b [ "expr" ]) { den.classes.sheet.description = "s"; den.schema.job.isEntity = true; den.schema.cell = { isEntity = true; isolated = true; };
      den.hosts.${x}.igloo = { class = "sheet"; intoAttr = o "igloo"; instantiate = made; home-manager.enable = false; users = lib.genAttrs [ "tux" "amy" ] (_: { classes = [ "user" ]; }); };
      den.policies.open = { host, ... }: [ (den.lib.policy.resolve.to "job" { job.name = "j"; }) (den.lib.policy.resolve.to "cell" { cell.name = "c"; }) ];
      den.schema.host.includes = [ ({ host, ... }: say "host-${tagOf host}") den.policies.open ]; den.schema.user.includes = [ ({ user, host, ... }: say "${user.name}-${tagOf host}") ]; den.schema.job.includes = [ ({ host, ... }: say "job-${tagOf host}") ]; den.schema.cell.includes = [ ({ host, ... }: say "cell-${tagOf host}") ];
    } ]; inherit (b) expr; });
  sheet = p: n: p.instantiate { name = n; class = "sheet"; intoAttr = o n; instantiate = made; };
  placed = f: t ({ p, q, den, h, ... }@s: let b = f s; in removeAttrs b [ "imports" ] // { imports = b.imports or [ ] ++ [ { den.schema.fleet.isEntity = true; den.schema.host.parent = "fleet"; den.schema.flake-system.excludes = [ q.system-to-os-outputs ]; den.schema.flake.includes = [ q.toFleet ]; den.schema.fleet.includes = [ q.hosts ];
    den.policies.toFleet = _: [ (p.resolve.to "fleet" { fleet.name = "f"; }) ]; den.policies.hosts = { fleet, ... }: let r = h // { tag = "env"; }; in [ (p.resolve.to "host" { host = r; }) (p.instantiate r) ]; } ]; });
  base = {
    # a host's function of one of its users asks: for a sheet of its own, and for the host
    function-asks = { p, q, den, out, ... }: { den.policies.ask = { user, ... }: [ (sheet p "s-${user.name}") ]; den.aspects.igloo.includes = [ ({ user, ... }: { includes = [ q.ask (say "of-${user.name}") ]; }) ]; expr = out; };
    function-asks-host = { p, q, den, h, out, ... }: { den.policies.ask = { user, ... }: [ (p.instantiate h) ]; den.aspects.igloo.includes = [ ({ user, ... }: { includes = lib.optional (user.name == "tux") q.ask; }) ]; expr = out.igloo; };
    user-lists = { p, q, den, h, out, ... }: { den.policies.ask = { user, ... }: [ (p.instantiate h) ]; den.aspects.tux.includes = [ q.ask ({ user, ... }: say "listed-${user.name}") ]; expr = out.igloo; };
    # who asks from opened scopes, for the host, for a sheet, and both at once; what they hold is an aspect of the host's tree
    scopes-ask-host = { p, q, den, h, out, ... }: { den.policies.ask = { host, ... }: [ (p.instantiate h) ]; den.aspects.shared = say "shared"; den.schema.job.includes = [ q.ask den.aspects.shared ]; den.schema.cell.includes = [ q.ask den.aspects.shared ]; den.aspects.igloo.includes = [ den.aspects.shared ]; expr = out.igloo; };
    scopes-ask = { p, q, den, out, ... }: { den.policies.ask = { host, ... }: [ (sheet p "s") ]; den.aspects.shared = { host, ... }: say "shared-${tagOf host}"; den.schema.job.includes = [ q.ask den.aspects.shared ]; den.schema.cell.includes = [ q.ask ]; expr = out.s; };
    nested = { p, q, den, h, out, ... }: { den.schema.step.isEntity = true; den.policies.step = { job, ... }: [ (p.resolve.to "step" { step.name = "s"; }) ]; den.policies.ask = { step, ... }: [ (p.instantiate h) ]; den.schema.job.includes = [ q.step ]; den.schema.step.includes = [ q.ask ({ user ? null, host, ... }: say "step-${tagOf host}") ]; expr = out.igloo; };
  };
  # ours, and Den's beside it; null is a refusal
  answers = {
    meet.function-asks = [ ''{"igloo":["host-lost","job-lost","of-amy","of-tux"],"s-amy":["amy-lost"],"s-tux":["tux-lost"]}'' ''{"igloo":["host-lost","job-lost","of-amy"],"s-amy":["amy-lost"],"s-tux":["tux-lost"]}'' ];
    meet.function-asks-host = [ ''["amy-lost","host-lost","job-lost","tux-lost"]'' ''["host-lost","job-lost"]'' ];
    meet.nested = [ ''["host-lost","job-lost","step-lost"]'' ''["host-lost","job-lost","step-lost"]'' ];
    meet.scopes-ask = [ ''["cell-lost","job-lost","shared-lost"]'' ''["job-lost","shared-lost"]'' ];
    meet.scopes-ask-host = [ ''["cell-lost","host-lost","job-lost","shared"]'' ''["host-lost","job-lost","shared"]'' ];
    meet.user-lists = [ ''["host-lost","job-lost","listed-tux","tux-lost"]'' ''["host-lost","job-lost"]'' ];
    meetrec.function-asks = [ ''{"igloo":["host-env","job-env","of-amy","of-tux"],"s-amy":["amy-env"],"s-tux":["tux-env"]}'' ''{"igloo":["host-env","job-env","of-amy"],"s-amy":["amy-env"],"s-tux":["tux-env"]}'' ];
    meetrec.function-asks-host = [ ''["amy-env","host-env","job-env","tux-env"]'' ''["tux-env"]'' ];
    meetrec.nested = [ ''["host-env","job-env","step-env"]'' ''["step-env"]'' ];
    meetrec.scopes-ask = [ ''["cell-env","job-env","shared-env"]'' ''["job-env","shared-env"]'' ];
    meetrec.scopes-ask-host = [ ''["cell-env","host-env","job-env","shared"]'' ''["job-env","shared"]'' ];
    meetrec.user-lists = [ ''["host-env","job-env","listed-tux","tux-env"]'' ''["listed-tux","tux-env"]'' ];
  };
  cells = builtins.mapAttrs (g: builtins.mapAttrs (n: c: let a = builtins.head answers.${g}.${n}; in { inherit (c) expr; } // (if a == null then { expectedError.type = "ThrownError"; } else { expected = builtins.fromJSON a; })));
in
{ flake.tests = cells ({ meet = lib.mapAttrs (_: t) base; meetrec = lib.mapAttrs (_: placed) base; }); }
