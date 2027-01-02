# ONE TARGET, ONE BUILD. What a policy asks to be built is a target; every request for it is a support of that one target, and brings what
# stands where it is asked. Gen joins what they bring, each place once (gen-delivery `forward`), and calls the target's builder (`realize`).
# Where a target is published is another question: several outputs may show one target, and several targets may meet at one output. There
# a result is one finished thing, unless who makes it says by `contributionType` what it gives; those are folded by the types (gen-merge).
#
# support: { label; sources; }, source: { place; modules; covers ? [ ]; }, what stands at one place and which others it holds already.
# claim: { path; system; id; label; type; hint; value; }, a target as one request publishes it; `system` is null where the request says none.
{ lib, gen }:
let
  inherit (builtins) all attrNames concatMap filter groupBy head length toJSON;
  joined = { class, supports, terminal }:
    let
      every = concatMap (s: s.sources) supports;
      covered = lib.genAttrs (concatMap (p: p.covers or [ ]) every) (_: null);
      cell = modules: { bindings = { }; classes.${class} = modules; };
      cells = { target = [ ]; } // lib.listToAttrs (map (p: lib.nameValuePair "at ${p.place}" p.modules) every);
      routes.${class}.target = lib.concatLists (lib.imap0 (i: s: lib.imap0 (j: p: {
        name = p.place; producer = toString i; site = s.label; order = [ i j ];
        from = { inherit class; node = "at ${p.place}"; select = "declared"; }; recipe.importsAt = [ ];
      }) (filter (p: !(covered ? ${p.place})) s.sources)) supports);
      # Gen hands a target what reached it as one module; who builds is given the modules themselves
      terminals.${class} = a: if a.name == "target" then terminal (concatMap (m: (m { }).imports) a.modules) else null;
    in (gen.delivery.realize { } terminals (gen.delivery.forward { inherit routes; } terminals {
      nodes = builtins.mapAttrs (_: cell) cells;
      instanceIds = builtins.mapAttrs (_: ms: { ${class} = lib.genList toString (length ms); }) cells;
    }).projected).${class}.target;
  nameOf = path: "flake.${lib.concatMapStringsSep "." lib.strings.escapeNixIdentifier path}";
  listed = xs: if length xs < 2 then lib.concatStrings xs else "${builtins.concatStringsSep ", " (lib.init xs)} and ${lib.last xs}";
  folded = path: defs:
    lib.getAttrFromPath path (gen.merge.evalModuleTree { } (concatMap (d: [
      { _file = d.label; options = lib.setAttrByPath path (gen.merge.mkOption { inherit (d) type; }); }
      { _file = d.label; config = lib.setAttrByPath path d.value; }
    ]) defs)).config;
  # `below`: who publishes further down; what it gives is a field there
  settled = path: claims: below:
    let
      givers = if length claims == 1 then { only = claims; } else groupBy (c: c.id) claims;
      one = ds: let typed = filter (d: d.type != null) ds; in if typed == [ ] then head ds else head typed;
      own = map one (builtins.attrValues givers);
      inside = lib.mapAttrsToList (_: ds: let c = head ds; in { inherit (c) path label type; value = lib.setAttrByPath (lib.drop (length path) c.path) (settled c.path ds [ ]); }) (groupBy (c: toJSON c.path) below);
      shown = lib.mapAttrsToList (l: cs: l + lib.optionalString (length cs > 1) ", ${toString (length cs)} times") (groupBy (c: c.label) (own ++ inside));
    in
    if inside == [ ] && length own == 1 && (head own).type == null then (head own).value
    else if all (c: c.type != null) (own ++ inside) then
      folded ([ "flake" ] ++ path) (own ++ map (c: c // { inherit (head own) type; }) inside)
    else throw "den: ${nameOf path} is asked for by ${listed shown}: each gives one finished thing, and only one can stand there${
      lib.optionalString (inside != [ ]) ", with nothing else inside it (${listed (lib.unique (map (c: nameOf c.path) inside))})"
    }. Give each a path of its own (`intoAttr`), or leave this one to one owner and give the others none (`intoAttr = [ ]`), or ask once, in a scope that holds them all. Where each gives a part of it, each says so at its `policy.instantiate`: `contributionType = lib.types.lazyAttrsOf lib.types.raw;` for fields, or the type it has${
      lib.concatMapStrings (h: ". ${h}") (lib.unique (concatMap (c: c.hint) own))
    }";
in
{
  inherit joined;
  # every output, each read by itself: that an output is there asks nobody what it is
  publish = claims:
    let
      raw = groupBy (c: toJSON c.path) claims;
      # one path on several systems: `<name>@<system>`
      placed = concatMap (cs:
        let several = length cs > 1 && length (lib.unique (filter (s: s != null) (map (c: c.system) cs))) > 1; in
        map (c: if several && c.system != null then c // { path = lib.init c.path ++ [ "${lib.last c.path}@${c.system}" ]; } else c) cs
      ) (builtins.attrValues raw);
      at = groupBy (c: toJSON c.path) placed;
      above = path: lib.findFirst (p: at ? ${toJSON p}) null (lib.genList (n: lib.take (n + 1) path) (length path - 1));
      under = groupBy (c: toJSON (above c.path)) (filter (c: above c.path != null) placed);
    in
    map (k: let cs = at.${k}; inherit (head cs) path; in lib.setAttrByPath path (settled path cs (under.${k} or [ ])))
      (filter (k: above (head at.${k}).path == null) (attrNames at));
}
