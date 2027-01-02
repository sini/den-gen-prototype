#!/usr/bin/env zsh
# cells.zsh <outdir> <root attr, `cells`> <regex>, in one admitted memory scope; evaluates every matching .#<root>.<group>.<tag>
D=$1 ROOT=$2 PAT=$3; F=${FLAKE:-${0:A:h:h}}; mkdir -p $D
nix eval --no-write-lock-file --json "$F#$ROOT" --apply 'c: builtins.concatLists (builtins.attrValues (builtins.mapAttrs (g: v: map (t: "${g}.${t}") (builtins.attrNames v)) c))' > $D/list.json 2> $D/list.err || { tail -20 $D/list.err; exit 2 }
jq -r --arg p "$PAT" '.[]|select(test($p))' $D/list.json > $D/tags
print "tags $(wc -l < $D/tags)"
export D F ROOT
xargs -P ${WORKERS:-4} -I{} zsh -c 'g=${1%%.*}; t=${1#*.}; mkdir -p $D/$g; nix eval --no-write-lock-file --json "$F#$ROOT.$g.\"$t\"" > $D/$g/$t.json 2> $D/$g/$t.err; print $? > $D/$g/$t.rc' _ {} < $D/tags
print "read $(find $D -name "*.rc" | wc -l)"
