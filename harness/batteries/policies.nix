# Compare the requests alone with the same public effect constructors. No dispatch is simulated here.
{ h, denSrc, ... }:
let
  lib = h.np;
  den = import denSrc;
  inputs = {
    inherit den;
    self = { };
    nixpkgs.lib = lib;
  };
  d =
    (lib.evalModules {
      specialArgs = { inherit inputs; };
      modules = [
        den.flakeModule
        { den.attributes.sample.description = "sample"; }
      ];
    }).config.den;
  b = import ../../batteries {
    inherit lib inputs;
    inherit (h.r.aspects) pathKey;
    aspects = { };
    den = d;
    inherit (d.lib) policy acceptance;
    classes = d.classes;
    attributes.sample = { };

  };
  host = {
    name = "box";
    class = "nixos";
    id_hash = "host:box";
  };
  user = {
    name = "u";
    userName = "login";
    classes = [ "homeManager" ];
  };
  ctx = { inherit host user; };
  atHost = { inherit host; };
  body = k: (builtins.head k.includes).fn;
  read =
    x:
    let
      t = builtins.tryEval (builtins.deepSeq x x);
    in
    if t.success then t.value else "REFUSED";
  pair = old: new: {
    today = read old;
    native = read new;
  };
  on =
    f: g: x:
    pair (f x) (g x);
  accept = args: on (body (d.batteries.user-attributes args)) (b.user-attributes.publish args) atHost;
  flake = f: builtins.mapAttrs (_: v: v.collisionPolicy) (builtins.head (f { })).value;
  move =
    f: x:
    map (r: {
      inherit (r) __policyEffect;
      fields = builtins.attrNames r.value;
      inherit (r.value) fromClass intoClass;
      dest = r.value.path;
    }) (f x);
  wsl = ctx // {
    host = host // {
      wsl.enable = true;
      wsl.module = { };
    };
  };
  wslValue =
    fn:
    map (e: {
      target = e.__targetKind or null;
      effect = e.__policyEffect;
      name = e.value.wsl-host.name or null;
    }) (fn wsl);
  guardProbe =
    fn:
    let
      r = (builtins.head (fn wsl)).value;
    in
    [
      (r.guard { options = { }; })
      (r.guard { options.wsl = { }; })
    ];
  receiver =
    c:
    let
      r = (builtins.head (c ctx)).value;
    in
    {
      name = r.receiver.name;
      parent = (r.adaptArgs { config.test = 1; }).osConfig.test;
    };
  darwin = ctx // {
    host = host // {
      class = "darwin";
    };
  };
  selected = body (d.batteries.primary-user ctx);
  primary =
    f: context:
    map (
      e:
      builtins.intersectAttrs {
        class = null;
        module = null;
        "path" = null;
        receiver = null;
      } e.value
    ) (builtins.filter (e: e.value.class != "nixos") (f context));
  decision =
    key: rules:
    let
      context.host = host // {
        aspect.admits = rules;
      };
      native =
        if key == "user-aspects" then b.effects.user-aspects false null else b.user-attributes.publish { };
    in
    on (body d.batteries.${key}) native context;
  exposure =
    args: subject:
    let
      enrich = (builtins.head (b.user-attributes.publish args atHost)).value;
      scope = ctx // enrich // { user = subject; };
      official = lib.findFirst (
        v: (v.name or null) == "user-attributes"
      ) (throw "missing exposure policy") d.schema.user.includes;
    in
    on official.fn b.user-attributes.expose scope;
  forChannel =
    key: label: os: enabled: atUser:
    let
      entry = b.${key};
      u = user // {
        classes = [ entry.class ];
      };
      r = host // {
        class = os;
        users.u = u;
        ${entry.option} = {
          enable = enabled;
          module = { };
        };
      };
      k = if atUser then "user" else "host";
      name = if atUser then "${label}-user-detect" else "host-to-${label}-users";
      pub = lib.findFirst (v: (v.name or null) == name) (throw "missing ${name}") (
        builtins.concatMap (x: x.includes or [ ]) d.schema.${k}.includes
      );
      c = {
        host = r;
      }
      // lib.optionalAttrs atUser { user = u; };
      summarize =
        fn:
        map (e: {
          kind = e.__policyEffect;
          receiver = e.value.receiver.name or null;
          member = e.value.user.name or null;
          imports = e.value.module.key or null;
        }) (fn c);
      # The user arm includes a forward in Den and emits the equivalent route in the port.
      project = fn: builtins.filter (e: e.kind == "provide" || e.kind == "resolve") (summarize fn);
    in
    pair (project pub.fn) (project (if atUser then entry.userPolicy else entry.hostPolicy));
  cmpRoute =
    f: g: x:
    pair (move f x) (move g x);
in
{
  autoHm = forChannel "home-manager" "hm" "nixos" true false;
  autoHjem = forChannel "hjem" "hjem" "darwin" true false;
  autoMaid = forChannel "maid" "maid" "nixos" true false;
  skipMaid = forChannel "maid" "maid" "darwin" true false;
  offHjem = forChannel "hjem" "hjem" "nixos" false false;
  lateHm = forChannel "home-manager" "hm" "darwin" true true;
  lateHjem = forChannel "hjem" "hjem" "nixos" true true;
  lateMaid = forChannel "maid" "maid" "nixos" true true;
  wslHost = pair (wslValue d.policies.host-to-wsl-host.fn) (wslValue b.wsl.hostPolicy);
  wslRoute = cmpRoute d.policies.wsl-to-host.fn b.wsl.default wsl;
  wslGuard = pair (guardProbe d.policies.wsl-to-host.fn) (guardProbe b.wsl.default);
  wslOff = cmpRoute d.policies.wsl-to-host.fn b.wsl.default ctx;
  primaryDarwin = pair (primary selected darwin) (primary b.effects.primary-user darwin);
  primaryWsl = pair (primary selected ctx) (primary b.effects.primary-user ctx);
  primaryStandalone =
    let
      c = ctx // {
        home = { };
      };
    in
    pair (primary selected c) (primary b.effects.primary-user c);
  osReceiver = pair (receiver d.policies.user-to-host.fn) (receiver b.os-user.default);
  mutualInert = on d.batteries.mutual-provider.fn (b.effects.mutual-provider false) ctx;
  mutualTransition =
    on d.batteries.mutual-provider.__transitionDefaultPolicy.fn (b.effects.mutual-provider true)
      atHost;
  usersTransition =
    on d.batteries.user-aspects.__transitionDefaultPolicy.fn (b.effects.user-aspects true null)
      atHost;
  denyUsers = decision "user-aspects" { deny = [ d.batteries.user-aspects ]; };
  denyAttributes = decision "user-attributes" { deny = [ d.batteries.user-attributes ]; };
  closedUsers = decision "user-aspects" { default = "deny"; };
  closedAttributes = decision "user-attributes" { default = "deny"; };
  allowUsers = decision "user-aspects" {
    default = "deny";
    allow = [ d.batteries.user-aspects ];
  };
  allowAttributes = decision "user-attributes" {
    default = "deny";
    allow = [ d.batteries.user-attributes ];
  };
  skipped = exposure { users = [ "login" ]; } user;
  exposed = exposure {
    users = [ "u" ];
    attributes = [ "sample" ];
  } user;
  noExposure = exposure { attributes = [ ]; } user;
  all = accept { };
  empty = accept {
    users = [ ];
    attributes = [ ];
  };
  selected = accept {
    users = [ "u" ];
    attributes = [ "sample" ];
  };
  badAttribute = accept { attributes = [ "missing" ]; };
  badOption = accept { typo = true; };
  inert = on (body d.batteries.user-attributes) (b.user-attributes.publish { }) ctx;
  host = on (body d.batteries.host-aspects) b.host-aspects ctx;
  fallback = on (body d.batteries.host-aspects) b.host-aspects (ctx // { user = { }; });
  pipeline = pair (flake (body d.batteries.flake-scope)) (flake b.flake-scope);
  mutual = on d.batteries.mutual-provider.fn (b.effects.mutual-provider false) atHost;
  userAccept = on (body d.batteries.user-aspects) (b.effects.user-aspects false null) atHost;
  userSelect = on (body (d.batteries.user-aspects { users = [ "u" ]; })) (b.effects.user-aspects false
    [ "u" ]
  ) atHost;
  userInert = on (body d.batteries.user-aspects) (b.effects.user-aspects false null) ctx;
  os = cmpRoute d.policies.os-to-host.fn b.os-class.default ctx;
  osSynthetic = cmpRoute d.policies.os-to-host.fn b.os-class.default { host = { }; };
  user = cmpRoute d.policies.user-to-host.fn b.os-user.default ctx;
  standalone = cmpRoute d.policies.user-to-host.fn b.os-user.default (ctx // { home = { }; });
}
