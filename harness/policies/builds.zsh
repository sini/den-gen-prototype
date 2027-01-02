# builds.zsh <fixture flake with cells/target.nix> <tree>: how often a builder runs, by effect: each run says BUILD. One target is built once,
# whoever asks for it and under however many names; a cell that could not be read is an error, never a count of nothing.
f=${1:a}; t=${2:a}; NIX=${NIX:-nix}; bad=0; e=$(mktemp)
typeset -A owed=(target.alone 1 target.alias-of-many 1 target.everywhere 1 target.home-twice 1 target.home-pkgs 2 part.side-by-side 1 part.whole-used 1 part.args-used 1 part.above-and-below 1)
for c in ${(ko)owed}; do
  if ! $NIX eval --no-write-lock-file --override-input den path:$t "path:$f#tests.$c.expr" --json >/dev/null 2>$e; then print "NOT MEASURED $c: $(grep 'error:' $e | tail -1)"; bad=1; continue; fi
  n=$(grep -c '^trace: BUILD$' $e)
  if [[ $n == $owed[$c] ]]; then print "right $c $n"; else print "WRONG $c owed $owed[$c] | counted $n"; bad=1; fi
done
rm $e; exit $bad
