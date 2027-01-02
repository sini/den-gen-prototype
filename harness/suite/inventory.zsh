#!/usr/bin/env zsh
# inventory.zsh make|check <new scratch dir>: inventory/<den rev>.tsv for the Den commit flake.lock pins, from Den's own
# suite by names alone. `check` makes it again and compares it with the stored file. Run it inside a memory cap.
set -eu -o pipefail
export PYTHONDONTWRITEBYTECODE=1
R=${0:A:h}; ROOT=${R:h:h}; MODE=$1; W=${2:A}
[[ $MODE == (make|check) && ! -e $W ]] || { print -u2 "usage: inventory.zsh make|check <new scratch dir>"; exit 2 }
mkdir -p $W/flake
REV=$(python3 -c "import sys; sys.path.insert(0, sys.argv[1]); import inventory; print(inventory.den_rev(sys.argv[2]))" $R $ROOT)
stored=$R/inventory/$REV.tsv
[[ $MODE == make || -f $stored ]] || { print -u2 "no stored inventory of $REV"; exit 2 }
[[ $MODE == make ]] || cp $stored $W/stored.tsv
DEN=$(nix eval --no-write-lock-file --raw "git+file://$ROOT#lib.denMain")
[[ $DEN == /nix/store/* ]] || { print -u2 "no Den source"; exit 2 }
cp $R/inventory.nix $W/flake/
cat > $W/flake/flake.nix <<NIX
{
  inputs = {
    den.url = "path:$DEN";
    ci = { url = "path:$DEN?dir=templates/ci"; inputs.den.follows = "den"; };
  };
  outputs = { ci, ... }: { names = import ./inventory.nix { inherit ci; }; };
}
NIX
nix eval "path:$W/flake#names" --json > $W/names.json 2> $W/names.err || { tail -30 $W/names.err >&2; exit 2 }
python3 $R/inventory.py write $REV $W/names.json
if [[ $MODE == check ]]; then
  rc=0; cmp $W/stored.tsv $stored || rc=$?
  cp $stored $W/made.tsv; cp $W/stored.tsv $stored
  (( rc == 0 )) || { print -u2 "inventory of $REV differs from a fresh reading: $W/made.tsv"; exit 1 }
  print "inventory of $REV: as stored"
fi
