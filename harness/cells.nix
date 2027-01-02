# Every evaluation the harness runs, one attribute per evaluation, in groups. Each attribute is evaluated on its
# own (`nix eval --json .#cells.<group>.<tag>`), so one cell's refusal is that cell's reading and never another's.
# The expected readings and the scoring are in harness/score.zsh; this file only names what is evaluated.
#
#   keying  the `to`/keying fixture and unit cells, on den-core (instrumented) and on its keying-revert mutant
#   sites   one cell per sibling `isFunction` site, functor and lambda forms, on den-core, on core/history, and on
#           each site's mutant
#   labels  the K4 label cells and the O03a conflict cells on a real nixosSystem, on the labels-k4 variant, on its two
#           mutants, and on den-core (the label-spelling comparison)
#   acceptance          the 8 cells of the Den fixture on den-core, in three forms
#   kinds, delivery,    the native kernel (core/kernel.nix): entities, what they receive, attributes, and the 8 fixture
#   attributes, fleet   cells as written. Each output is { expr; expected; }; an `arm-*` one must differ
{ h }:
let
  b = builtins;
  np = h.np;
  m = import ./mutants.nix { inherit h; };
  merge = np.foldl' (a: x: a // x) { };

  # keying
  K = import ./keying/cases.nix;
  U = import ./keying/unit-cells.nix;
  kCores = {
    den-core = h.instrument "den-core" h.cores.den-core;
    keying-revert = h.instrument "keying-revert" m.keying-revert;
  };
  kSpecs = [
    [ "A" "none" ]
    [ "B" "none" ]
    [ "B" "twice" ]
    [ "A" "userTrans" ]
    [ "B" "nested" ]
    [ "B" "hop" ]
    [ "B" "occ" ]
  ];
  keying = merge (
    np.mapAttrsToList (
      c: corePath:
      let
        u = U { inherit h corePath; };
      in
      {
        "u-${c}" = removeAttrs u [ "raw" ];
        "uraw-${c}" = u.raw.strDiffer;
        "rawStrD-${c}-B-none" = K {
          inherit h corePath;
          lowering = "B";
          case = "rawStrD";
          variant = "none";
          mergeCells = true;
        };
      }
      // merge (
        map (s: {
          "a7-${c}-${b.elemAt s 0}-${b.elemAt s 1}" = K {
            inherit h corePath;
            lowering = b.elemAt s 0;
            case = "a7";
            variant = b.elemAt s 1;
          };
        }) kSpecs
      )
      # the same shapes with one occurrence's keyed modules delivered a second time (cases.nix `reimport`)
      // merge (
        map (s: {
          "a7ri-${c}-${b.elemAt s 0}-${b.elemAt s 1}" = K {
            inherit h corePath;
            lowering = b.elemAt s 0;
            case = "a7";
            variant = b.elemAt s 1;
            reimport = true;
          };
        }) [ [ "B" "twice" ] [ "A" "userTrans" ] [ "B" "nested" ] ]
      )
      // merge (
        map (va: {
          "mc-${c}-B-${va}" = K {
            inherit h corePath;
            lowering = "B";
            case = "a7";
            variant = va;
            mergeCells = true;
          };
        }) [ "none" "twice" ]
      )
    ) kCores
  );

  # sites
  S = import ./sites/cases.nix;
  sCells = [ "shape" "isDen" "closure" "denMod" "denModX" "f2" "resolve" "attrArgs" "attrCyc" "fromOf" "firesPush" "reqOf" ];
  sCores = {
    den-core = h.cores.den-core;
    qk3d-keying = h.cores.qk3d-keying;
  };
  # each site's mutant, and the cells that read that site
  sMutants = {
    isDenClosure = [ "isDen" "closure" ];
    closureOver = [ "isDen" "closure" ];
    denModFor = [ "denMod" "denModX" "f2" ];
    denModWrap = [ "denMod" "denModX" "f2" ];
    resolveValue = [ "resolve" ];
    attrArgsOf = [ "attrArgs" "attrCyc" ];
    reqOf = [ "reqOf" ];
    fromOf = [ "fromOf" ];
    firesPush = [ "firesPush" ];
  };
  sites =
    merge (
      np.concatLists (
        np.mapAttrsToList (
          c: corePath:
          np.concatMap (
            cell:
            map (form: {
              "${c}-${cell}-${form}" = S { inherit h corePath cell form; };
            }) [ "functor" "lambda" ]
          ) sCells
        ) sCores
      )
    )
    // merge (
      np.concatLists (
        np.mapAttrsToList (
          site: cells:
          map (cell: {
            "mut-${site}-${cell}-functor" = S {
              inherit h cell;
              corePath = m."site-${site}";
              form = "functor";
            };
          }) cells
        ) sMutants
      )
    );

  # labels
  K4 = import ./labels/k4.nix;
  O = import ./labels/o03a.nix;
  lCores = {
    labels-k4 = h.cores.labels-k4;
    den-core = h.cores.den-core;
  };
  k4Cases = [ "channel" "nchannel" "control" "settings" "nsettings" "provides" "deep" ];
  labels =
    merge (
      np.mapAttrsToList (
        c: corePath:
        merge (
          map (case: { "k4-${c}-${case}" = removeAttrs (K4 { inherit h corePath case; }) [ "raw" ]; }) k4Cases
        )
        // merge (
          map (case: { "k4raw-${c}-${case}" = (K4 { inherit h corePath case; }).raw.settings; }) [ "settings" "nsettings" ]
        )
        // { "o03a-${c}-none" = removeAttrs (O { inherit h corePath; }) [ "raw" ]; }
        // merge (
          map (p: { "o03a-${c}-${p}" = (O { inherit h corePath; conflict = p; }).raw.${p}; }) [ "p1" "p2" "p4" "p5" ]
        )
      ) lCores
    )
    // merge (
      map (case: {
        "k4-k4-seed-${case}" = removeAttrs (K4 {
          inherit h case;
          corePath = m.k4-seed;
        }) [ "raw" ];
      }) [ "channel" "nchannel" "control" "settings" "nsettings" ]
    )
    // {
      "k4-k4-norec-deep" = removeAttrs (K4 {
        inherit h;
        corePath = m.k4-norec;
        case = "deep";
      }) [ "raw" ];
    };

  # acceptance: the 8 cells of the Den fixture on a Gen core, one evaluation per (core, form, cell)
  acceptance = merge (
    np.concatLists (
      np.mapAttrsToList (
        c: corePath:
        map (
          form:
          np.mapAttrs' (cell: v: {
            name = "${c}-${form}-${cell}";
            value = v;
          }) (import ./acceptance/representative.nix { inherit h corePath form; })
        ) [ "verbatim" "opened" "rewritten" ]
      ) { inherit (h.cores) den-core; }
    )
  );
in
{
  inherit keying sites labels acceptance;
  # the native kernel's own cells: `arm-*` must read otherwise than its `expected`, every other cell equal to it
  kinds = import ./kernel/kinds.nix { inherit h; };
  userHosts = import ./kernel/user-hosts.nix { inherit h; };
  delivery = import ./kernel/delivery.nix { inherit h; };
  attributes = import ./kernel/attributes.nix { inherit h; };
  # what the kernel took over from the prototype, or used to drop in silence
  surface = import ./kernel/surface.nix { inherit h; };
  ownKinds = import ./kernel/own-kinds.nix { inherit h; };
  # what each node is called, as its author wrote it
  authored = import ./kernel/authored.nix { inherit h; };
  policyContent = import ./kernel/policy-content.nix { inherit h; };
  same = import ./kernel/same.nix { inherit h; };
  # functions a configuration calls, and keys it reserves
  keys = import ./kernel/keys.nix { inherit h; };
  # the fixture in Den's own text, through the entry point
  entry = import ./kernel/entry.nix { inherit h; };
  # policy effects: the Den #868 declarations, scopes, positions and outputs
  effects = np.mapAttrs (_: t: { inherit (t) expr expected; }) (np.filterAttrs (_: t: t ? expr) (import ./effects { inherit h; }));
  # plain-import / with-inputs empty-stub handling + B03 loud-throw controls
  noflake = import ./kernel/noflake.nix { inherit h; };
  # entry-owned `den.lib` helpers (`acceptance`, `nixModule`, `schemaUtil`, `synthesizePolicies`)
  denLibHelpers = import ./kernel/den-lib-helpers.nix { inherit h; };
  # hasAspect and excludes: `refuse-*` must refuse with its message in harness/refusals.json
  membership = import ./membership { inherit h; };
  # the batteries beside Den's own
  batteries = import ./batteries/cells.nix { inherit h; };
  fleet =
    import ./kernel/fleet.nix {
      inherit h;
      kernel = h.root + "/core/kernel.nix";
    }
    # the kernel with nothing provided across entities: the two cells that read it must fail
    // np.mapAttrs' (n: v: np.nameValuePair "arm-${n}" v) (
      np.getAttrs [ "no-override-registry-value" "upward-contribution" ] (
        import ./kernel/fleet.nix {
          inherit h;
          kernel = h.seedTree "kernel-provides-nothing" (h.root + "/core") "kernel.nix"
            "(builtins.filter (k: builds ? \${hostOf k}) userNodes)" "[ ]";
        }
      )
    );
}
