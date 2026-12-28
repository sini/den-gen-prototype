# The harness's one loader: Gen from the flake's `gen` input (the hub's applied roster), nixpkgs lib from the flake's
# `nixpkgs` input, and the core's formals built from them. Every cell file takes this record; none fetches or names a
# path of its own.
{ gen, nixpkgs, self }:
let
  r = gen.lib.roster;
  np = import (nixpkgs + "/lib");
  b = builtins;
in
rec {
  inherit r np;
  nixpkgsPath = nixpkgs;
  cores = {
    den-core = self + "/core/den-core.nix";
    qk3d-keying = self + "/core/history/qk3d-keying.nix";
    labels-k4 = self + "/core/variants/labels-k4.nix";
  };
  # The Gen members the core takes, by the core's own formal names.
  genArgs = {
    A = r.aspects;
    M = r.merge;
    R = r.rules;
    Dl = r.delivery;
    B = r.bind;
    H = r.identity.hashIdentity;
  };
  # gen-delivery's terminal record, applied to one unit (the adapter of the record the core hands over).
  # terminalOf is adapted from Gen (github:sini/gen be8c308e, flakeModules/default.nix `terminalOf`), MIT-licensed;
  # Gen's copyright and permission notice is reproduced in LICENSE.
  terminalOf =
    record: args:
    let
      peerKeys = b.attrNames args.extent;
      a = record.adapter {
        inherit (args) extent extraModules;
        peersOf = _: peerKeys;
        marksOf = _: [ ];
        engine = r.scope;
        readerId = args.name;
      };
    in
    a.wrapUnit (a.bindFormals args.bindings args.modules) [ ];
  # Apply a core file to the formals it declares (and only those), with Gen's graph supplied.
  applyCore =
    corePath: args:
    let
      f = import corePath;
    in
    f (b.intersectAttrs (b.functionArgs f) (args // { graph = r.graph; }));

  # An INSTRUMENTED copy of a core: one extra export, `__probe`, inserted before the core's own result attributes.
  # It is the only difference, asserted: the anchor must occur exactly once, and stripping the inserted line gives
  # the core's text back byte for byte.
  probeLine = "  __probe = { inherit memberships routes elementsAt lowered; occ = projected.occurrenceIds; deliveredMods = delivered; contribs = lib.genAttrs scopes (s: map (k: k.where) (if channelsDecl ? ports then contributionsOf s \"ports\" else [ ])); eids = builtins.mapAttrs (_: n: n.elementIds) projected.nodes; instancesV = instances.vertices; instantiatesI = instances.instantiates; nodeIdOf = facts.nodeIdOf; };\n";
  instrument =
    name: corePath:
    let
      text = b.readFile corePath;
      anchor = "\nin\n{\n  inherit outputs realized ";
      parts = b.split (np.escapeRegex anchor) text;
      count = (b.length parts - 1) / 2;
      out = b.replaceStrings [ anchor ] [ "\nin\n{\n${probeLine}  inherit outputs realized " ] text;
    in
    assert np.assertMsg (count == 1) "instrument: anchor occurs ${toString count} times in ${name}";
    assert np.assertMsg (b.replaceStrings [ probeLine ] [ "" ] out == text) "instrument: not a one-line insertion";
    b.toFile "${name}-instrumented.nix" (b.unsafeDiscardStringContext out);
}
