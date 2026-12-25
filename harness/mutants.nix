# Seeded mutants of the cores: each is a core with exactly ONE site taken back to an earlier form, built at evaluation
# time from the core files themselves (nothing is copied). They are the red arms of the cells: a cell that stays green
# on its site's mutant does not discriminate.
#   keying-revert   den-core with `keyed` reading arguments through builtins.isFunction / builtins.functionArgs
#                   again (the pre-fix form): the red arm of harness/keying.
#   site-<s>        den-core with one sibling site's line(s) taken from core/history/qk3d-keying.nix (the builtins
#                   form), for s in the eight sites; site-denModWrap restores `lib.setFunctionArgs m` (the wrapper
#                   that forwards the functor itself): the red arms of harness/sites.
#   k4-seed         labels-k4 with the nested-label rule restored to labelling every non-class key, recursion
#                   skipping only `structural` keys: the red arm of the K4 channel and settings cells.
#   k4-norec        labels-k4 with the nested-label recursion disabled: the red arm of the depth-2 `deep` cell.
# Every edit is an exact string replacement that must match exactly once, and the result must differ from its core.
{ h }:
let
  b = builtins;
  np = h.np;
  lines = p: np.splitString "\n" (b.readFile p);
  once =
    name: text: from: to:
    let
      n = (b.length (b.split (np.escapeRegex from) text) - 1) / 2;
      out = b.replaceStrings [ from ] [ to ] text;
    in
    assert np.assertMsg (n == 1) "mutant ${name}: the seeded text occurs ${toString n} times";
    assert np.assertMsg (out != text) "mutant ${name}: no change";
    out;
  write = name: text: b.toFile "den-core-mutant-${name}.nix" (b.unsafeDiscardStringContext text);

  # den-core and its predecessor are line-aligned after their banners (each banner ends at the first lineage line)
  body =
    p:
    let
      ls = lines p;
      i = np.lists.findFirstIndex (l: np.hasPrefix "# CROSS-SCOPE CHANNELS 'cand5-qk3d'" l) null ls;
    in
    assert i != null;
    np.drop i ls;
  dc = body h.cores.den-core;
  hk = body h.cores.qk3d-keying;
  dcText = b.readFile h.cores.den-core;
  k4Text = b.readFile h.cores.labels-k4;
  # lines (1-based, in the banner-free body) of each sibling site
  sites = {
    isDenClosure = [ 151 ];
    closureOver = [ 167 ];
    denModFor = [ 209 210 ];
    resolveValue = [ 704 705 ];
    attrArgsOf = [ 713 ];
    reqOf = [ 750 ];
    fromOf = [ 757 ];
    firesPush = [ 783 ];
  };
  siteMutant =
    s: ls:
    b.foldl' (
      t: l:
      let
        from = b.elemAt dc (l - 1);
        to = b.elemAt hk (l - 1);
      in
      assert np.assertMsg (from != to) "mutant site-${s}: line ${toString l} is the same in both cores";
      once "site-${s}" t "\n${from}\n" "\n${to}\n"
    ) dcText ls;
in
{
  keying-revert = write "keying-revert" (
    once "keying-revert" dcText
      "    if lib.isFunction m then lib.setFunctionArgs (a: m a // kv) (lib.functionArgs m) else m // kv;"
      "    if builtins.isFunction m then lib.setFunctionArgs (a: m a // kv) (builtins.functionArgs m) else m // kv;"
  );
  k4-seed = write "k4-seed" (
    once "k4-seed"
      (once "k4-seed" k4Text
        "then keyed k n (denMod v) else if catOf k == null then labelNested \"\${n}/\${k}\" v else v) a0 else a0; in"
        "then keyed k n (denMod v) else labelNested \"\${n}/\${k}\" v) a0 else a0; in"
      )
      "    else if c == null then labelNested \"\${p}/\${k}\" w else w) v else v;"
      "    else if c == \"structural\" then w else labelNested \"\${p}/\${k}\" w) v else v;"
  );
  k4-norec = write "k4-norec" (
    once "k4-norec" k4Text
      "    else if c == null then labelNested \"\${p}/\${k}\" w else w) v else v;"
      "    else if false then labelNested \"\${p}/\${k}\" w else w) v else v;"
  );
}
// np.mapAttrs' (s: ls: np.nameValuePair "site-${s}" (write "site-${s}" (siteMutant s ls))) sites
// {
  site-denModWrap = write "site-denModWrap" (
    once "site-denModWrap" dcText
      "    then lib.setFunctionArgs (a: m a) (lib.filterAttrs advertised (lib.functionArgs m) // { config = true; }) else m;"
      "    then lib.setFunctionArgs m (lib.filterAttrs advertised (lib.functionArgs m) // { config = true; }) else m;"
  );
}
