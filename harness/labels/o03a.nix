# O03a cells: definition labels on a REAL nixosSystem (nixpkgs nixos/lib/eval-config.nix from the flake input), on the
# core `corePath`.
#   P1 a named aspect's static class value; P2 a class value that is a function of `host`;
#   P3 a nested aspect's static class value; P4 two aspects' `user`-class values for one member;
#   P5 a host value beside the member's user-class value at users.users.tux.
{ h, corePath, conflict ? "none" }:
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
  aspects = {
    igloo = {
      nixos = { networking.hostName = "from-igloo"; } // np.optionalAttrs (conflict == "p5") { users.users.tux.description = "from-host"; };
      includes = [ "other" "param" "monitoring/exporter" ];
    };
    other.nixos = np.optionalAttrs (conflict == "p1") { networking.hostName = "from-other"; } // { time.timeZone = "UTC"; };
    param.nixos = { host, ... }: { networking.domain = "param-${host.name}"; };
    monitoring.exporter.nixos = { networking.domain = if conflict == "p2" then "from-nested" else "param-igloo"; };
    tux = { user.description = "from-tux"; includes = [ "tuxextra" ]; };
    tuxextra.user = np.optionalAttrs (conflict == "p4") { description = "from-tuxextra"; };
  };
  core = (let f = import corePath; in x: f (b.intersectAttrs (b.functionArgs f) (x // { graph = r.graph; }))) {
    lib = np;
    inherit A M R Dl B H terminalOf hostsDecl aspects;
    homesDecl = _: { };
    pkgsFor = _: throw "no pkgs in this fixture";
    classesDecl = { };
    forwardsDecl = [ ];
  };
  sys = core.outputs.nixosConfigurations.igloo;
  try = v: let t = b.tryEval (b.deepSeq v v); in if t.success then t.value else "THROW";
  files = o: map (d: d.file) o.definitionsWithLocations;
in
{
  # the structured read (conflict = "none"): each option's definition labels, and the values
  labels = {
    hostName = try (files sys.options.networking.hostName);
    domain = try (files sys.options.networking.domain);
    timeZone = try (files sys.options.time.timeZone);
  };
  values = {
    hostName = try sys.config.networking.hostName;
    domain = try sys.config.networking.domain;
    tux = try sys.config.users.users.tux.description;
  };
  isNixosSystem = try (sys ? _type || sys.config ? system && sys.config.system ? build);
  # the uncaught reads, one per conflict arm
  raw = {
    p1 = sys.config.networking.hostName;
    p2 = sys.config.networking.domain;
    p4 = sys.config.users.users.tux.description;
    p5 = sys.config.users.users.tux.description;
  };
}
