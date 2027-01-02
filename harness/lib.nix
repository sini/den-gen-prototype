# The harness's one loader: Gen from the flake's `gen` input (the hub's applied roster), nixpkgs lib from the flake's
# `nixpkgs` input, and the core's formals built from them. Every cell file takes this record; none fetches or names a
# path of its own.
{ gen, nixpkgs, home-manager, self, denMain ? null }:
let
  r = gen.lib.roster;
  np = import (nixpkgs + "/lib");
  b = builtins;
in
rec {
  inherit r np self;
  nixpkgsPath = nixpkgs;
  # Den's shipped surface, the comparison of the battery cells
  denSrc = denMain;
  # the repository, for the kernel files a cell imports
  root = self;
  cores = {
    den-core = self + "/core/den-core.nix";
    qk3d-keying = self + "/core/history/qk3d-keying.nix";
    labels-k4 = self + "/core/variants/labels-k4.nix";
  };
  # The real systems a fleet is realized with: nixpkgs' nixosSystem and home-manager's two entry points.
  nixosSystem = { modules, ... }: import (nixpkgs + "/nixos/lib/eval-config.nix") { system = null; inherit modules; };
  hmLib = import (home-manager + "/lib") { lib = np; };
  hmNixosModule = home-manager + "/nixos";
  pkgsFor = system: nixpkgs.legacyPackages.${system};
  # the same, as the native kernel takes them (core/kernel.nix `env`)
  env = {
    inherit nixosSystem pkgsFor;
    inherit (hmLib) homeManagerConfiguration;
    homeManagerModules.nixos = hmNixosModule;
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
  terminalOf = import ./../core/terminal.nix { inherit (r) scope; };
  # Apply a core file to the formals it declares (and only those), with Gen's graph supplied.
  applyCore =
    corePath: args:
    let
      f = import corePath;
    in
    f (b.intersectAttrs (b.functionArgs f) (args // { graph = r.graph; }));

  # A seeded mutant of a file that imports nothing: one exact replacement, which must match once.
  seed =
    name: file: from: to:
    let
      text = b.readFile file;
      n = (b.length (b.split (np.escapeRegex from) text) - 1) / 2;
    in
    assert np.assertMsg (n == 1) "seed ${name}: the text occurs ${toString n} times";
    b.toFile "${name}.nix" (b.unsafeDiscardStringContext (b.replaceStrings [ from ] [ to ] text));

  # The same for one file of core/, whose files import each other: every other file is the directory's own. The result is
  # kernel.nix, reading the seeded file where another one was seeded.
  seedTree =
    name: dir: file: from: to:
    let
      text = b.readFile (dir + "/${file}");
      n = (b.length (b.split (np.escapeRegex from) text) - 1) / 2;
      others = b.filter (f: np.hasSuffix ".nix" f && f != file) (b.attrNames (b.readDir dir));
    in
    assert np.assertMsg (n == 1) "seed ${name}: the text occurs ${toString n} times";
    let
      # a file in the store reads what stands beside core/ from the root
      rooted = b.replaceStrings [ " ../" "(../" ] [ " ${b.dirOf (toString dir)}/" "(${b.dirOf (toString dir)}/" ];
      textOf = np.genAttrs (others ++ [ file ]) (f: b.readFile (dir + "/${f}"));
      # (compared, not matched: a regular expression over kernel.nix overflows Determinate's stack)
      reads = np.mapAttrs (f: t: b.filter (g: g != f && b.replaceStrings [ "./${g}" ] [ "" ] t != t) (b.attrNames textOf)) textOf;
      # a file is written anew where the seeded one is read from it, however far down; every other stands by its path in this
      # source ("${dir}" would copy core/ alone, and what stands beside it would be missing)
      reaches = np.mapAttrs (f: gs: f == file || b.any (g: reaches.${g}) gs) reads;
      built = np.mapAttrs (
        f: t:
        if !reaches.${f} then
          "${toString dir}/${f}"
        else
          b.toFile "${name}-${f}" (
            rooted (
              b.replaceStrings (map (g: "./${g}") reads.${f}) (map (g: built.${g}) reads.${f}) (
                b.unsafeDiscardStringContext (if f == file then b.replaceStrings [ from ] [ to ] t else t)
              )
            )
          )
      ) textOf;
    in
    built."kernel.nix";

  # An INSTRUMENTED copy of a core: one extra export, `__probe`, inserted before the core's own result attributes.
  # It is the only difference, asserted: the anchor must occur exactly once, and stripping the inserted line gives
  # the core's text back byte for byte.
  probeLine = "  __probe = { inherit memberships routes elementsAt lowered; occ = projected.instanceIds; deliveredMods = delivered; contribs = lib.genAttrs scopes (s: map (k: k.where) (if channelsDecl ? ports then contributionsOf s \"ports\" else [ ])); eids = builtins.mapAttrs (_: n: n.elementIds) projected.nodes; instancesV = instances.vertices; instantiatesI = instances.instantiates; nodeIdOf = facts.nodeIdOf; };\n";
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
