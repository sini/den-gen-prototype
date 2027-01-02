#!/usr/bin/env zsh
# run.zsh <new outdir> [previous outdir] [suite] [select.json]: Den's own test suite on this repository's entry point, inside one
# admitted memory scope. A cell passes when its value equals what Den expects, or it fails with the very message Den
# expects (that half is read by nix-unit, never by "it threw").
# No total unless the evaluator ended with 0 and its names are those of inventory/<den rev>.tsv, each once (inventory.py);
# else exit 3, the names printed, the files kept.
set -u
export PYTHONDONTWRITEBYTECODE=1
R=${0:A:h}; ROOT=${R:h:h}; OUT=$1 PREV=${2:-} SUITE=${3:-} SHARD=${4:-}; mkdir -p $OUT
[[ ! -e $OUT/eval.jsonl && ! -e $OUT/summary.json ]] || { print -u2 "$OUT has been used"; exit 2 }
REV=$(python3 -c "import sys; sys.path.insert(0, sys.argv[1]); import inventory; print(inventory.den_rev(sys.argv[2]))" $R $ROOT) || exit 2
# a shard is a JSON file { "<suite>": true | ["<group>", ...] }
SELECT=$(<$R/tag.nix)
if [[ -n $SHARD ]]; then
  SELECT="all: ($SELECT) (builtins.mapAttrs (k: v: if v == true then all.\${k} else builtins.intersectAttrs (builtins.listToAttrs (map (name: { inherit name; value = null; }) v)) all.\${k}) (builtins.fromJSON $(python3 -c 'import json,sys; print(json.dumps(open(sys.argv[1]).read()))' $SHARD)))"
fi
CI="path:$(nix eval --no-write-lock-file --raw "git+file://$ROOT#lib.denMain")?dir=templates/ci"
[[ $CI == path:/nix/store/* ]] || { print -u2 "no Den source"; exit 2 }
# one copy of the tree for the whole run: a worker that restarts must not read a later edit
DEN=${DEN:-path:$(nix flake archive --json "git+file://$ROOT" | python3 -c 'import json,sys; print(json.load(sys.stdin)["path"])')}
print "den $DEN"
nix-eval-jobs --flake "$CI#tests${SUITE:+.$SUITE}" --override-input den "$DEN" --workers ${WORKERS:-4} --max-memory-size 2048 \
  --force-recurse --select "$SELECT" > $OUT/eval.jsonl 2> $OUT/eval.err
rc=$?; print $rc > $OUT/eval.rc
print "eval rc $rc rows $(wc -l < $OUT/eval.jsonl)"
python3 $R/inventory.py rows $OUT $REV "$SUITE" "$SHARD" || { tail -30 $OUT/eval.err; exit 3 }
python3 $R/verify.py $OUT "$DEN" "$SUITE" "$CI" || exit 2
: > $OUT/verify-err.out; : > $OUT/verify-err.err
if [[ -s $OUT/verify-cells.txt ]]; then
  nix flake lock "path:$OUT/verify-flake" 2> $OUT/verify-lock.err || { tail $OUT/verify-lock.err; exit 2 }
  nix-unit --flake "path:$OUT/verify-flake#tests" > $OUT/verify-err.out 2> $OUT/verify-err.err
  print $? > $OUT/checker.rc
fi
python3 $R/tally.py $OUT "$PREV" $REV "$SUITE" "$SHARD"
