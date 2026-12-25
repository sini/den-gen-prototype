# keying unit cells. `keyed` and `denModFor` are READ OUT OF THE CORE FILE UNDER TEST (corePath), not copied, so the
# same cells run against any core that carries the two bindings.
# Each cell: { expect; got; pass; kind }. kind = "fix" (red before the keying fix, green after) or "ctl" (green on both).
{ h, corePath }:
let
  lib = h.np;
  lines = lib.splitString "\n" (builtins.readFile corePath);
  idxOf = prefix: let hits = builtins.filter (i: lib.hasPrefix prefix (builtins.elemAt lines i)) (lib.range 0 (builtins.length lines - 1)); in
    assert builtins.length hits == 1; builtins.head hits;
  # a binding is exactly two lines in this file: the head line and the continuation ending in `;`
  binding = prefix: let i = idxOf prefix; l2 = builtins.elemAt lines (i + 1); in
    assert lib.hasSuffix ";" l2; "${builtins.elemAt lines i}\n${l2}";
  keyedSrc = binding "  keyed = k: n: m:";
  denModForSrc = binding "  denModFor = d: m:";
  # the two bindings, verbatim, in a function file of their own (the shape extract.zsh wrote in the original
  # harness); the assertion re-checks that the extracted text is byte-present in the core under test
  extractedPath = builtins.toFile "den-core-keyed-extract.nix" (builtins.unsafeDiscardStringContext (lib.concatStringsSep "\n" [
    "{ lib, channelNames }:" "let" "  advertised = n: hasDefault: !hasDefault || builtins.elem n channelNames;"
    keyedSrc denModForSrc "in { inherit keyed denModFor; }" ]) + "\n");
  extractedSrc = builtins.readFile extractedPath;
  extracted = assert lib.hasInfix keyedSrc extractedSrc && lib.hasInfix denModForSrc extractedSrc;
    import extractedPath { inherit lib; channelNames = [ "ports" ]; };
  inherit (extracted) keyed denModFor;
  D = [ "host" "home" "user" ];
  denMod = denModFor D;

  base = { config._module.args.ports = [ "p" ];
    options.l = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
    options.s = lib.mkOption { type = lib.types.str; default = "unset"; }; };
  evalOf = ms: lib.evalModules { modules = [ base ] ++ ms; };
  lOf = ms: (evalOf ms).config.l;
  filesOf = opt: ms: lib.sort lib.lessThan (map (d: d.file) (evalOf ms).options.${opt}.definitionsWithLocations);
  try = v: let t = builtins.tryEval (builtins.deepSeq v v); in if t.success then t.value else "REFUSED (throw)";

  # a channel reader with no Den formal: denMod returns a FUNCTOR (lib.setFunctionArgs), the defect's input
  fnBody = tag: { ports, ... }: { l = [ tag ]; };
  # an ordinary function (a lambda) handed to keyed directly, not through denMod
  lamBody = tag: { config, ... }: { l = [ tag ]; };
  attrBody = tag: { l = [ tag ]; };
  K = k: n: m: keyed k n m;
  functor = n: tag: K "nixos" n (denMod (fnBody tag));
  lambda = n: tag: K "nixos" n (lamBody tag);
  attrs = n: tag: K "nixos" n (denMod (attrBody tag));
  strFn = n: v: K "nixos" n (denMod ({ ports, ... }: { s = v; }));
  listFn = n: v: K "nixos" n (denMod ({ ports, ... }: { l = [ v ]; }));

  cell = kind: expect: got: { inherit kind expect got; pass = expect == got; };
in rec {
  inputShape = { denModOutput_builtinsIsFunction = builtins.isFunction (denMod (fnBody "x")); denModOutput_libIsFunction = lib.isFunction (denMod (fnBody "x"));
    denModOutput_isAttrs = builtins.isAttrs (denMod (fnBody "x")); keyedLine = builtins.elemAt (lib.splitString "\n" keyedSrc) 1; };
  cells = {
    # same origin (one key) delivered twice -> ONE copy
    U1_functor_sameKey_twice   = cell "fix" [ "fn" ] (lOf [ (functor "tux" "fn") (functor "tux" "fn") ]);
    U2_lambda_sameKey_twice    = cell "ctl" [ "lam" ] (lOf [ (lambda "tux" "lam") (lambda "tux" "lam") ]);
    U3_attrset_sameKey_twice   = cell "ctl" [ "attr" ] (lOf [ (attrs "tux" "attr") (attrs "tux" "attr") ]);
    # distinct origins (two members, two keys), identical content -> TWO copies (the fix must not over-dedup)
    U4_functor_twoMembers      = cell "ctl" [ "fn" "fn" ] (lOf [ (functor "tux" "fn") (functor "alice" "fn") ]);
    U5_lambda_twoMembers       = cell "ctl" [ "lam" "lam" ] (lOf [ (lambda "tux" "lam") (lambda "alice" "lam") ]);
    U6_attrset_twoMembers      = cell "ctl" [ "attr" "attr" ] (lOf [ (attrs "tux" "attr") (attrs "alice" "attr") ]);
    # two distinct classes of one aspect: distinct keys
    U7_functor_twoClassKeys    = cell "ctl" [ "fn" "fn" ] (lOf [ (functor "tux" "fn") (K "homeManager" "tux" (denMod (fnBody "fn"))) ]);
    # source-occurrence evidence at the module system: definitionsWithLocations
    E1_functor_sameKey_files   = cell "fix" [ "den:nixos@tux" ] (filesOf "l" [ (functor "tux" "fn") (functor "tux" "fn") ]);
    E2_functor_twoMembers_files = cell "fix" [ "den:nixos@alice" "den:nixos@tux" ] (filesOf "l" [ (functor "tux" "fn") (functor "alice" "fn") ]);
    E3_lambda_twoMembers_files = cell "ctl" [ "den:nixos@alice" "den:nixos@tux" ] (filesOf "l" [ (lambda "tux" "lam") (lambda "alice" "lam") ]);
    # receiver-local merge: collection concatenation (listOf) keeps both members' values; files name the producers
    # (the concatenation order is the module system's; the cell reads the multiset, sorted)
    M1_listOf_twoMembers_value = cell "ctl" [ "src-alice" "src-tux" ] (lib.sort lib.lessThan (lOf [ (listFn "tux" "src-tux") (listFn "alice" "src-alice") ]));
    M1_listOf_twoMembers_files = cell "fix" [ "den:nixos@alice" "den:nixos@tux" ] (filesOf "l" [ (listFn "tux" "src-tux") (listFn "alice" "src-alice") ]);
    # receiver-local merge: types.str is an equality check. Differing -> the merge refuses (message: phase err file);
    # equal -> ONE value, while the definitions still name TWO producers
    M2_str_twoMembers_differ   = cell "ctl" "REFUSED (throw)" (try (evalOf [ (strFn "tux" "src-tux") (strFn "alice" "src-alice") ]).config.s);
    M3_str_twoMembers_equal_value = cell "ctl" "same" ((evalOf [ (strFn "tux" "same") (strFn "alice" "same") ]).config.s);
    M3_str_twoMembers_equal_files = cell "fix" [ "den:nixos@alice" "den:nixos@tux" ] (filesOf "s" [ (strFn "tux" "same") (strFn "alice" "same") ]);
    # same origin twice on types.str: one definition after dedup, naming its producer
    M4_str_sameKey_twice_files = cell "fix" [ "den:nixos@tux" ] (filesOf "s" [ (strFn "tux" "same") (strFn "tux" "same") ]);
  };
  # unguarded reads, for the message text (each its own eval in the phase)
  raw = {
    strDiffer = (evalOf [ (strFn "tux" "src-tux") (strFn "alice" "src-alice") ]).config.s;
  };
  summary = let cs = builtins.attrValues cells; in {
    total = builtins.length cs; pass = builtins.length (builtins.filter (c: c.pass) cs);
    failing = builtins.attrNames (lib.filterAttrs (_: c: !c.pass) cells);
  };
}
