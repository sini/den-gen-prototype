# score.zsh <dir>: score one evaluator's cell outputs. <dir>/<group>/<tag>.{json,err,rc} are written by status/generate
# (one `nix eval --json .#cells.<group>.<tag>` each). Prints one tab-separated line per reading:
#   <group> <name> <role> <verdict> <detail>
# role:    cell     a claim on the core of record (or on the labels-k4 variant, for its own cells): PASS or FAIL
#          control  a reading that must hold on both arms of a pair: PASS or FAIL
#          arm      a seeded mutant's reading of a cell: RED (the cell discriminates) or GREEN (it does not)
#          info     a recorded reading with no expectation (the label-spelling comparison): READ
# Any reading whose output is missing or unreadable is NOMEASURE, never a pass. Exit 0 only when every cell and
# control PASSes, every arm is RED and nothing is NOMEASURE; 2 if anything could not be measured; else 1.
D=${1:?dir}
[[ -d $D/keying && -d $D/sites && -d $D/labels ]] || { print -u2 -r -- "score: no cell outputs under $D"; exit 2; }
typeset -i nom=0 bad=0 rows=0
emit() { # group name role verdict detail
  print -r -- "$1	$2	$3	$4	${5//$'\t'/ }"; (( rows++ ))
  case $4 in NOMEASURE) (( nom++ ));; FAIL|GREEN) (( bad++ ));; esac
}
J() { jq "$@"; }

# ---- keying (the harness/keying cells; den-core is the claim, keying-revert the red arm) ----
K=$D/keying
kcell() { # core name kind file jq-expr detail-expr
  local c=$1 n=$2 k=$3 f=$K/$4 e=$5 r role
  if [[ $c == den-core ]]; then role=cell; elif [[ $k == fix ]]; then role=arm; else role=control; fi
  if [[ ! -s $f ]]; then emit keying "$n@$c" $role NOMEASURE "${4} missing/empty"; return; fi
  J -e "$e" $f > /dev/null 2>&1; r=$?
  case $r in
    0) [[ $role == arm ]] && emit keying "$n@$c" arm GREEN "holds on the mutant" || emit keying "$n@$c" $role PASS "";;
    1) [[ $role == arm ]] && emit keying "$n@$c" arm RED "$(J -c "$6" $f 2>&1 | cut -c1-200)" || emit keying "$n@$c" $role FAIL "$(J -c "$6" $f 2>&1 | cut -c1-200)";;
    *) emit keying "$n@$c" $role NOMEASURE "jq rc=$r on $4";;
  esac
}
ktext() { # core name file : the merge's conflict message names both producers by their definition label
  local c=$1 n=$2 f=$K/$3 role
  [[ $c == den-core ]] && role=cell || role=arm
  if [[ ! -s $f ]]; then emit keying "$n@$c" $role NOMEASURE "$3 missing/empty"; return; fi
  if ! grep -q 'conflicting definition values' $f; then emit keying "$n@$c" $role NOMEASURE "no conflict message in $3"; return; fi
  if grep -q "In \`den:nixos@tux'" $f && grep -q "In \`den:nixos@alice'" $f; then
    [[ $role == arm ]] && emit keying "$n@$c" arm GREEN "holds on the mutant" || emit keying "$n@$c" cell PASS ""
  else
    local got; got=$(grep -o "In \`[^']*'" $f | sort | uniq -c | tr -s ' \n' ' ')
    [[ $role == arm ]] && emit keying "$n@$c" arm RED "$got" || emit keying "$n@$c" cell FAIL "$got"
  fi
}
kcross() { # name stem : no lost contribution between the keying-revert arm (base) and den-core
  local n=$1 s=$2 fb=$K/a7-keying-revert-$2.json fc=$K/a7-den-core-$2.json r
  if [[ ! -s $fb || ! -s $fc ]]; then emit keying "$n" control NOMEASURE "a7 outputs missing for $s"; return; fi
  J -e -n --slurpfile b $fb --slurpfile c $fc 'def same(x; y): (x|keys) == (y|keys) and (x | to_entries | all(.value == "REFUSED (throw)" or y[.key] == .value));
    $b[0].census as $B | $c[0].census as $C | same($B.host; $C.host) and ($B.users|keys) == ($C.users|keys) and ($B.users | keys | all(. as $u | same($B.users[$u]; $C.users[$u])))' > /dev/null 2>&1; r=$?
  case $r in 0) emit keying "$n" control PASS "";; 1) emit keying "$n" control FAIL "census differs";; *) emit keying "$n" control NOMEASURE "jq rc=$r";; esac
}
for C in den-core keying-revert; do
  U=$K/u-$C.json
  if [[ -s $U ]] && J -e '.cells' $U > /dev/null 2>&1; then
    for n in $(J -r '.cells | keys[]' $U); do kcell $C "$n" "$(J -r ".cells.$n.kind" $U)" u-$C.json ".cells.$n.pass" ".cells.$n.got"; done
  else emit keying "unit@$C" cell NOMEASURE "u-$C.json missing or has no cells"; fi
  ktext $C U_raw_strDiffer_message_names_both uraw-$C.err
  ktext $C M2t_core_strDiffer_message_names_both rawStrD-$C-B-none.err
  F=a7-$C
  kcell $C C1_twice_sameOrigin_oneCopy fix $F-B-twice.json '.collideL == ["h","tux","alice"]' '.collideL'
  kcell $C C2_userTrans_markL_oneCopy fix $F-A-userTrans.json '.markL.tux == ["m-tux"]' '.markL.tux'
  kcell $C C3_userTrans_seenUC_x2_not_x1 fix $F-A-userTrans.json '.seenUC.tux == ["src-tux","src-tux"]' '.seenUC.tux'
  kcell $C C3b_nested_markL_oneCopy fix $F-B-nested.json '.markL.tux == ["m-tux"]' '.markL.tux'
  kcell $C C3c_nested_seenUC_x2_not_x1 fix $F-B-nested.json '.seenUC.tux == ["src-tux","src-tux"]' '.seenUC.tux'
  kcell $C C4a_none_A_control ctl $F-A-none.json '.collideL == ["h"] and .markL == {"alice":["m-alice"],"tux":["m-tux"]} and .seenUC == {"alice":["src-alice"],"tux":["src-tux"]}' '[.collideL,.markL,.seenUC]'
  kcell $C C4b_none_B_control ctl $F-B-none.json '.collideL == ["h","tux","alice"] and .markL == {"alice":["m-alice"],"tux":["m-tux"]} and .seenUC == {"alice":["src-alice"],"tux":["src-tux"]}' '[.collideL,.markL,.seenUC]'
  kcell $C C5_twice_twoMembers_twoCopies ctl $F-B-twice.json '([.collideL[]|select(.=="tux")]|length) >= 1 and ([.collideL[]|select(.=="alice")]|length) == 1 and .markL.alice == ["m-alice"] and .seenUC.alice == ["src-alice"]' '[.collideL,.markL]'
  kcell $C C5b_twice_perContext_rdE_both_members ctl $F-B-twice.json '.census.host["seenRdE-tux"] != null and .census.host["seenRdE-alice"] != null' '.census.host|keys'
  kcell $C C7a_twice_occurrence_keeps_both_tux_routes ctl $F-B-twice.json '.srcIds.tux as $t | (.occ.hostCell|map(select(test("^vertex\\[84bb8956\\]\\(den:batteries:user-aspects;formals=host:[0-9a-f]+,user:" + $t + "\\)$") or test("^vertex\\[3d6c7e2c\\]\\(uaTux;formals=host:[0-9a-f]+,user:" + $t + "\\)$")))|length) == 2' '.occ.hostCell'
  kcell $C C7b_userTrans_pool_keeps_both_contributions ctl $F-A-userTrans.json '.contribs["user/x86_64-linux/igloo/tux"]|length == 2' '.contribs'
  kcell $C C8_twice_defs_name_producers fix $F-B-twice.json '[.defs.collideL[].file] == ["den:nixos@igloo","den:nixos@tux","den:nixos@alice"]' '[.defs.collideL[].file]'
  M=mc-$C
  kcell $C M1_listOf_concat_both_members ctl $M-B-none.json '.collideL == ["h","tux","alice"]' '.collideL'
  kcell $C M1f_listOf_defs_name_both fix $M-B-none.json '[.defs.collideL[].file] == ["den:nixos@igloo","den:nixos@tux","den:nixos@alice"]' '[.defs.collideL[].file]'
  kcell $C M2_str_differ_merge_refuses ctl $M-B-none.json '.merged.strD == "REFUSED (throw)"' '.merged'
  kcell $C M3_str_equal_merge_one_value ctl $M-B-none.json '.merged.strE == "same"' '.merged'
  kcell $C M3f_str_equal_defs_still_two_producers fix $M-B-none.json '.defs.strE == [{"file":"den:nixos@tux","value":"same"},{"file":"den:nixos@alice","value":"same"}]' '.defs.strE'
  kcell $C M4f_twice_str_equal_dedup_keeps_producers fix $M-B-twice.json '.defs.strE == [{"file":"den:nixos@tux","value":"same"},{"file":"den:nixos@alice","value":"same"}]' '.defs.strE'
  kcell $C M5_twice_str_differ_still_refuses ctl $M-B-twice.json '.merged.strD == "REFUSED (throw)"' '.merged'
done
kcross C6_noLostContributions_none_A A-none
kcross C6_noLostContributions_none_B B-none
kcross C6_noLostContributions_twice B-twice
kcross C6_noLostContributions_userTrans A-userTrans
kcross C6_noLostContributions_nested B-nested

# ---- sites (one cell per sibling isFunction site: the functor form reads as its lambda control) ----
SD=$D/sites
oc() { # tag -> "V <json .got>" | "E <last error line>" | "NOMEASURE ..."
  local t=$1 rc m v
  [[ -s $SD/$t.rc ]] || { print -r -- "NOMEASURE no rc file"; return; }
  rc=$(< $SD/$t.rc)
  if [[ $rc == 0 ]]; then
    [[ -s $SD/$t.json ]] || { print -r -- "NOMEASURE rc 0, empty json"; return; }
    v=$(J -c '.got' $SD/$t.json 2>/dev/null) || { print -r -- "NOMEASURE jq failed"; return; }
    print -r -- "V $v"
  elif [[ $rc == 1 ]]; then
    m=$(grep -E '^ *error: ' $SD/$t.err | tail -1 | sed -E 's/^ *error: *//' | tr -s '[:space:]' ' ')
    [[ -n $m ]] || { print -r -- "NOMEASURE rc 1, no error line"; return; }
    print -r -- "E $m"
  else print -r -- "NOMEASURE rc $rc"; fi
}
typeset -A muts
muts=( isDen "isDenClosure closureOver" closure "isDenClosure closureOver" denMod "denModFor denModWrap" denModX "denModFor denModWrap"
       f2 "denModFor denModWrap" resolve resolveValue attrArgs attrArgsOf attrCyc attrArgsOf fromOf fromOf firesPush firesPush reqOf reqOf )
for cell in isDen closure denMod denModX f2 resolve attrArgs attrCyc fromOf firesPush reqOf; do
  l7=$(oc den-core-$cell-lambda); lh=$(oc qk3d-keying-$cell-lambda); f7=$(oc den-core-$cell-functor); fh=$(oc qk3d-keying-$cell-functor)
  if [[ $l7 == NOMEASURE* || $f7 == NOMEASURE* ]]; then emit sites "$cell@den-core" cell NOMEASURE "$l7 / $f7"
  elif [[ $f7 == $l7 ]]; then emit sites "$cell@den-core" cell PASS "$l7"
  else emit sites "$cell@den-core" cell FAIL "functor: $f7 | lambda: $l7"; fi
  if [[ $lh == NOMEASURE* || $l7 == NOMEASURE* ]]; then emit sites "$cell-lambda-control@qk3d-keying" control NOMEASURE "$lh"
  elif [[ $lh == $l7 ]]; then emit sites "$cell-lambda-control@qk3d-keying" control PASS ""
  else emit sites "$cell-lambda-control@qk3d-keying" control FAIL "$lh"; fi
  if [[ $fh == NOMEASURE* || $l7 == NOMEASURE* ]]; then emit sites "$cell@qk3d-keying" arm NOMEASURE "$fh"
  elif [[ $fh != $l7 ]]; then emit sites "$cell@qk3d-keying" arm RED "$fh"
  else emit sites "$cell@qk3d-keying" arm GREEN "functor reads as the lambda"; fi
  for m in ${=muts[$cell]}; do
    fm=$(oc mut-$m-$cell-functor)
    if [[ $fm == NOMEASURE* || $l7 == NOMEASURE* ]]; then emit sites "$cell@site-$m" arm NOMEASURE "$fm"
    elif [[ $fm != $l7 ]]; then emit sites "$cell@site-$m" arm RED "$fm"
    else emit sites "$cell@site-$m" arm GREEN "functor reads as the lambda"; fi
  done
done
for form in functor lambda; do
  s=$(oc den-core-shape-$form)
  [[ $s == NOMEASURE* ]] && emit sites "shape-$form" control NOMEASURE "$s" || {
    if [[ $form == functor ]]; then want='"builtinsIsFunction":false,"hasFunctor":true,"isAttrs":true'; else want='"builtinsIsFunction":true,"hasFunctor":false,"isAttrs":false'; fi
    [[ $s == *$want* ]] && emit sites "shape-$form" control PASS "$s" || emit sites "shape-$form" control FAIL "$s"; }
done

# ---- labels (K4 and O03a cells on a real nixosSystem) ----
LD=$D/labels
lfield() { # tag field -> compact json of .field, or NOMEASURE
  local t=$1 f=$2
  [[ -s $LD/$t.rc && $(< $LD/$t.rc) == 0 && -s $LD/$t.json ]] || { print -r -- "NOMEASURE rc=$( [[ -s $LD/$t.rc ]] && cat $LD/$t.rc || print -r -- none)"; return; }
  J -c ".$f" $LD/$t.json 2>/dev/null || print -r -- "NOMEASURE jq"
}
lcell() { # name role tag field expected-json (role cell/control: PASS when equal; arm: RED when different)
  local n=$1 role=$2 got; got=$(lfield $3 $4)
  if [[ $got == NOMEASURE* ]]; then emit labels "$n" $role NOMEASURE "$got"; return; fi
  if [[ $role == arm ]]; then [[ $got != $5 ]] && emit labels "$n" arm RED "$got" || emit labels "$n" arm GREEN "$got"
  else [[ $got == $5 ]] && emit labels "$n" $role PASS "" || emit labels "$n" $role FAIL "$got"; fi
}
NESTED='["nixos@monitoring/exporter","nixos@param/{host=igloo}"]'
CH='"[{\"dirs\":[\"a\"],\"user\":{\"name\":\"tux\"}}]"'
CTL='"[{\"dirs\":[\"a\"]}]"'
ST='"{\"igloo\":{\"user\":{\"shell\":\"bash\"}}}"'
NST='"{\"monitoring\":{\"exporter\":{\"user\":{\"shell\":\"bash\"}}}}"'
c=labels-k4
lcell k4-channel cell k4-$c-channel channel "$CH"
lcell k4-nchannel cell k4-$c-nchannel channel "$CH"
lcell k4-control control k4-$c-control channel "$CTL"
lcell k4-settings cell k4-$c-settings settings "$ST"
lcell k4-nsettings cell k4-$c-nsettings settings "$NST"
lcell k4-provides cell k4-$c-provides provides '["nixos@igloo/provides"]'
lcell k4-deep cell k4-$c-deep provides '["nixos@igloo/foo/sub"]'
for case in channel nchannel control settings nsettings provides deep; do
  lcell k4-$case-nested-row control k4-$c-$case nested "$NESTED"
  lcell k4-$case-hostName-row control k4-$c-$case hostName '["nixos@igloo"]'
done
for case in settings nsettings; do
  t=k4raw-$c-$case
  [[ -s $LD/$t.rc ]] && { [[ $(< $LD/$t.rc) == 0 ]] && emit labels "k4-$case-uncaught" cell PASS "" || emit labels "k4-$case-uncaught" cell FAIL "rc $(< $LD/$t.rc)"; } || emit labels "k4-$case-uncaught" cell NOMEASURE "no rc"
done
lcell k4-channel@k4-seed arm k4-k4-seed-channel channel "$CH"
lcell k4-nchannel@k4-seed arm k4-k4-seed-nchannel channel "$CH"
lcell k4-settings@k4-seed arm k4-k4-seed-settings settings "$ST"
lcell k4-nsettings@k4-seed arm k4-k4-seed-nsettings settings "$NST"
lcell k4-control@k4-seed control k4-k4-seed-control channel "$CTL"
lcell k4-deep@k4-norec arm k4-k4-norec-deep provides '["nixos@igloo/foo/sub"]'
lcell o03a-none-labels cell o03a-$c-none labels '{"domain":["nixos@monitoring/exporter","nixos@param/{host=igloo}"],"hostName":["nixos@igloo"],"timeZone":["nixos@other"]}'
lcell o03a-none-values control o03a-$c-none values '{"domain":"param-igloo","hostName":"from-igloo","tux":"from-tux"}'
lcell o03a-none-isNixosSystem control o03a-$c-none isNixosSystem 'true'
lmsg() { # name tag pattern... : rc 1 and the last error block carries every pattern
  local n=$1 t=$2; shift 2
  [[ -s $LD/$t.rc ]] || { emit labels "$n" cell NOMEASURE "no rc"; return; }
  [[ $(< $LD/$t.rc) == 1 ]] || { emit labels "$n" cell FAIL "rc $(< $LD/$t.rc), expected a refusal"; return; }
  local blk; blk=$(awk '/^ *error:/{b=""} {b=b $0 "\n"} END{printf "%s", b}' $LD/$t.err | tr -s '[:space:]' ' ')
  [[ -n $blk ]] || { emit labels "$n" cell NOMEASURE "no error block"; return; }
  for p in "$@"; do [[ $blk == *"$p"* ]] || { emit labels "$n" cell FAIL "missing: $p"; return; }; done
  emit labels "$n" cell PASS ""
}
lmsg o03a-p1 o03a-$c-p1 "In \`nixos@other': \"from-other\"" "In \`nixos@igloo': \"from-igloo\""
lmsg o03a-p2 o03a-$c-p2 "In \`nixos@monitoring/exporter': \"from-nested\"" "In \`nixos@param/{host=igloo}': \"param-igloo\""
lmsg o03a-p4 o03a-$c-p4 "den: the option \`users.users.tux.description' has conflicting definitions from multiple aspects"
lmsg o03a-p5 o03a-$c-p5 "In \`user@tux': \"from-tux\"" "In \`nixos@igloo': \"from-host\""
# den-core on the same cells: recorded, not judged (the label spelling differs by design; reconciling it is open)
for case in channel nchannel control settings nsettings provides deep; do
  t=k4-den-core-$case
  [[ -s $LD/$t.rc ]] && emit labels "$t" info READ "rc=$(< $LD/$t.rc) $( [[ -s $LD/$t.json ]] && J -c '{channel,settings,provides,hostName}' $LD/$t.json 2>/dev/null | cut -c1-240)" || emit labels "$t" info NOMEASURE "no rc"
done
t=o03a-den-core-none
[[ -s $LD/$t.rc ]] && emit labels "$t" info READ "rc=$(< $LD/$t.rc) $( [[ -s $LD/$t.json ]] && J -c '.labels' $LD/$t.json 2>/dev/null)" || emit labels "$t" info NOMEASURE "no rc"

(( rows > 0 )) || { print -u2 -r -- "score: no readings"; exit 2; }
(( nom > 0 )) && exit 2; (( bad > 0 )) && exit 1; exit 0
