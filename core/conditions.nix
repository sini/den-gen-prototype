# Adapted in part from Den (github:denful/den, Apache-2.0) and changed here; see NOTICE.
# `den.lib.cond`: conditions on a host and a user as data (gen-algebra's terms), for `den.users.<name>.hosts` and the
# places that take one; and the reading of that list. A term reads its context by path, so a field nobody declares is
# refused by name instead of reading as false.
{ lib, gen }:
let
  algebra = gen.algebra.term gen.identity.hashIdentity;
  isPredicate = v: builtins.isAttrs v && v ? __denPredicate;
  paths =
    t:
    let
      former = t.__bodyTerm or null;
    in
    if algebra.isRefusal t then
      [ ]
    else if former == "Eq" then
      [ t.path ]
    else if former == "Not" then
      paths t.operand
    else if former == "All" || former == "Any" then
      lib.concatMap paths t.items
    else
      [ ];
  decide =
    what: context: t:
    let
      r = algebra.resolveTerm {
        inherit context;
        declared = builtins.attrNames context;
      } t;
      undecided =
        refusal:
        throw "den: ${what} is a condition den can't decide (${refusal.left.code}): ${
          builtins.toJSON (refusal.left.witness or { })
        }";
    in
    if algebra.isRefusal r then
      undecided r
    else if !(builtins.isBool r.right) then
      throw "den: ${what} decided to a ${builtins.typeOf r.right}, not a bool."
    else
      r.right;
in
{
  cond = {
    inherit (algebra.term)
      eq
      all
      any
      not
      always
      ;
    predicate =
      name:
      if builtins.isString name then
        { __denPredicate = name; }
      else
        throw "den: den.lib.cond.predicate takes a predicate name, got a ${builtins.typeOf name}.";
    isCondition = algebra.isTerm;
    inherit (algebra) isRefusal;
    inherit isPredicate decide paths;
  };

  # whether one entry of `den.users.<n>.hosts` holds for a host
  #   systemsOf    a host's name -> the systems it is declared on
  #   predicates   den.predicates
  #   quiet        whether an inline function goes without a warning
  assigns =
    {
      systemsOf,
      predicates,
      quiet,
    }:
    n: host: user: entry:
    let
      where = "den.users.${n}.hosts";
      context = { inherit host user; };
      bool =
        what: r:
        if builtins.isBool r then
          r
        else
          throw "den: ${what} returned a ${builtins.typeOf r}${lib.optionalString (lib.hasPrefix "den.predicates" what) " for user '${n}'"}, not a bool.";
      checked = map (
        p:
        let
          at = "den: ${where} reads `${builtins.concatStringsSep "." p}`";
          what = builtins.head p;
        in
        if builtins.length p < 2 || !(context ? ${what}) then
          throw "${at}; a condition reads `host.<field>` or `user.<field>`."
        else if !(context.${what} ? ${builtins.elemAt p 1}) then
          throw "${at}, but ${what} has no `${builtins.elemAt p 1}`: neither a declared option nor a defined field."
        else
          true
      );
    in
    if builtins.isString entry then
      let
        systems = systemsOf entry;
      in
      if systems == [ ] then
        throw "den: ${where} names host '${entry}', but no host by that name is declared."
      else if builtins.length systems > 1 then
        throw "den: ${where} names host '${entry}', which is declared on ${
          lib.concatMapStringsSep ", " (s: "${s}.${entry}") systems
        }; use a condition on `host.name` and `host.system` to pick one."
      else
        entry == host.name && builtins.head systems == host.system
    else if isPredicate entry then
      bool "den.predicates.${entry.__denPredicate}" (
        (predicates.${entry.__denPredicate}
          or (throw "den: ${where} uses predicate '${entry.__denPredicate}', but den.predicates has no such predicate.")
        )
          context
      )
    else if algebra.isRefusal entry then
      throw "den: an entry of ${where} is a condition den can't decide (${entry.left.code}): ${
        builtins.toJSON (entry.left.witness or { })
      }"
    else if algebra.isTerm entry then
      builtins.deepSeq (checked (paths entry)) (decide "an entry of ${where}" context entry)
    else if builtins.isFunction entry then
      lib.warnIf (!quiet)
        "den: ${where} has an inline function. Use a condition (`den.lib.cond.eq [ \"host\" \"<field>\" ] <value>`) or a named predicate (`den.lib.cond.predicate \"<name>\"` with `den.predicates.<name>`) instead; set `den.migrations.anonymous-predicates.suppressWarnings = true` to silence this."
        (bool "a function in ${where}" (entry context))
    else
      throw "den: ${where} has a ${builtins.typeOf entry}; an entry is a host name, a `den.lib.cond` condition, `den.lib.cond.predicate \"<name>\"` or a function.";
}
