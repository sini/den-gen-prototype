# score.zsh <dir>: score one evaluator's cell outputs. <dir>/<group>/<tag>.{json,err,rc} are written by status/generate
# (one `nix eval --json .#cells.<group>.<tag>` each). Prints one tab-separated line per reading:
#   <group> <name> <role> <verdict> <detail>
# role:    cell     a claim on the core of record (or on the labels-k4 variant, for its own cells): PASS or FAIL
#          control  a reading that must hold on both arms of a pair: PASS or FAIL
#          arm      a seeded mutant's reading of a cell: RED (the cell discriminates) or GREEN (it does not)
#          info     a recorded reading with no expectation (the label-spelling comparison): READ
#          excluded the evaluator refused the whole group before any cell ran: NOT-EVALUABLE, with the refusal
# Any reading whose output is missing or unreadable is NOMEASURE, never a pass. Exit 0 only when every cell and
# control PASSes, every arm is RED and nothing is NOMEASURE; 2 if anything could not be measured; else 1.
D=${1:?dir}
[[ -d $D/keying && -d $D/sites && -d $D/labels && -d $D/v1 && -d $D/gen ]] || { print -u2 -r -- "score: no cell outputs under $D"; exit 2; }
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
    # if/else, not `A && emit || emit`: emit's counter (( x++ )) returns 1 when x was 0, which fired the || arm too
    0) if [[ $role == arm ]]; then emit keying "$n@$c" arm GREEN "holds on the mutant"; else emit keying "$n@$c" $role PASS ""; fi;;
    1) if [[ $role == arm ]]; then emit keying "$n@$c" arm RED "$(J -c "$6" $f 2>&1 | cut -c1-200)"; else emit keying "$n@$c" $role FAIL "$(J -c "$6" $f 2>&1 | cut -c1-200)"; fi;;
    *) emit keying "$n@$c" $role NOMEASURE "jq rc=$r on $4";;
  esac
}
kinfo() { # core name file jq-expr : a retired reading, recorded as info (READ holds|fails), never a verdict
  local c=$1 n=$2 f=$K/$3 e=$4 r
  if [[ ! -s $f ]]; then emit keying "$n@$c" info NOMEASURE "$3 missing/empty"; return; fi
  J -e "$e" $f > /dev/null 2>&1; r=$?
  case $r in 0) emit keying "$n@$c" info READ "holds";; 1) emit keying "$n@$c" info READ "fails";; *) emit keying "$n@$c" info NOMEASURE "jq rc=$r on $3";; esac
}
ktext() { # core name file : the merge's conflict message names both producers by their definition label
  local c=$1 n=$2 f=$K/$3 role
  [[ $c == den-core ]] && role=cell || role=arm
  if [[ ! -s $f ]]; then emit keying "$n@$c" $role NOMEASURE "$3 missing/empty"; return; fi
  if ! grep -q 'conflicting definition values' $f; then emit keying "$n@$c" $role NOMEASURE "no conflict message in $3"; return; fi
  if grep -q "In \`den:nixos@tux'" $f && grep -q "In \`den:nixos@alice'" $f; then
    if [[ $role == arm ]]; then emit keying "$n@$c" arm GREEN "holds on the mutant"; else emit keying "$n@$c" cell PASS ""; fi
  else
    local got; got=$(grep -o "In \`[^']*'" $f | sort | uniq -c | tr -s ' \n' ' ')
    if [[ $role == arm ]]; then emit keying "$n@$c" arm RED "$got"; else emit keying "$n@$c" cell FAIL "$got"; fi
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
  # the copy and multiplicity cells read the reimport shapes (cases.nix `reimport`), where one occurrence's keyed
  # modules reach the module system twice with or without the battery glue, so the keying-revert arm stays red
  R=a7ri-$C
  # Order cells read the delivered multiset (policy delivery carries no relative-order guarantee, so a list
  # compared in order would test an accident). None of these witnesses a receiver merge ordering law.
  kcell $C C1_twice_sameOrigin_oneCopy fix $R-B-twice.json '(.collideL|sort) == ["alice","h","tux"]' '.collideL'
  kcell $C C2_userTrans_markL_oneCopy fix $R-A-userTrans.json '.markL.tux == ["m-tux"]' '.markL.tux'
  # Multiplicity cells read occurrences: tux's own occurrence contributes once, no contribution is repeated, and a
  # battery instance at tux's own node (v1: inert where `user` is bound, user-aspects.nix:55) contributes nothing.
  kcell $C C3_userTrans_pool_perOccurrence fix $R-A-userTrans.json 'def perOcc($n): .pools[$n] as $p | .contribs[$n] as $c | ($c|length) == ($c|unique|length) and ([$c[] | select(startswith("tux at "))] | length) == 1 and ($c | map(select(startswith("aspect-instance:")) | .[16:24]) | all(. as $h | ($p | map(select(startswith("vertex[" + $h + "](den:batteries:user-aspects;"))) | length) == 0)); perOcc("user/x86_64-linux/igloo/tux") and .seenUC.tux == ["src-tux"]' '[.contribs["user/x86_64-linux/igloo/tux"], .seenUC.tux]'
  kcell $C C3b_nested_markL_oneCopy fix $R-B-nested.json '.markL.tux == ["m-tux"]' '.markL.tux'
  kcell $C C3c_nested_pool_perOccurrence fix $R-B-nested.json 'def perOcc($n): .pools[$n] as $p | .contribs[$n] as $c | ($c|length) == ($c|unique|length) and ([$c[] | select(startswith("tux at "))] | length) == 1 and ($c | map(select(startswith("aspect-instance:")) | .[16:24]) | all(. as $h | ($p | map(select(startswith("vertex[" + $h + "](den:batteries:user-aspects;"))) | length) == 0)); perOcc("user/x86_64-linux/igloo/tux") and .seenUC.tux == ["src-tux"]' '[.contribs["user/x86_64-linux/igloo/tux"], .seenUC.tux]'
  # the same exactly-once readings on the core's OWN shapes (a7, no reimport): the reimport copy alone would supply one
  # m-tux / src-tux whether or not the core delivered any. Cells on den-core only; their red arm is a
  # delivery-loss mutant, and the keying arms stay the a7ri readings above.
  if [[ $C == den-core ]]; then
    kcell $C C1_twice_core_tuxContentOnce cell $F-B-twice.json '([.collideL[]|select(.=="tux")]|length) == 1' '.collideL'
    kcell $C C2_userTrans_core_markL_once cell $F-A-userTrans.json '.markL.tux == ["m-tux"]' '.markL.tux'
    kcell $C C3_userTrans_core_perOccurrence_seenUC_once cell $F-A-userTrans.json 'def perOcc($n): .pools[$n] as $p | .contribs[$n] as $c | ($c|length) == ($c|unique|length) and ([$c[] | select(startswith("tux at "))] | length) == 1 and ($c | map(select(startswith("aspect-instance:")) | .[16:24]) | all(. as $h | ($p | map(select(startswith("vertex[" + $h + "](den:batteries:user-aspects;"))) | length) == 0)); perOcc("user/x86_64-linux/igloo/tux") and .seenUC.tux == ["src-tux"]' '[.contribs["user/x86_64-linux/igloo/tux"], .seenUC.tux]'
    kcell $C C3b_nested_core_markL_once cell $F-B-nested.json '.markL.tux == ["m-tux"]' '.markL.tux'
    kcell $C C3c_nested_core_perOccurrence_seenUC_once cell $F-B-nested.json 'def perOcc($n): .pools[$n] as $p | .contribs[$n] as $c | ($c|length) == ($c|unique|length) and ([$c[] | select(startswith("tux at "))] | length) == 1 and ($c | map(select(startswith("aspect-instance:")) | .[16:24]) | all(. as $h | ($p | map(select(startswith("vertex[" + $h + "](den:batteries:user-aspects;"))) | length) == 0)); perOcc("user/x86_64-linux/igloo/tux") and .seenUC.tux == ["src-tux"]' '[.contribs["user/x86_64-linux/igloo/tux"], .seenUC.tux]'
  fi
  kcell $C C4a_none_A_control ctl $F-A-none.json '.collideL == ["h"] and .markL == {"alice":["m-alice"],"tux":["m-tux"]} and .seenUC == {"alice":["src-alice"],"tux":["src-tux"]}' '[.collideL,.markL,.seenUC]'
  kcell $C C4b_none_B_control ctl $F-B-none.json '(.collideL|sort) == ["alice","h","tux"] and .markL == {"alice":["m-alice"],"tux":["m-tux"]} and .seenUC == {"alice":["src-alice"],"tux":["src-tux"]}' '[.collideL,.markL,.seenUC]'
  kcell $C C5_twice_twoMembers_twoCopies ctl $F-B-twice.json '([.collideL[]|select(.=="tux")]|length) >= 1 and ([.collideL[]|select(.=="alice")]|length) == 1 and .markL.alice == ["m-alice"] and .seenUC.alice == ["src-alice"]' '[.collideL,.markL]'
  kcell $C C5b_twice_perContext_rdE_both_members ctl $F-B-twice.json '.census.host["seenRdE-tux"] != null and .census.host["seenRdE-alice"] != null' '.census.host|keys'
  # C7a over instance-graph membership: an instance vertex of the battery and of uaTux exists for
  # each member with its id and formals (existence in the global instance graph, not membership of igloo's reach)
  # and tux's content arrives in igloo's cell exactly once. It does not ask which vertex
  # contributes it. It reads the reimport shape, so "exactly once" is also asked of the module key on both cores (the
  # keying-revert arm is red). Strengthening owed: a positional exclude reader (A04b) over the battery's reach.
  kcell $C C7a_twice_routes_are_members_content_once fix $R-B-twice.json '.srcIds.tux as $t | .srcIds.alice as $a | def one(l; re): (l | map(select(test(re))) | length) == 1; one(.mem.battery; "^vertex\\[84bb8956\\]\\(den:batteries:user-aspects;formals=host:[0-9a-f]+,user:" + $t + "\\)$") and one(.mem.battery; "^vertex\\[54acf845\\]\\(den:batteries:user-aspects;formals=host:[0-9a-f]+,user:" + $a + "\\)$") and one(.mem.uaTux; "^vertex\\[3d6c7e2c\\]\\(uaTux;formals=host:[0-9a-f]+,user:" + $t + "\\)$") and one(.mem.uaTux; "^vertex\\[9287fe45\\]\\(uaTux;formals=host:[0-9a-f]+,user:" + $a + "\\)$") and ([.collideL[]|select(.=="tux")]|length) == 1' '[.mem, .collideL]'
  # the retired C7a reading (contributor identity in igloo's cell), recorded only
  kinfo $C C7a_retired_twice_occurrence_keeps_both_tux_routes $F-B-twice.json '.srcIds.tux as $t | (.occ.hostCell|map(select(test("^vertex\\[84bb8956\\]\\(den:batteries:user-aspects;formals=host:[0-9a-f]+,user:" + $t + "\\)$") or test("^vertex\\[3d6c7e2c\\]\\(uaTux;formals=host:[0-9a-f]+,user:" + $t + "\\)$")))|length) == 2'
  kcell $C C7b_userTrans_pool_perOccurrence ctl $F-A-userTrans.json 'def perOcc($n): .pools[$n] as $p | .contribs[$n] as $c | ($c|length) == ($c|unique|length) and ([$c[] | select(startswith("tux at "))] | length) == 1 and ($c | map(select(startswith("aspect-instance:")) | .[16:24]) | all(. as $h | ($p | map(select(startswith("vertex[" + $h + "](den:batteries:user-aspects;"))) | length) == 0)); perOcc("user/x86_64-linux/igloo/tux")' '.contribs'
  kcell $C C8_twice_defs_name_producers fix $F-B-twice.json '([.defs.collideL[].file]|sort) == ["den:nixos@alice","den:nixos@igloo","den:nixos@tux"]' '[.defs.collideL[].file]'
  M=mc-$C
  kcell $C M1_listOf_concat_both_members ctl $M-B-none.json '(.collideL|sort) == ["alice","h","tux"]' '.collideL'
  kcell $C M1f_listOf_defs_name_both fix $M-B-none.json '([.defs.collideL[].file]|sort) == ["den:nixos@alice","den:nixos@igloo","den:nixos@tux"]' '[.defs.collideL[].file]'
  kcell $C M2_str_differ_merge_refuses ctl $M-B-none.json '.merged.strD == "REFUSED (throw)"' '.merged'
  kcell $C M3_str_equal_merge_one_value ctl $M-B-none.json '.merged.strE == "same"' '.merged'
  kcell $C M3f_str_equal_defs_still_two_producers fix $M-B-none.json '(.defs.strE|sort_by(.file)) == [{"file":"den:nixos@alice","value":"same"},{"file":"den:nixos@tux","value":"same"}]' '.defs.strE'
  kcell $C M4f_twice_str_equal_dedup_keeps_producers fix $M-B-twice.json '(.defs.strE|sort_by(.file)) == [{"file":"den:nixos@alice","value":"same"},{"file":"den:nixos@tux","value":"same"}]' '.defs.strE'
  kcell $C M5_twice_str_differ_still_refuses ctl $M-B-twice.json '.merged.strD == "REFUSED (throw)"' '.merged'
  # sibling leak (A05c): tux's plain includes, reached through the battery at igloo, bind to tux only. One hop (defu ->
  # parU, a { host, user } part) and two (hop -> rdE2, a { user } reader) must carry tux's marks and never alice's.
  # The presence half keeps the cell from passing on content that never arrived.
  # occurrence multiplicity with equal values (B-occ): eqA reached twice is ONE occurrence, eqB is a distinct one with
  # the same value, the plain eqM included by both members is one occurrence, the parametric eqP has one per member.
  # Never collapsed by value: the multiset keeps both "eq" and both "eqP".
  kcell $C O1_occ_sameOnce_distinctSurvive ctl $F-B-occ.json '(.collideL|sort) == ["alice","eq","eq","eqM","eqP","eqP","h","tux"] and (.occ.hostCell|map(select(.=="eqA"))|length) == 1 and (.occ.hostCell|map(select(.=="eqB"))|length) == 1 and (.occ.hostCell|map(select(test("^vertex\\[[0-9a-f]+\\]\\(eqP;")))|unique|length) == 2' '[.collideL, [.occ.hostCell[]|select(test("eq"))]]'
  kcell $C L1_sibling_plain_include_binds_own_member_only ctl $F-B-hop.json '.census.host["par-tux"] != null and .census.host["seenRdE2-tux"] != null and .census.host["par-alice"] == null and .census.host["seenRdE2-alice"] == null' '[.census.host|keys[]|select(test("^par-|^seenRdE2-"))]'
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
  if [[ $s == NOMEASURE* ]]; then emit sites "shape-$form" control NOMEASURE "$s"; else
    if [[ $form == functor ]]; then want='"builtinsIsFunction":false,"hasFunctor":true,"isAttrs":true'; else want='"builtinsIsFunction":true,"hasFunctor":false,"isAttrs":false'; fi
    if [[ $s == *$want* ]]; then emit sites "shape-$form" control PASS "$s"; else emit sites "shape-$form" control FAIL "$s"; fi; fi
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
  if [[ ! -s $LD/$t.rc ]]; then emit labels "k4-$case-uncaught" cell NOMEASURE "no rc"
  elif [[ $(< $LD/$t.rc) == 0 ]]; then emit labels "k4-$case-uncaught" cell PASS ""
  else emit labels "k4-$case-uncaught" cell FAIL "rc $(< $LD/$t.rc)"; fi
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

# ---- v1 (Den today, at the flake's `den` pin: the vendored acceptance fixture, and the twin of the O03a cells) ----
VD=$D/v1
if [[ -s $VD/UNEVALUABLE ]]; then
  emit v1 den-v1-test-flake excluded NOT-EVALUABLE "$(< $VD/UNEVALUABLE)"
else
typeset -i nfix=0
for f in $VD/fixture-*.rc(N); do
  t=${f:t:r}; (( nfix++ ))
  if [[ $(< $f) != 0 || ! -s $VD/$t.json ]]; then emit v1 "$t" cell NOMEASURE "rc $(< $f)"; continue; fi
  J -e '.expr == .expected' $VD/$t.json > /dev/null 2>&1; r=$?
  case $r in 0) emit v1 "$t" cell PASS "";; 1) emit v1 "$t" cell FAIL "$(J -c '.expr' $VD/$t.json | cut -c1-200)";; *) emit v1 "$t" cell NOMEASURE "jq rc=$r";; esac
done
(( nfix > 0 )) || emit v1 fixture cell NOMEASURE "no fixture cell outputs"
# the labels-k4 variant reads as Den today on the O03a fixture: labels and values (none), and each producer label of p1, p2
t=twin-none; k=$LD/o03a-labels-k4-none.json
if [[ -s $VD/$t.rc && $(< $VD/$t.rc) == 0 && -s $VD/$t.json && -s $k ]]; then
  J -e -n --slurpfile v $VD/$t.json --slurpfile c $k '$v[0] as $V | $c[0] as $C | {domain: $V.domain, hostName: $V.hostName, timeZone: $V.timeZone} == $C.labels and $V.values == $C.values' > /dev/null 2>&1; r=$?
  case $r in 0) emit v1 "labels-k4-equals-v1-none" cell PASS "";; 1) emit v1 "labels-k4-equals-v1-none" cell FAIL "$(J -c '.' $VD/$t.json | cut -c1-200)";; *) emit v1 "labels-k4-equals-v1-none" cell NOMEASURE "jq rc=$r";; esac
else emit v1 "labels-k4-equals-v1-none" cell NOMEASURE "twin-none or o03a-labels-k4-none missing"; fi
inlines() { # err file -> the sorted "In `label': value" lines of its last error block, one line
  awk '/^ *error:/{b=""} {b=b $0 "\n"} END{printf "%s", b}' $1 | grep -o "In \`[^']*': .*" | sed 's/[[:space:]]*$//' | sort | tr '\n' ';'
}
for p in p1 p2; do
  t=twin-$p; k=$LD/o03a-labels-k4-$p.err
  if [[ -s $VD/$t.rc && $(< $VD/$t.rc) == 1 && -s $k ]]; then
    a=$(inlines $VD/$t.err); c=$(inlines $k)
    if [[ -z $a || -z $c ]]; then emit v1 "labels-k4-equals-v1-$p" cell NOMEASURE "no producer lines"
    elif [[ $a == $c ]]; then emit v1 "labels-k4-equals-v1-$p" cell PASS "$a"
    else emit v1 "labels-k4-equals-v1-$p" cell FAIL "v1: $a | labels-k4: $c"; fi
  else emit v1 "labels-k4-equals-v1-$p" cell NOMEASURE "twin-$p rc not 1 or labels-k4 output missing"; fi
done
for p in p4 p5; do
  t=twin-$p
  [[ -s $VD/$t.rc ]] && emit v1 "$t" info READ "rc=$(< $VD/$t.rc) v1: $(awk '/^ *error:/{b=""} {b=b $0 " "} END{print b}' $VD/$t.err | tr -s '[:space:]' ' ' | grep -o 'error: .*' | cut -c1-200)" || emit v1 "$t" info NOMEASURE "no rc"
done
t=twin-none; k=$LD/o03a-den-core-none.json
[[ -s $VD/$t.json && -s $k ]] && emit v1 "den-core-vs-v1-none-labels" info READ "v1: $(J -c '{domain,hostName,timeZone}' $VD/$t.json) den-core: $(J -c '.labels' $k)" || emit v1 "den-core-vs-v1-none-labels" info NOMEASURE "missing"
fi

# ---- gen (Gen-owned rows: the member's own ci tests at the member revision the hub pins) ----
GD=$D/gen
typeset -i ngen=0
for suite in declared-key-walk published-registry; do
  for f in $GD/$suite.*.rc(N); do
    t=${f:t:r}; (( ngen++ ))
    if [[ $(< $f) != 0 || ! -s $GD/$t.json ]]; then emit gen "$t" cell FAIL "rc $(< $f): $(grep -E '^ *error:' $GD/$t.err 2>/dev/null | tail -1 | cut -c1-160)"; continue; fi
    J -e 'has("expr") and has("expected") and .expr == .expected' $GD/$t.json > /dev/null 2>&1; r=$?
    case $r in 0) emit gen "$t" cell PASS "";; 1) emit gen "$t" cell FAIL "$(J -c '.expr' $GD/$t.json | cut -c1-160)";; *) emit gen "$t" cell NOMEASURE "jq rc=$r";; esac
  done
done
(( ngen > 0 )) || emit gen suites cell NOMEASURE "no member test outputs"
for f in $GD/arm-published-registry.*.rc(N); do
  t=${f:t:r}
  if [[ $(< $f) == 0 ]] && J -e '.expr == .expected' $GD/$t.json > /dev/null 2>&1; then emit gen "$t" arm GREEN "holds without the registry fix"
  else emit gen "$t" arm RED "rc $(< $f) $(grep -E '^ *error:' $GD/$t.err 2>/dev/null | tail -1 | cut -c1-160)"; fi
done
# the member's ci lock resolves every Gen member it shares with this flake's gen input to the same revision
for mem in gen-aspects gen-delivery; do
  m=$GD/$mem.ci-lock.json
  [[ -s $m && -s $GD/hub.lock ]] || { emit gen "$mem-ci-lock-agrees-with-hub" control NOMEASURE "metadata missing"; continue; }
  res=$(J -r -n --slurpfile M $m --slurpfile H $GD/hub.lock '
    ($M[0].locks) as $L | ($H[0]) as $HL |
    ($HL.nodes[$HL.nodes[$HL.root].inputs.gen].inputs) as $hin |
    def rev(l; k): l.nodes[k].locked.rev;
    [ $L.nodes[$L.root].inputs | to_entries[] | select(.key | startswith("gen-")) | select(.value|type=="string") | select($hin[.key] != null)
      | {k: .key, m: rev($L; .value), h: rev($HL; $hin[.key])} ] as $s |
    "\($s|length) \([ $s[] | select(.m != .h) ] | length) \([ $s[] | select(.m != .h) | .k ] | join(","))"' 2>/dev/null) || { emit gen "$mem-ci-lock-agrees-with-hub" control NOMEASURE "jq failed"; continue; }
  read -r nsh ndiff names <<< "$res"
  if (( nsh == 0 )); then emit gen "$mem-ci-lock-agrees-with-hub" control NOMEASURE "no shared members found"
  elif (( ndiff == 0 )); then emit gen "$mem-ci-lock-agrees-with-hub" control PASS "$nsh shared members"
  else emit gen "$mem-ci-lock-agrees-with-hub" control FAIL "$ndiff of $nsh differ: $names"; fi
done

# ---- the native kernel (core/kernel.nix): each output is { expr; expected; }. `arm-*` is a red arm: it must read
# otherwise. An arm that refuses counts as RED only with the refusal named here; any other failure is not a reading.
typeset -A armrefuses
armrefuses=(
  arm-nested-reads-host 'class den:own:nixos has no terminal'
  arm-no-override-registry-value "attribute 'tux-shell' missing"
  arm-upward-contribution "attribute 'tux-shell' missing"
)
for g in kinds delivery attributes fleet; do
  typeset -i ng=0
  for f in $D/$g/*.rc(N); do
    t=${f:t:r}; j=$D/$g/$t.json; e=$D/$g/$t.err; (( ng++ ))
    if [[ $t == arm-* ]]; then role=arm; else role=cell; fi
    if [[ $(< $f) != 0 ]]; then
      last=$(grep -E '^ *error:' $e 2>/dev/null | tail -1 | tr -s '[:space:]' ' ' | cut -c1-200)
      if [[ $role == cell ]]; then emit $g "$t" cell FAIL "rc $(< $f):$last"
      elif [[ -n ${armrefuses[$t]:-} && $last == *"${armrefuses[$t]}"* ]]; then emit $g "$t" arm RED "$last"
      else emit $g "$t" arm NOMEASURE "rc $(< $f):$last"; fi
      continue
    fi
    J -e 'has("expr") and has("expected")' $j > /dev/null 2>&1 || { emit $g "$t" $role NOMEASURE "no { expr; expected; }"; continue; }
    J -e '.expr == .expected' $j > /dev/null 2>&1; r=$?
    case $role$r in
      cell0) emit $g "$t" cell PASS "";;
      cell1) emit $g "$t" cell FAIL "$(J -c '.expr' $j | cut -c1-200)";;
      arm0) emit $g "$t" arm GREEN "";;
      arm1) emit $g "$t" arm RED "$(J -c '.expr' $j | cut -c1-120)";;
      *) emit $g "$t" $role NOMEASURE "jq rc=$r";;
    esac
  done
  (( ng > 0 )) || emit $g cells cell NOMEASURE "no outputs"
done
# the same 8 fixture cells on the prototype core, recorded and not judged
for f in $D/acceptance/*.rc(N); do
  t=${f:t:r}; j=$D/acceptance/$t.json
  if [[ $(< $f) != 0 ]]; then emit acceptance "$t" info READ "refused: $(grep -E '^ *error:' $D/acceptance/$t.err 2>/dev/null | tail -1 | tr -s '[:space:]' ' ' | cut -c1-160)"
  elif J -e '.expr == .expected' $j > /dev/null 2>&1; then emit acceptance "$t" info READ "equal"
  else emit acceptance "$t" info READ "other: $(J -c '.expr' $j 2>/dev/null | cut -c1-160)"; fi
done

(( rows > 0 )) || { print -u2 -r -- "score: no readings"; exit 2; }
(( nom > 0 )) && exit 2; (( bad > 0 )) && exit 1; exit 0
