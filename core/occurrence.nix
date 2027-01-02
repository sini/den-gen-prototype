# Who an aspect is, wherever it stands: the declaration it comes from and, for what a call gave, what it was called with. Every door
# that hands one out says so: Gen stamps what stands in the tree (`key` with `id_hash`, and the place of a function); what stands for it
# elsewhere, a changed copy or what a call gave, carries `meta.denOf`. Nothing is read off a last name.
#
#   of    "aspects:<key>", or "ful:<path>" for one of another tree
#   id    only where it is not the declaration itself: one call of it, by Gen's mint over its arguments. null: an argument holds what no
#         mint takes (a function, an entity), and nothing tells this call from another
#   aside  on one that is declared and stands in no tree (`settings`, core/kernel.nix): whoever lists it finds out whether it was changed
#   once  whether another of this identity is the same thing, so that one of them is enough: not where somebody changed the content
{ lib, gen }:
let
  inherit (gen.aspects) aspectKey pathKey parsePath;
  rootOf = "aspects:";
  # 1 and 1.0, which content can tell apart, are two. A text is what it says: Gen's mint leaves out the store paths it stands for, as `==` does.
  # An entity is a record of its own and not read for who it is
  inert = v:
    if builtins.isList v then map inert v
    else if builtins.isFloat v then { "den:float" = v; }
    else if !(builtins.isAttrs v) then v
    else if v ? id_hash then throw "an entity"
    else builtins.mapAttrs (_: inert) v;
  mint = of: fields:
    let r = builtins.tryEval (gen.identity.hashIdentity "den-call" ([ "aspect" ] ++ builtins.attrNames fields) (n: if n == "aspect" then of else inert fields.${n})); in
    if r.success then r.value else null;
  # Which store objects its texts stand for, each where it stands: null for none. `id` leaves them out, so an exclude takes the call whatever they are.
  # Two calls are one thing in delivery only where they are alike: otherwise each arrives, and no output lacks what one of them needs.
  pathsIn = v: let
      at = v: if builtins.isString v then builtins.getContext v else if builtins.isList v then map at v
        else if builtins.isAttrs v && !(v ? id_hash) then lib.mapAttrsToList (n: x: [ n (at x) ]) v else null;
      holds = v: if builtins.isString v then builtins.hasContext v else if builtins.isList v then builtins.any holds v
        else builtins.isAttrs v && !(v ? id_hash) && builtins.any holds (builtins.attrValues v);
    in if holds v then builtins.hashString "sha256" (builtins.toJSON (at v)) else null;
  # Which of these fields somebody wrote into a value that a door handed out; a door hands out none with a place. The one thing a place is asked
  # for, and only whether the content is still that of the tree: who it is does not hang on it. It goes when Gen takes a changed copy for a node of its own.
  written = names: v: lib.findFirst (at: at != null) null (map (n: builtins.unsafeGetAttrPos n v) names);
  isTyped = v: v ? key && v ? id_hash;
in
rec {
  inherit written;
  # what a door writes on what a call of `of` gave
  called = of: arguments: r: builtins.mapAttrs (_: x: x) r // { meta = r.meta or { } // { denOf = { inherit of; id = mint of { inherit arguments; }; paths = pathsIn arguments; }; }; };
  # the same of the `i`-th thing that one call gave: a part of it, and no call of its own
  calledPart = of: arguments: i: r: let v = called of { inherit arguments i; } r; in v // { meta = v.meta // { denOf = v.meta.denOf // { part = true; }; }; };
  # an aspect, or what stands for one -> its occurrence; null for what was never declared
  of =
    v:
    if !(builtins.isAttrs v) then null
    else if v ? meta.denOf then
      let
        m = v.meta.denOf;
        # a name given afterwards makes it another one
        renamed = written [ "name" ] v != null; once = written (builtins.filter (n: n != "meta" && n != "name") (lib.subtractLists v.__callable or [ ] (builtins.attrNames v))) v == null;
      in
      if m ? aside && !(m ? once) then at (lib.removePrefix rootOf m.of) renamed v // { inherit once; aside = true; } else
      if m ? beside then lib.optionalAttrs (m ? part) { inherit (m) part; } // { inherit (m) of once; inherit ((lib.findFirst (x: x.__includeElement or false && x.payload ? data."den:call") null v.includes).payload.data."den:call") id paths; }
      else if !(m ? id) || m ? once then m
      else lib.optionalAttrs (m ? part) { inherit (m) part; } // {
        inherit (m) of; paths = m.paths or null;
        id = if renamed && m.id != null then mint m.of { call = m.id; inherit (v) name; } else m.id;
        inherit once;
      }
    else if isTyped v then at v.key (written [ "name" ] v != null) v
    # a function that a function gave has no place: it was declared nowhere
    else if v.__guard or false && !(v ? key) && v.meta.loc or [ ] == [ ] then null
    else if v.__guard or false then let key = aspectKey v; in at key (v ? name && v.meta.loc or [ ] != [ ] && v.name != toString (lib.last v.meta.loc)) v
    else ofOther v;
  # The same of what somebody names. A set under `settings` that says nothing an aspect says reads back as it is written, for it may be data: where
  # it is named, the aspects in it say whose place it is.
  named =
    v:
    let
      o = of v; inside = n: let r = builtins.tryEval (if builtins.isAttrs v.${n} then named v.${n} else null); in if r.success then r.value else null;
      child = lib.findFirst (x: x.o != null && !(x.o ? id) && lib.hasPrefix rootOf x.o.of && lib.hasSuffix "/${x.n}" x.o.of) null (map (n: { inherit n; o = inside n; }) (builtins.attrNames v));
    in
    if o != null || !(builtins.isAttrs v) || v ? _type || v ? key || v ? name || v ? meta || v ? __functor || v ? outPath then o
    else if child == null then null else { of = lib.removeSuffix "/${child.n}" child.o.of; };
  # one of another tree says the path it has there, also where it stands in this one under a key
  ofOther = v: if builtins.isList (v.meta.denChain or null) && v.meta.denChain != [ ] then { of = "ful:${pathKey v.meta.denChain}"; } else null;
  # where it is listed: who it is no longer hangs on what is written into it from there on
  settled = v: if builtins.isAttrs v && !(v ? key) && (v ? meta.denOf.id || v ? meta.denOf.aside) && !(v.meta.denOf ? once) then v // { meta = v.meta // { denOf = of v; }; } else v;
  # a copy with a name of its own is the one of that name beside what it copies
  at = key: renamed: v: { of = rootOf + (if renamed && !(lib.hasPrefix "den:" key) then pathKey (lib.init (parsePath key) ++ [ v.name ]) else key); };
  # the key of the declared aspect it is, as a whole; null where it is a call or stands in another tree
  declared = o: if o == null || o ? id || !(lib.hasPrefix rootOf o.of) then null else lib.removePrefix rootOf o.of;
  # the same of a call: the aspect that was called
  makerOf = o: if o == null then null else declared (removeAttrs o [ "id" ]);
  isCall = o: o != null && o ? id;
  # a call as it stands in a list, where it is settled; of what it gave, the call itself alone
  isListed = v: v ? meta.denOf.once && !(v.meta.denOf ? part);
  # whether one of `cut` takes `o`: a declaration takes what is nested in it and every call, a call its equals
  covers = cut: o: o != null && builtins.any (c:
    if !(c ? id) then c.of == o.of || lib.hasPrefix "${c.of}/" o.of
    else c.of == o.of && o ? id && (if c.id == null then throw (untold c) else c.id == o.id)) cut;
  # whether content may hold what its scope gives it, so that an equal one of another scope is not the same
  isApplied = c: lib.isFunction c || builtins.isList c || builtins.isAttrs c && (c ? imports || c ? _type);
  # the same of a thing that stands somewhere
  takes = cut: v: cut != [ ] && builtins.isAttrs v && (covers cut (of v) || !(v ? meta.denOf) && covers cut (ofOther v));
  # What stands in a graph by a name that it shares with the same thing in an equal call: { at; of; name; }, or null where it stands for itself
  # alone. `above`: this of what it is written in. `id`: its id in the graph, `by`: { of; given; } of what a function gave. A part is known by
  # the call and where it is written in it, one that a function gave also by whom that was given. `of`: the aspect that was called, to be asked
  # first: the name reads what the call was given, and is asked only where another call of that aspect stands. It may be null, as `id` may.
  #
  # Gen writes the whole way of what the configuration declares into one segment, and for what a function gave a segment for each step. A part
  # with a name of its own stands by itself, and is left as it is.
  shared = above: id: by: v:
    let
      o = of v;
      way = x: let m = builtins.match "(.*)/includes/(\\[.*)" x; in if m == null then null else { by = builtins.head m; path = builtins.fromJSON (lib.last m); };
      here = if by == null then id else by.of; a = way above.at; b = way here; n = builtins.length a.path;
      part = if lib.hasPrefix "${above.at}/includes/" here then lib.removePrefix "${above.at}/includes/" here
        else if a != null && b != null && a.by == b.by && lib.take n b.path == a.path then first (lib.drop n b.path) else null;
      # the first of a list is the first in both ways of writing it; further ones may have moved up where something before them fell away
      first = p: if lib.take 2 p == [ "imports" 0 ] then first (lib.drop 2 p) else if p == [ "includes" 0 ] then "0" else p;
    in
    if builtins.isAttrs v && v ? meta.denOf.once then (if o.once then { at = id; inherit (o) of; name = if o ? id && o.id == null then null else builtins.toJSON ([ o.of o.id or "declared" ] ++ lib.optional (o.paths or null != null) o.paths); } else null)
    # What a function gave is written in what stands round it and does not say by itself that one gave it, nor what that one was given: as it is
    # read here it is nobody's equal, but for what the door itself marked. Gen's own nodes say it.
    else if above == null || !(builtins.isString id) || by == null && !(v ? id_hash) || part == null then null
    else { at = id; inherit (above) of; name = if above.name == null then null else builtins.toJSON [ above.name part (if by == null then { } else by.given) ]; };
  # Hosts are read together, and who names a call that nothing tells from another is refused alone: a walk goes by what tells, and `untoldOf`, where
  # such a call stands below such a name, is why what is built there is refused (core/cuts.nix)
  telling = builtins.filter (c: !(c ? id && c.id == null));
  untoldOf = cut: v: lib.findFirst (c: c ? id && c.id == null && builtins.isAttrs v && v ? meta.denOf && isCall (of v) && (of v).of == c.of) null cut;
  untold = c: "den: a call of `${builtins.replaceStrings [ "aspects:den:" "aspects:" "ful:" "/" ] [ "den." "den.aspects." "den.ful." "." ] c.of}` is asked for, and one of its arguments holds a function or an entity, so nothing tells it from another call; write the aspect that is called, which takes every call of it";
}
