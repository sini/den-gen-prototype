# A frame closes its own positive firings before any child can observe them.
{
  gen,
  lib,
  kinds,
  fire,
  # a scope -> the place it is, settled as the entity it holds, or null
  placeOf,
  roots,
}:
let
  inherit (builtins)
    any
    attrNames
    attrValues
    concatMap
    elem
    filter
    groupBy
    head
    length
    mapAttrs
    ;
  mint = gen.identity.hashIdentity;
  early = import ./early-binding.nix;
  who = import ./occurrence.nix { inherit lib gen; };
  identity =
    kind: value:
    let
      original = (import ./early-binding.nix).authored value;
      checked = if !builtins.isAttrs original then original else mapAttrs (
        name: v: if builtins.isFunction v then throw "den: a lambda in an identity position at ${kind}.${name}" else v
      ) original;
    in value.id_hash or (mint "den-inline" [ "kind" "value" ] (k: { inherit kind; value = checked; }.${k}));
  target = d: d.payload.scopeTarget or null;
  create = d: target d != null && target d != "flake-parts";
  # A child is located before its content is needed.
  own = f: d: mapAttrs (kind: v:
    if kinds.${target d}.isEntity or false && !(d.terminal or false) then
      v.id_hash or (
        if f.kind == kind && (v.name or kind) == f.name && f.sources ? ${kind} then
          f.sources.${kind}
        else mint "den-inline" [ "parent" "kind" "name" ] (k: {
          parent = f.key;
          inherit kind;
          name = v.name or kind;
        }.${k})
      )
    # what is no record is what it was where it is the same text (`system`)
    else if builtins.isString v && f.sources ? ${kind} && builtins.isString (f.context.${kind} or null) && f.context.${kind} == v then
      f.sources.${kind}
    # and a record handed on as it stands here is the one that stands here
    else if builtins.isAttrs v && !(v ? id_hash) && f.sources ? ${kind} && f ? bindings && identity kind v == identity kind f.context.${kind} then
      f.sources.${kind}
    else identity kind (
      if kind == "host" && d.terminal or false then removeAttrs v [ "instantiate" ] else v
    )
  ) d.payload.bindings;
  creatorOf = support: [ (support.creator or support.policy) (support.index or support.item) ];
  same = f: d:
    let
      targetKind = target d;
      prior = f.context.${targetKind} or null;
      next = d.payload.bindings.${targetKind} or null;
      reentry = f.kind == targetKind && prior != null && next != null && f ? bindings;
    in f.sources // own f d == f.sources && (
      !reentry || creatorOf (head f.supports) == creatorOf d.support
      || identity targetKind prior == identity targetKind next
      || throw "den: two different records for ${f.label} from ${(head f.supports).policy}, ${d.support.policy}"
    );
  routing = f: d: create d && !(kinds.${target d}.isEntity or false) && same f d;
  invoke =
    f:
    let
      # What cannot be told from another record is refused where the scope is opened, if its policy survives.
      here = fire f (d:
        if !(create d) then null else
        let r = builtins.tryEval (routing f d || target d == f.kind && d.payload.scopeIncludes or [ ] != [ ] && same f d); in if r.success && r.value then target d else null);
      outputs = here.effects;
      paired = d: d.payload.scopeTarget or null == "host" && any (x:
        x.ctor == "realize" && x.target.name or null == d.payload.bindings.host.name
        && x.target.system or null == d.payload.bindings.host.system
      ) outputs;
    in here // {
      bound = { inherit (here) context sources; };
      fired = map (d: d // { terminal = paired d; }) outputs;
      direct = map (d: d // { terminal = paired d; }) here.original;
    };
  child =
    f: d:
    let
      kind = target d;
      bindings = d.payload.bindings;
      ids = own f d;
      sources = removeAttrs f.bound.sources [ "self" ] // ids;
      introduced = filter (n: f.sources.${n} or null != ids.${n}) (attrNames ids);
      label =
        if bindings ? ${kind} then
          kind
        else if introduced != [ ] then
          head introduced
        else
          kind;
      name = bindings.${label}.name or label;
      key = mint "den-scope" [ "kind" "bindings" "parent" ] (
        k:
        {
          inherit kind;
          bindings = ids;
          parent = f.key;
        }
        .${k}
      );
      above = f.above ++ [ f ];
    in
    if any (a: a.kind == kind && (a.sources == sources || (a.name == name && bindings ? ${label} && !(bindings.${label} ? id_hash)))) above then
      throw "den: policy `${d.support.policy}` creates ${kind} `${name}` again below itself at ${f.label}"
    else if kind == f.kind && name == f.name then
      throw "den: two different records for ${f.label}"
    else
      {
        inherit
          key
          kind
          sources
          name
          above
          bindings
          ;
        parent = f.key;
        # whether it, or a scope above it, lets nothing out
        hidden = f.hidden or false || kinds.${kind}.isolated or false;
        label = "${f.label}/${kind}:${name}";
        waiting = f.pending;
        inherit (f.opened) before;
        upper = f.asks;
        context = removeAttrs f.bound.context [ "self" ] // bindings;
      };
  open =
    frame:
    let
      here = invoke f;
      own = {
        inherit (here) fired direct pending bound settledHere gives graph isRead excluded aimed excludedBelow doubtful asks aside held lists regs unmet;
        # what it hands on, beside what it was handed itself
        opened = { inherit (here) before; };
        children = childrenOf f;
        # the place's own questions, then those of the scopes opened below it
        asked = {
          inherit (here.asked) question;
          kids = j: if j == 0 then here.asked.kids 0 else if j <= length f.children then (builtins.elemAt f.children (j - 1)).asked else null;
        };
      };
      # who is an entity asks by its own name, and nothing here
      place = placeOf frame;
      f = frame // mapAttrs (n: v: if place == null then v else if n == "asked" then null else place.${n}) own;
    in
    f;
  childrenOf =
    f:
    let
      candidates = filter (d: create d && !(routing f d || (target d == f.kind && same f d))) f.fired;
      occurrences = map (d: {
        inherit d;
        frame = child f d;
      }) candidates;
      named = groupBy (
        o:
        builtins.toJSON [
          o.frame.kind
          o.frame.name
        ]
      ) occurrences;
      conflict = lib.findFirst (xs: any (o: o.frame.key != (head xs).frame.key) xs) null (
        attrValues named
      );
      joined = groupBy (o: o.frame.key) occurrences;
      next =
        ask: xs:
        let
          frame = (head xs).frame;
          creator = o: creatorOf o.d.support;
          creators = lib.unique (map creator xs);
          describe = o:
            let s = o.d.support;
            in if builtins.all (x: x.d.support.policy == s.policy) xs then
              "${s.policy} item ${toString (s.index or s.item)}"
            else s.policy;
          record = o: mapAttrs identity o.d.payload.bindings;
          cut = f.excludedBelow (lib.unique (map (o: o.d.support.creator) xs));
          # What a host or a user excludes is no longer there to be asked for, nor what only that brought. An early yes about it is refused.
          gone = if f ? initial then filter (t: t != null) (map who.of (filter (r: !(r.__isPolicy or false)) cut)) else [ ];
          asked = n: v: if !(f.survives ? ${n}) then v else v // {
            hasAspect = early.asking (ref:
              if v.hasAspect ref && !(who.covers gone (who.of ref)) && f.survives.${n} ref then true
              else throw "den: pending hasAspect at ${frame.label} for an aspect that is excluded above it; ${early.instead}");
          };
          # The record each of them hands over. An entity of a registry is joined with it where it stands (`saidAt`, kernel.nix); of any other kind this
          # is all there is, so what two of them say is joined here.
          handed = map (o: { by = "policy `${o.d.support.policy}`"; record = o.d.payload.bindings.${frame.kind} or { }; }) xs;
          told = if length xs < 2 || kinds.${frame.kind}.registry != null || !(frame.context.${frame.kind} or null ? id_hash) then frame.context
            else frame.context // { ${frame.kind} = frame.context.${frame.kind} // import ./handed.nix { inherit lib; } { } frame.label handed; };
          agree = builtins.tryEval (builtins.all (o: record o == record (head xs)) (builtins.tail xs));
          check = if builtins.length creators < 2 || (agree.success && agree.value) then true
            else throw "den: two different records for ${frame.label} from ${lib.concatStringsSep ", " (map describe xs)}";
        in builtins.seq check (open (
          frame
          // {
            inherit check ask;
            # what is excluded everywhere it was made, and above
            inherit cut;
            context = if gone == [ ] then told else mapAttrs asked told;
            # and what may be, for all that is known
            doubt = f.doubtful;
            supports = builtins.seq check (map (o: o.d.support) xs);
            inherit handed;
            includes = concatMap (o: o.d.payload.scopeIncludes or [ ]) xs;
          }
        ));
    in
    if conflict != null then
      throw "den: two different records for ${(head conflict).frame.label}"
    else
      lib.imap0 (j: next (if f.ask or null == null then null else f.ask.kid (1 + j))) (attrValues joined);
  tree = map open roots;
  walk =
    edges:
    (gen.graph.expandPreorder { } {
      roots = tree;
      key = f: f.key;
      inherit edges;
    }).nodes;
  read = f: f // { fired = f.direct; children = map read f.children; };
  all = map read (walk (f: f.children));
in
{
  inherit open all;
  opened = tree;
  tree = map read tree;
  through = stop: walk (f: if stop f then [ ] else f.children);
}
