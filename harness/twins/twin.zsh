# twin.zsh <probe.nix> [den|one]: each cell of a probe file (written like a file of Den's suite, `flake.tests.<suite>.<cell>`)
# as Den and as this checkout read it, inside one admitted scope. For what Den's own suite does not ask: `expected` is what
# Den reads, and each arm says whether it reads that. TRACE=1 shows the trace of a failing cell.
set -eu
HERE=${0:A:h:h:h}
F=$1
ARMS=(${=2:-den one})
D=$(mktemp -d)
DEN=$(nix eval --no-write-lock-file --raw "git+file://$HERE#lib.denMain")
mkdir $D/ci
rsync -a --chmod=u+w --exclude 'modules/*' $DEN/templates/ci/ $D/ci/
rsync -a --chmod=u+w $DEN/templates/ci/modules/test-support $D/ci/modules/
cp $F $D/ci/modules/probe.nix
G=/run/current-system/sw/bin/grep
READ='c: (if c ? expected then (if c.expr == c.expected then "PASS " else "WRONG ") else "READ ") + builtins.toJSON c.expr'
LIST='t: builtins.concatLists (builtins.attrValues (builtins.mapAttrs (s: v: map (c: s + "." + c) (builtins.attrNames v)) t))'
for a in $ARMS; do
  if [[ $a == den ]]; then src=path:$DEN; else src=git+file://$HERE; fi
  nix eval --no-write-lock-file --override-input den "$src" --json "path:$D/ci#tests" --apply "$LIST" 2>$D/list.err > $D/list || { tail -30 $D/list.err; continue }
  for c in $(jq -r '.[]' $D/list); do
    if nix eval --no-write-lock-file --override-input den "$src" ${TRACE:+--show-trace} --raw "path:$D/ci#tests.$c" --apply "$READ" > $D/out 2> $D/err; then
      print -r -- "$a $c $(<$D/out)"
    else
      sed -i 's/\x1b\[[0-9;]*m//g' $D/err
      print -r -- "$a $c ERR $($G -E 'error: .' $D/err | tail -1 | cut -c1-${CHARS:-400})"
      [[ -z ${TRACE:-} ]] || tail -c ${CHARS:-6000} $D/err
    fi
    $G -E 'evaluation warning' $D/err | $G -v 'entity gets empty aspect' | sort -u | cut -c1-300 || true
  done
done
