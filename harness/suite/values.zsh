#!/usr/bin/env zsh
# values.zsh <keys.json> <out dir> <tree>...: what each listed cell of Den's suite reads and what it expects, per tree.
# It carries no memory cap of its own: run it inside one.
set -u
H=${0:A:h} KEYS=$1 OUT=$2; shift 2
mkdir -p "$OUT"
for t in "$@"; do
  n=${t:t}
  CI="path:$(nix eval --no-write-lock-file --raw "git+file://$t#lib.denMain")?dir=templates/ci"
  nix-eval-jobs --meta --flake "$CI#tests" --override-input den "git+file://$t" --workers 4 --max-memory-size 2048 \
    --select "(let f = $(<$H/values.nix); in f (builtins.fromJSON ''$(<$KEYS)''))" > "$OUT/$n.jsonl" 2> "$OUT/$n.err"
  print "$n rc $? rows $(wc -l < "$OUT/$n.jsonl")"
done
