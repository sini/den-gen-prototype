# Which declaration a policy value was made from. What `den.policies` holds shows Den's three fields and no more, so its place is read
# off its name and the positions of its arguments. One declared on an aspect carries where it is declared (`__declared`): that and
# its name are its identity, with the place its header is written in.
let
  fields = [
    "__isPolicy"
    "fn"
    "name"
  ];
  at = field: builtins.unsafeGetAttrPos field;
  owned = stamp: v: builtins.all (k: at k stamp != null && at k stamp == at k v) fields;
  request = {
    readPolicySite = true;
  };
  requestBody = {
    readPolicyBody = true;
  };
  empty = site: name: body: {
    __isPolicy = true;
    inherit name;
    # `readsScope` knows this function by the name of its argument
    fn =
      policyArguments:
      if
        builtins.isAttrs policyArguments
        && policyArguments ? readPolicySite
        && at "readPolicySite" policyArguments == at "readPolicySite" request
      then
        site
      else if
        builtins.isAttrs policyArguments
        && policyArguments ? readPolicyBody
        && at "readPolicyBody" policyArguments == at "readPolicyBody" requestBody
      then
        body
      else
        body policyArguments;
  };
  channel = p: {
    __isPolicy = true;
    inherit (p) name fn;
  };
  global = name: fn: {
    __isPolicy = true;
    inherit name fn;
  };
  local = name: fn: __declared: {
    __isPolicy = true;
    inherit name fn __declared;
  };
  copy = __wraps: { inherit __wraps; };
  # What a copy by Den's `strict`, `when` or `for` was made of; null for one that was changed afterwards, or where somebody else wrote `__wraps`
  # or took it from another copy. The registry may have given the copy a name.
  wrapped = v:
    let
      made = v.__denWrap or { core = v.__wraps; wraps = v.__wraps; };
      byRegistry = builtins.filter (k: at k v == at k (global "" null)) [ "fn" "name" ];
      # without what Den adds, and with every other field as it was: compared in place, for a function that was taken out is equal to nothing
      bare = x: removeAttrs x ([ "__strict" "__wraps" "__denWrap" "__declared" ] ++ byRegistry);
    in
    if v ? __wraps && at "__wraps" v == at "__wraps" (copy null) && bare v == bare made.core then made.wraps else null;
  # A position can tell two policies apart, and only that: a `fn` known to be written elsewhere is another policy, known by its
  # place. One that is not known to be is not thereby shown to be untouched.
  replaced = v: at "fn" v != null && at "fn" v != at "fn" (local null null null);
  signature =
    fn:
    let
      args = if builtins.isFunction fn then builtins.functionArgs fn else fn.__functionArgs or { };
    in
    builtins.mapAttrs (k: _: at k args) args;
in
rec {
  inherit copy;
  # An exclude of a policy takes that record, by its declaration (`origin`), or that very value where there is none, and what Den's own copies wrap.
  # Never a name. `xs`: the policies it may take -> an exclude, as `cutOf` has it -> those it takes, each looked for by its declaration.
  taken = xs: let
      kin = v: if v == null then [ ] else [ { origin = path v; value = v; } ] ++ kin (wrapped v);
      known = map (x: { inherit x; kin = (if x.origin or null != null then [ { inherit (x) origin; } ] else [ ]) ++ (if x ? value then kin (builtins.head x.value) else [ ]); }) xs;
      byOrigin = builtins.zipAttrsWith (_: of: of) (map (k: builtins.listToAttrs (map (y: { name = y.origin; value = k.x; }) (builtins.filter (y: y.origin != null) k.kin))) known);
    in c: if c.origin != null then byOrigin.${c.origin} or [ ] else map (k: k.x) (builtins.filter (k: builtins.any (y: y.origin == null && c.ref == y.value) k.kin) known);
  # the declaration a policy is, or is a copy of by Den's `strict`, `when` or `for`; null where neither is known
  registration = v: let o = path v; w = wrapped v; in if o != null then o else if w != null then registration w else null;
  # Whether a function that names no argument can read what it is given. `x:` can, and `{ ... }@x:`; `{ ... }:` cannot, and `_:` says it
  # does not. Only its pattern is looked at.
  readsScope =
    fn:
    let
      binder = builtins.match ".*<(varpat|attrspat)( ellipsis=\"1\")?( name=\"([^\"]*)\")? ?/?>.*" (builtins.toXML fn);
      name = if binder == null then "" else builtins.elemAt binder 3;
    in
    if !(builtins.isFunction fn) then true
    else if name == "policyArguments" then readsScope (fn requestBody)
    else name != null && name != "_";
  bodyOf = origin: f: let fn = if f.meta.__denFul or false then f.__fn else f; in if origin != null && builtins.isFunction fn && (let r = builtins.fromJSON origin; in r ? loc && !(r ? scope)) then fn requestBody else fn;
  group = includes: { inherit includes; };
  isGroup = v:
    let pos = at "includes" (group [ ]);
    in builtins.isAttrs v && pos != null && at "includes" v == pos;
  inherit channel;
  isChannel = p: p.__isPolicy or false && builtins.attrNames p == fields && owned (channel { }) p;
  path =
    v:
    let
      r = record v;
    in
    if r == null then null else builtins.toJSON r;
  # where an aspect's policy is declared, without the place its body is written in; null for a policy with no such address
  address =
    origin:
    let
      r = builtins.fromJSON origin;
    in
    if r.scope or null == "aspect" then builtins.toJSON (removeAttrs r [ "sites" ]) else null;
  declare =
    loc: file: name: fn:
    if
      loc != [
        "den"
        "policies"
        name
      ]
    then
      local name fn {
        inherit loc;
        file = builtins.unsafeDiscardStringContext (toString file);
        # two written in two places are two, whatever evaluation brought them to one address
        sites = let r = builtins.tryEval (builtins.deepSeq (signature fn) (signature fn)); in if r.success then r.value else { };
      }
    else if signature fn == { } && builtins.isFunction fn then
      empty { inherit file loc; } name fn
    else
      global name fn;
  record =
    v:
    let
      sites = signature v.fn;
    in
    if !(v.__isPolicy or false) then
      null
    else if v ? __wraps then
      null
    else if v ? __declared then
      if replaced v then null else v.__declared // { inherit (v) name; scope = "aspect"; }
    else if builtins.attrNames v != fields then
      null
    else if owned (empty null "" null) v then
      v.fn request
    else if !(owned (global "" null) v) || sites == { } || builtins.elem null (builtins.attrValues sites) then
      null
    else
      {
        scope = "global";
        inherit sites;
        inherit (v) name;
      };
}
