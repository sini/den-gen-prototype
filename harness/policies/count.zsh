# count.zsh <tree>: how often bodies are applied, against what is owed; and how a header is read. Run it inside a memory cap.
# Two hosts: each policy once a host; a function of an aspect once as the tree lists it and once for each reading of its place after that: one
# where policies bring anything. `excludes` and `whole` owed a second reading until nothing that is excluded or brought there can hold a policy:
# the tree's own list says who stands, and the reading decided nothing. With that reading put back, 6 are applied and every place has the same; the ladder of
# twelve steps with two givers each 24 (25 with its first giver). A fleet that could not be read is an error, never a count of nothing.
t=${1:a}; NIX=${NIX:-nix}; bad=0
pre="let f = builtins.getFlake \"path:$t\"; lib = import (f.inputs.nixpkgs + \"/lib\"); u = import $t/harness/policies/unit.nix; in"
typeset -A owed=(plain "fn=4 inRole=2 k0=2 reads=2" excludes "fn=4 inRole=2 k0=2 no=2 reads=2" whole "fn=4 inRole=2 k0=2 reads=2 whole=2" ladder "fn=4 inRole=2 k0=2 reads=2 step=48")
e=$(mktemp)
for arm in plain excludes whole ladder; do
  if ! $NIX eval --impure --json --expr "$pre u.counted { inherit lib; inherit (f.inputs) nixpkgs; arm = \"$arm\"; api = nixpkgs: import $t { inherit nixpkgs; inherit (f.inputs) gen; }; }" >/dev/null 2>$e; then print "NOT MEASURED $arm: $(grep 'error:' $e | tail -1)"; bad=1; continue; fi
  got=$(grep -oE 'APPLIED [A-Za-z0-9]+$' $e | sort | uniq -c | awk '{printf "%s%s=%s", (NR>1?" ":""), $3, $1}')
  if [[ $got == $owed[$arm] ]]; then print "right $arm $got"; else print "WRONG $arm owed $owed[$arm] | counted $got"; bad=1; fi
done
if r=$($NIX eval --impure --json --expr "$pre let h = import $t/harness/lib.nix { inherit (f.inputs) gen nixpkgs home-manager; self = /. + \"$t\"; }; c = u.header { inherit h; }; in builtins.filter (n: c.expr.\${n} != c.expected.\${n}) (builtins.attrNames c.expected)" 2>$e); then
  [[ $r == '[]' ]] && print "right header" || { print "WRONG header $r"; bad=1; }
else print "NOT MEASURED header: $(grep 'error:' $e | tail -1)"; bad=1; fi
rm $e; exit $bad
