# The kernel with core/membership.nix or core/excludes.nix replaced: how the cells read a wrong build of either. `apply`
# seeds one file; every anchor must occur exactly once.
{ h, membership ? "${h.root}/core/membership.nix", excludes ? "${h.root}/core/excludes.nix" }:
let
  b = builtins;
  np = h.np;
  core = "${h.root}/core";
  occurs = a: text: (b.length (b.split (np.escapeRegex a) text) - 1) / 2;
  edit = name: text: e:
    assert np.assertMsg (occurs (b.elemAt e 0) text == 1) "wrong build: anchor occurs ${toString (occurs (b.elemAt e 0) text)} times in ${name}: ${b.elemAt e 0}";
    b.replaceStrings [ (b.elemAt e 0) ] [ (b.elemAt e 1) ] text;
  store = name: text: b.toFile "${name}.nix" (b.unsafeDiscardStringContext text);
  siblings = b.filter (f: np.hasSuffix ".nix" f) (b.attrNames (b.readDir core));
  fileOf = f: { "membership.nix" = "${membership}"; "excludes.nix" = "${excludes}"; }.${f} or "${core}/${f}";
in
{
  # a seeded file stands alone in the store: what it reads beside it is named from core/
  apply = name: edits: file: store name (b.replaceStrings (map (f: "./${f}") siblings) (map (f: "${core}/${f}") siblings) (b.foldl' (edit name) (b.readFile file) edits));
  kernel = store "kernel-membership" (b.replaceStrings (map (f: "./${f}") siblings) (map fileOf siblings) (b.readFile "${core}/kernel.nix"));
}
