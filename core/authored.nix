# authored.nix: what each node of the aspect graph is called, as its author wrote it.
#
# A node's path from the root down, one step each:
#   authorName    the name it was given, or the key it is declared at; null for an unnamed part
#   unnamedIndex  an unnamed part's position in the list it is written in, as Den counts it; else null
#   structural    Gen's own `provides` slot. An aspect somebody calls `provides` stands at the root and is none
#
# HOW. Nothing takes a key apart. The path is Gen's `parentOf`. A part written in an includes list is one whose declared
# place (`meta.loc`) ends in the list it stands in; where nobody named it, its name is the last step of that place. What an
# aspect function returns has no declaration: Gen addresses it `<instance>/includes/<i>`, and that address is read here alone.
# A function nobody named, whose result has a name, is called by it alone, as in Den.
#
# A FUNCTION'S PLACE. Where the aspect declared is itself the function, Den puts a static aspect round it: the aspect keeps
# its name, and what the function returned stands below `<anon>:0`. An aspect in a `provides` and `den.default` have no such
# shell: what the function returned is theirs.
{
  lib,
  isGuardLeaf,
  # gen-aspects' facts of the aspects as they are declared
  facts,
  # instance id -> the aspects it applies
  instantiates ? { },
  # a node the excludes added -> the declared node whose content it holds (excludes.nix)
  declaredOf ? (id: id),
  # the kernel's own aspects of what a configuration writes elsewhere (`den.default`, a kind, an entity's record), by id: the
  # name Den gives the place, and how many entries stand before its list
  places ? { },
  # the node that stands for no aspect: what it includes stands at the root
  unbound ? null,
}:
let
  locOf = v: v.meta.loc or [ ];
  isPart = loc: builtins.length loc > 1 && lib.last (lib.init loc) == "includes";
  # node -> declared place of a part in its list -> its position there
  positions = builtins.mapAttrs (
    _: v:
    lib.listToAttrs (
      lib.imap0 (i: x: lib.nameValuePair (builtins.toJSON (if builtins.isAttrs x then locOf x else [ ])) i) (v.includes or [ ])
    )
  ) facts.nodeData;
  named = name: {
    authorName = name;
    unnamedIndex = null;
    structural = false;
  };
  unnamed = index: {
    authorName = null;
    unnamedIndex = index;
    structural = false;
  };
  # an aspect defined at several places has the name one of its static definitions gives it; Gen gives it its key
  nameIn =
    v:
    if v ? fragments then
      lib.foldl' (acc: f: let n = f.decl.name or null; in if builtins.isString n then n else acc) null v.fragments
    else
      v.name or null;
  stepOf =
    id:
    let
      v = facts.nodeData.${id};
      loc = locOf v;
      key = lib.last loc;
      parent = facts.parentOf.${id} or null;
    in
    if loc == [ ] then
      named id
    else if isPart loc then
      if (v.name or key) != key then
        named v.name
      else
        let
          at = positions.${parent}.${builtins.toJSON loc} or null;
        in
        unnamed (if at == null then null else at + places.${parent}.before or 0)
    else if key == "provides" && builtins.length loc > 1 then
      named key // { structural = true; }
    # a name of Den's own is the kernel's address for it
    else if lib.hasPrefix "den:" key then
      named places.${id}.name or key
    else
      named (let n = nameIn v; in if n == null then key else n);
  declared = lib.genAttrs facts.nodes (
    id:
    let
      parent = facts.parentOf.${id} or null;
    in
    if id == unbound then [ ]
    else if builtins.isList (facts.nodeData.${id}.meta.denChain or null) then map named facts.nodeData.${id}.meta.denChain
    else (if parent == null then [ ] else declared.${parent}) ++ [ (stepOf id) ]
  );
  # What stands below a declared aspect that is a function: null for any other; else { path; functions; statics; } with
  #   functions  registration id -> the path of what that function returned, unless the result names itself
  #   statics    declared place of a part written beside functions (one aspect defined at several places) -> its step
  # Of several definitions Den makes one list, in their order: a function is one entry, a static one gives its own includes.
  shells = lib.genAttrs (builtins.filter (id: isGuardLeaf facts.nodeData.${id}) facts.nodes) (
    id:
    let
      v = facts.nodeData.${id};
      loc = locOf v;
      path = declared.${id};
      isDefinition = f: f.kind == "record" || f ? decl;
      # definitions of `includes` as written, for their number alone
      sizeOf = f: if f.kind == "record" then 1 else if builtins.isList (f.decl.includes or null) then builtins.length f.decl.includes else 0;
      slots = lib.foldl' (
        acc: f:
        {
          next = acc.next + sizeOf f;
          functions = acc.functions // lib.optionalAttrs (f.kind == "record") { ${f.guard.body.id} = acc.next; };
          statics = acc.statics ++ lib.optionals (f.kind != "record") (lib.genList (i: acc.next + i) (sizeOf f));
        }
      ) { next = 0; functions = { }; statics = [ ]; } (builtins.filter isDefinition v.fragments);
      typed = lib.concatMap (f: if f.coerced or false then f.body.includes.content or (f.body.includes or [ ]) else [ ]) v.fragments;
    in
    if isPart loc then
      null
    else if v ? fragments then
      {
        inherit path;
        functions = builtins.mapAttrs (_: i: if places ? ${id} then path else path ++ [ (unnamed i) ]) slots.functions;
        statics = lib.listToAttrs (
          lib.zipListsWith (
            x: i:
            lib.nameValuePair (builtins.toJSON (locOf x)) (path ++ [ (if x.name or null == null || x.name == lib.last (locOf x) then unnamed i else named x.name) ])
          ) (map (x: if builtins.isAttrs x then x else { }) typed) slots.statics
        );
      }
    else if places ? ${id} || builtins.length loc > 2 && lib.last (lib.init loc) == "provides" then
      null
    else
      {
        inherit path;
        functions = path ++ [ (unnamed 0) ];
        statics = { };
      }
  );
  # a static part beside functions, by its declared place -> its path. Gen names it by that place
  beside = lib.foldl' (acc: s: acc // lib.optionalAttrs (s != null) s.statics) { } (builtins.attrValues shells);
  # one entity's items: node id -> its path. An applied body's parts have names only here
  ofItems =
    items:
    let
      entries = lib.listToAttrs (map (i: lib.nameValuePair (i.eid.id or i.eid) i.entry) (builtins.filter (i: i.eid != null) (builtins.attrValues items)));
      # an applied body is a value nobody evaluated: its name may stand under a priority
      nameOf =
        id:
        let
          n = entries.${id}.name or null;
          text = if builtins.isAttrs n then n.content or null else n;
        in
        if text == "<anon>" then null else text;
      at =
        given:
        let
          id = declaredOf given;
          address = builtins.match "(.*)/includes/([0-9]+)" id;
        in
        if declared ? ${id} then
          declared.${id}
        else if instantiates ? ${id} then
          let
            of = declaredOf (builtins.head instantiates.${id});
            path = declared.${of};
            result = nameOf id;
            last = lib.last path;
          in
          # one of several functions, named or not, stands in its parts' `__at`
          if builtins.isAttrs ((shells.${of} or null).functions or null) then
            if places ? ${of} && result != null then [ (named result) ] else path
          else if result == null then
            ((shells.${of} or null).functions or path)
          # an aspect in a `provides` keeps its chain
          else if path != [ ] && (shells.${of} or null) == null && last.authorName != null && !(places ? ${of}) then
            lib.init path ++ [ (named result) ]
          else
            [ (named result) ]
        else if address != null then
          let
            outer = builtins.head address;
            v = entries.${id};
            step = i: if nameOf id == null then unnamed i else named (nameOf id);
            shell = shells.${declaredOf (builtins.head instantiates.${outer})} or null;
            # which of several functions returned it, and where in that result (kernel.nix `lambdas`)
            from = v.meta.__at or null;
            position = lib.toInt (lib.last address);
          in
          # a function inside a function's result (kernel.nix `checked`)
          if nameOf id != null && v.meta.__returned or false then
            [ (named (nameOf id)) ]
          else if instantiates ? ${outer} && from != null then
            (if from.name != null then [ (named from.name) ] else shell.functions.${from.function}) ++ [ (step from.index) ]
          else
            at outer ++ [ (step position) ]
        else
          beside.${builtins.toJSON (locOf (entries.${id} or { }))} or [ (named id) ];
    in
    builtins.mapAttrs (id: _: at id) entries;
  authored = builtins.filter (s: !s.structural);
  # Whether nobody named `v`, which stands at node `id`: a part written in a list, or what a function written there returned, that
  # says no name of its own. What is declared at a key has that name, and so has what an entity's record says as its `aspect`.
  # `id` null: a value nobody evaluated, which has the name it says or none.
  isUnnamed =
    id: v:
    let
      n = v.name or null;
      text = if builtins.isAttrs n then n.content or null else n;
      loc = locOf v;
      silent = text == null || text == "<anon>" || isPart loc && text == lib.last loc;
      of = declaredOf id;
    in
    silent
    && (
      if id == null then true
      else if instantiates ? ${of} then (let at = declaredOf (builtins.head instantiates.${of}); in isUnnamed at facts.nodeData.${at})
      else !(facts.nodeData ? ${of}) || (
        let
          place = locOf facts.nodeData.${of};
          parent = facts.parentOf.${of} or null;
        in
        isPart place && !(places.${parent}.record or false && positions.${parent}.${builtins.toJSON place} or null == 0)
      )
    );
in
{
  inherit isUnnamed;
  inherit declared ofItems shells;
  # Den's spelling of a path, and whether every step of it was named
  render = path: builtins.concatStringsSep "/" (map (s: if s.authorName != null then s.authorName else "<anon>:${toString s.unnamedIndex}") (authored path));
  isNamed = builtins.all (s: s.authorName != null);
  # a path as Den writes a reference (`meta.aspect-chain` and `name`) -> the declared node
  byPath = lib.listToAttrs (
    map (id: lib.nameValuePair (builtins.toJSON (map (s: s.authorName) (authored declared.${id}))) id) (
      builtins.filter (id: !(places ? ${id}) && declared.${id} != [ ] && !(lib.last declared.${id}).structural) (lib.reverseList facts.nodes)
    )
  );
}
