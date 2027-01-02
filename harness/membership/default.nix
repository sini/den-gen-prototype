# The membership cells as harness cells: each as written and with every includes list reversed (`flipped-*`), one arm per
# wrong build (all cells at once: at least one must read otherwise; the build itself is forced first, so an edit that fails is
# an error and not a red reading), and the refusals, whose messages are in
# harness/refusals.json.
{ h }:
let
  np = h.np;
  cells = args: import ./cells.nix ({ inherit h; } // args);
  isCell = v: builtins.isAttrs v && v ? pass;
  read = c: { expr = c.got; expected = c.want; };
  named = prefix: c: np.mapAttrs' (n: v: np.nameValuePair "${prefix}${n}" (read v)) (np.filterAttrs (_: isCell) c);
  arm = c: let all = np.filterAttrs (_: isCell) c; in {
    expr = builtins.mapAttrs (_: v: (builtins.tryEval (builtins.deepSeq v.got v.pass)) == { success = true; value = true; }) all;
    expected = builtins.mapAttrs (_: _: true) all;
  };
  m = import ./mutants.nix { inherit h; };
  built = cells { };
  removed = form: kind: import ./removed.nix { inherit h form kind; };
  removedCells = np.listToAttrs (np.concatMap (form: map (kind:
    np.nameValuePair "refuse-removed-${form}-${kind}" (removed form kind)
  ) [ "nil" "empty" "one" "many" "fn" ]) [ "direct" "included" "placed" "nested" "fn" "returned" "deep" ]);

in
named "" built
// removedCells
// { removed-lazy = { expr = map (f: removed f "fn") [ "ok" "lazy" "off" ]; expected = [true true true]; }; }
// import ./actor-cells.nix { inherit h; }
// import ./registry.nix { inherit h; }
// named "flipped-" (cells { flip = true; })
// np.mapAttrs' (n: p: np.nameValuePair "arm-${n}" (builtins.seq (builtins.readFile p) (arm (cells { membershipPath = p; })))) m.membership
// np.mapAttrs' (n: p: np.nameValuePair "arm-${n}" (builtins.seq (builtins.readFile p) (arm (cells { excludesPath = p; })))) m.excludes
// np.mapAttrs' (n: v: np.nameValuePair "refuse-${n}" v) built.raw
