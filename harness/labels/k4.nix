# K4 cells: a value under a declared channel or the `settings` facet, driven through the WHOLE core on a real
# nixosSystem (nixpkgs nixos/lib/eval-config.nix from the flake input). The core under test is `corePath`
# (labels-k4, its mutants, or den-core for the label-spelling comparison).
#   channel   igloo.homeDirs = { user = { name = "tux"; }; dirs = [ "a" ]; }   read by a nixos module's `homeDirs` arg
#   nchannel  the same value on a NESTED aspect (monitoring/exporter), the labelNested recursion's own path
#   control   igloo.homeDirs = { dirs = [ "a" ]; }                               no class-named key
#   settings  igloo.settings.user.shell = mkOption { default = "bash"; }        read at the host record's settings
#   nsettings the same declaration on monitoring/exporter
#   provides  igloo.provides.nixos.networking.hostId = "0badf00d", included as `igloo/provides`: a key that
#             gen-aspects classifies as a nested aspect (keyCategory null)
#   deep      igloo.foo.sub.nixos.networking.hostId = "0badf00d", included as `igloo/foo/sub`: a DEPTH-2 nested aspect,
#             labelled only if labelNested recurses
# Every case also reads the nested-aspect label row (networking.domain from monitoring/exporter, P3) and P1's hostName.
{ h, corePath, case }:
let
  b = builtins;
  r = h.r;
  NP = h.nixpkgsPath;
  np = import (NP + "/lib");
  A = r.aspects; M = r.merge; R = r.rules; Dl = r.delivery; B = r.bind; H = r.identity.hashIdentity;
  # terminalOf is adapted from Gen (github:sini/gen be8c308e, flakeModules/default.nix `terminalOf`), MIT-licensed;
  # Gen's copyright and permission notice is reproduced in LICENSE.
  terminalOf = record: args:
    let
      peerKeys = b.attrNames args.extent;
      a = record.adapter { inherit (args) extent extraModules; peersOf = _: peerKeys; marksOf = _: [ ]; engine = r.scope; readerId = args.name; };
    in a.wrapUnit (a.bindFormals args.bindings args.modules) [ ];
  nixosSystem = { modules, ... }: import (NP + "/nixos/lib/eval-config.nix") { system = null; inherit modules; };
  hostsDecl.x86_64-linux.igloo = { instantiate = nixosSystem; users.tux = { }; };
  on = c: np.optionalAttrs (case == c);
  chanVal = { user = { name = "tux"; }; dirs = [ "a" ]; };
  shellDecl = { user.shell = np.mkOption { type = np.types.str; default = "bash"; }; };
  aspects = {
    igloo = {
      nixos = { networking.hostName = "from-igloo"; };
      includes = [ "other" "param" "monitoring/exporter" "reader" ] ++ np.optional (case == "provides") "igloo/provides" ++ np.optional (case == "deep") "igloo/foo/sub";
    } // on "channel" { homeDirs = chanVal; }
      // on "control" { homeDirs = { dirs = [ "a" ]; }; }
      // on "settings" { settings = shellDecl; }
      // on "provides" { provides.nixos.networking.hostId = "0badf00d"; }
      // on "deep" { foo.sub.nixos.networking.hostId = "0badf00d"; };
    other.nixos = { time.timeZone = "UTC"; };
    param.nixos = { host, ... }: { networking.domain = "param-${host.name}"; };
    monitoring.exporter = { nixos = { networking.domain = "param-igloo"; }; }
      // on "nchannel" { homeDirs = chanVal; }
      // on "nsettings" { settings = shellDecl; };
    reader.nixos = { homeDirs, ... }: { environment.variables.K4 = b.toJSON homeDirs; };
    tux = { user.description = "from-tux"; };
  };
  core = (let f = import corePath; in x: f (b.intersectAttrs (b.functionArgs f) (x // { graph = r.graph; }))) {
    lib = np;
    inherit A M R Dl B H terminalOf hostsDecl aspects;
    homesDecl = _: { };
    pkgsFor = _: throw "no pkgs in this fixture";
    classesDecl = { };
    forwardsDecl = [ ];
    channelsDecl.homeDirs = { description = "K4 probe channel"; };
  };
  sys = core.outputs.nixosConfigurations.igloo;
  settingsOf = core.entities."host/x86_64-linux/igloo".settings;
  try = v: let t = b.tryEval (b.deepSeq v v); in if t.success then t.value else "THROW";
  files = o: map (d: d.file) o.definitionsWithLocations;
in
{
  # the channel row: the value a reader receives
  channel = try sys.config.environment.variables.K4;
  # the settings row: the host's settings, as JSON
  settings = try (b.toJSON settingsOf);
  # the provides row: the nested-aspect label on a labelSkip-named key
  provides = try (files sys.options.networking.hostId);
  # the nested-aspect row (P3) and a top-level label (P1), unchanged by construction
  nested = try (files sys.options.networking.domain);
  hostName = try (files sys.options.networking.hostName);
  # uncaught reads, for the message of a THROW
  raw = { settings = b.toJSON settingsOf; channel = sys.config.environment.variables.K4; };
}
