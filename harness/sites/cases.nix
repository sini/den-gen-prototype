# sibling-site cells: one functor-class-value cell per sibling `isFunction` site (or per reached path), each with a
# lambda control that is the SAME function, unwrapped. The functor form is `np.setFunctionArgs f (np.functionArgs f)`,
# i.e. { __functor; __functionArgs; } as lib.setFunctionArgs makes. Fixture: the keying cases' (harness/keying/cases.nix),
# cut to one host igloo with one member tux; every cell declares only its own aspects and channels.
#   cell          site (path)                                   read
#   isDen         isDenClosure (lowerClassClosures)             igloo's nixos `seenPar`, written by `par.nixos = F ({ host, ... }: …)`
#   denMod        denModFor (lowerClassClosures -> denMod)      igloo's nixos `seenDf`, written by `rdF.nixos = F ({ dflt ? "D", ... }: …)`
#   denModX       denModFor (the exported core.denMod)          np.functionArgs and np.isFunction of core.denMod D (F ({ dflt ? "D", ports, ... }: …))
#   resolve       resolveValue (own -> channel read)            igloo's `ports`, contributed as F ({ host, ... }: "p-<host>")
#   attrArgs      attrArgsOf (resolveValue's channel formals)   igloo's `pa`, contributed as F ({ pb, ... }: "saw-<pb>")
#   attrCyc       attrArgsOf (cycleAt -> named cycle refusal)   igloo's `pa`; pa = F ({ pb, ... }: …), pb = F ({ pa, ... }: …)
#   fromOf        fromOf (baseOf's "members" entry)             igloo's `pg`; from.host = [ F ({ host, ... }: "members") ]
#   firesPush     firesPush (bindsLocally -> channelValue)      tux's user-class `pf`; from.user = [ "host" ],
#                                                               from.host = [ F ({ host, ... }: { pushed = …; }) ]
#   reqOf         reqOf (kindFits)                              igloo's `pq`; from.host = [ { pushed = F ({ user, ... }: …); } ]
#   closure       closureOver (lowerClassClosures, past isDenClosure; pattern "host,user?")
#                                                               igloo's `seenPar2`, written by `par2.nixos = F ({ host, user ? null, ... }: …)`
#   f2            denModFor -> keyed (the v0 F2 silent case)     igloo's declared option `seenDf2` (types.str, no default) written by
#                                                               `rdG.nixos = F ({ dflt ? "D", ... }: …)`: whether the config gained
#                                                               `__functor`/`__functionArgs`, the value, and its definition files (the key)
#   shape         none: the input's own shape (builtins vs lib on F)
{ h, corePath, cell, form }:
let
  r = h.r;
  np = h.np;
  A = r.aspects; M = r.merge; R = r.rules; Dl = r.delivery; B = r.bind; H = r.identity.hashIdentity;
  sys = "x86_64-linux";
  F = f: if form == "functor" then np.setFunctionArgs f (np.functionArgs f) else if form == "lambda" then f else throw "form";
  # terminalOf is adapted from Gen (github:sini/gen be8c308e, flakeModules/default.nix `terminalOf`), MIT-licensed;
  # Gen's copyright and permission notice is reproduced in LICENSE.
  terminalOf = record: args:
    let
      peerKeys = builtins.attrNames args.extent;
      a = record.adapter { inherit (args) extent extraModules; peersOf = _: peerKeys; marksOf = _: [ ]; engine = r.scope; readerId = args.name; };
    in a.wrapUnit (a.bindFormals args.bindings args.modules) [ ];
  lightInst = { modules, ... }: np.evalModules { modules = modules ++ [
    { config._module.freeformType = np.types.lazyAttrsOf np.types.raw;
      options.users.users = np.mkOption { type = np.types.attrsOf (np.types.lazyAttrsOf np.types.raw); default = { }; }; }
    ] ++ (c.extraModules or [ ]); };
  hmStub = { lib, ... }: { options.home-manager.users = lib.mkOption { default = { };
    type = lib.types.attrsOf (lib.types.submoduleWith { modules = [ { config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw; } ]; }); }; };
  hostsDecl.${sys}.igloo = { instantiate = lightInst; users = { tux = { }; }; };
  # a channel's elements, with any non-string element named by its type (a functor attrset is not JSON-serialisable)
  shape = xs: map (x: if builtins.isString x then x else "<non-string ${builtins.typeOf x}${if builtins.isAttrs x && x ? __functor then " functor" else ""}>") xs;
  cells = {
    isDen = { aspects = { igloo = { includes = [ "par" ]; }; par.nixos = F ({ host, ... }: { seenPar = "par-${host.name}"; }); tux = { }; }; };
    denMod = { aspects = { igloo = { includes = [ "rdF" ]; }; rdF.nixos = F ({ dflt ? "D", ... }: { seenDf = dflt; }); tux = { }; }; };
    resolve = { aspects = { igloo = { ports = F ({ host, ... }: "p-${host.name}"); nixos = { ports, ... }: { seenPorts = shape ports; }; }; tux = { }; };
      channelsDecl = { ports.description = "p"; }; };
    attrArgs = { aspects = { igloo = { pb = "B"; pa = F ({ pb, ... }: "saw-${builtins.concatStringsSep "," pb}"); nixos = { pa, ... }: { seenPa = shape pa; }; }; tux = { }; };
      channelsDecl = { pa.description = "a"; pb.description = "b"; }; };
    attrCyc = { aspects = { igloo = { pa = F ({ pb, ... }: "a"); pb = F ({ pa, ... }: "b"); nixos = { pa, ... }: { seenPa = shape pa; }; }; tux = { }; };
      channelsDecl = { pa.description = "a"; pb.description = "b"; }; };
    fromOf = { aspects = { igloo = { pg = "h"; nixos = { pg, ... }: { seenPg = shape pg; }; }; tux = { pg = "src-tux"; }; };
      channelsDecl = { pg = { description = "g"; from.host = [ (F ({ host, ... }: "members")) ]; }; }; };
    firesPush = { aspects = { igloo = { pf = "h"; }; tux = { user = { pf, ... }: { seenPf = shape pf; }; }; };
      channelsDecl = { pf = { description = "f"; from.user = [ "host" ]; from.host = [ (F ({ host, ... }: { pushed = { user, ... }: ({ host, ... }: true); })) ]; }; }; };
    closure = { aspects = { igloo = { includes = [ "par2" ]; }; par2.nixos = F ({ host, user ? null, ... }: { seenPar2 = "par2-${host.name}-${if user == null then "nouser" else user.name}"; }); tux = { }; }; };
    f2 = { aspects = { igloo = { includes = [ "rdG" ]; }; rdG.nixos = F ({ dflt ? "D", ... }: { seenDf2 = dflt; }); tux = { }; };
      extraModules = [ { options.seenDf2 = np.mkOption { type = np.types.str; }; } ]; };
    reqOf = { aspects = { igloo = { pq = "h"; nixos = { pq, ... }: { seenPq = shape pq; }; }; tux = { pq = "src-tux"; }; };
      channelsDecl = { pq = { description = "q"; from.host = [ { pushed = F ({ user, ... }: ({ host, ... }: true)); } ]; }; }; };
  };
  c = cells.${cell} or (if builtins.elem cell [ "denModX" "shape" ] then cells.denMod else throw "cell ${cell}");
  core = (let f = import corePath; in a: f (builtins.intersectAttrs (builtins.functionArgs f) (a // { graph = r.graph; }))) {
    lib = np;
    inherit A M R Dl B H terminalOf hostsDecl;
    inherit (c) aspects;
    homesDecl = _: { };
    pkgsFor = _: throw "no pkgs in this probe";
    classesDecl = { }; forwardsDecl = [ ];
    hmNixosModule = hmStub;
    channelsDecl = c.channelsDecl or { };
  };
  hc = core.realized.nixos."host/${sys}/igloo".config;
  uc = hc.users.users.tux;
  sample = F ({ dflt ? "D", ports, host, ... }: { });
  reads = {
    isDen = hc.seenPar;
    denMod = hc.seenDf;
    denModX = let o = core.denMod [ "host" "home" "user" ] (F ({ dflt ? "D", ports, ... }: { seenDf = dflt; })); in
      { functionArgs = np.functionArgs o; libIsFunction = np.isFunction o; };
    resolve = hc.seenPorts;
    attrArgs = hc.seenPa;
    attrCyc = hc.seenPa;
    fromOf = hc.seenPg;
    firesPush = uc.seenPf;
    reqOf = hc.seenPq;
    closure = hc.seenPar2;
    f2 = let t = builtins.tryEval hc.seenDf2; ho = core.realized.nixos."host/${sys}/igloo".options; in {
      functorKey = hc ? __functor; functionArgsKey = hc ? __functionArgs;
      value = if t.success then t.value else "REFUSED (throw)";
      files = map (d: d.file) ho.seenDf2.definitionsWithLocations; };
    shape = { builtinsIsFunction = builtins.isFunction sample; libIsFunction = np.isFunction sample;
      isAttrs = builtins.isAttrs sample; hasFunctor = builtins.isAttrs sample && sample ? __functor; libFunctionArgs = np.functionArgs sample; };
  };
in { inherit cell form; got = reads.${cell}; }
