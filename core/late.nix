# gen-aspects' walk, asked while policies are decided (core/decide.nix): what stands at a place when its policies bring this and cut that.
#
# ONE READING FOR THE FLEET holds the first question of every place, the next one the second: a later question may hang on the answer to an
# earlier one, and the tree is paid for once. The names are the fleet's, known before anything is asked; what a place holds is read for it
# alone, so one that nobody asks about is not evaluated. The scopes that policies open below the entities are read together as well, in lots
# of 4, 16 and so on, since how many there are is known to whoever decides the place above and not here. A place that is not there asks nothing.
#
# asked: name -> { question = n: { late; cuts; ... } or null; kids = j: asked; } or null. unasked: the question of who asks nothing.
# readingsOf: slot -> { name; path; q; }, the place and its question, -> slot -> reading.
{ lib, names, asked, unasked, readingsOf }:
let
  stream = f: let go = i: { value = f i; next = go (i + 1); }; in go 0;
  nth = s: i: if i == 0 then s.value else nth s.next (i - 1);
  descend = t: path: if t == null || path == [ ] then t else descend (t.kids (builtins.head path)) (builtins.tail path);
  lotOf = j: if j == 0 then 0 else 1 + lotOf ((j - 1) / 4);
  lot = c: if c == 0 then [ 0 ] else builtins.concatMap (j: lib.range (4 * j + 1) (4 * j + 4)) (lot (c - 1));
  slot = name: path: if path == [ ] then name else "${name}/${builtins.toJSON path}";
  node = paths: {
    answers = stream (n: readingsOf (lib.listToAttrs (builtins.concatMap (path: map (name: lib.nameValuePair (slot name path) {
      inherit name path; q = let t = descend (asked name) path; q = if t == null then null else t.question n; in if q == null then unasked else q;
    }) names) paths)));
    kids = stream (c: node (builtins.concatMap (path: map (j: path ++ [ j ]) (lot c)) paths));
  };
  at = name: path: n: { answer = i: (nth n.answers i).${slot name path}; kid = j: at name (path ++ [ j ]) (nth n.kids (lotOf j)); };
  root = node [ [ ] ];
in
name: at name [ ] root
