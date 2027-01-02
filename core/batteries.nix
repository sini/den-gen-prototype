# Den's batteries on the kernel. The catalog is batteries/registry.nix; those that are one fixed aspect are declared here
# beside a configuration's own aspects, with no privilege, as `den:batteries:<name>`, and the catalog's entry is that
# aspect read back, so an include by value and one by name are one node. The others are functions returning an aspect.
{
  lib,
  gen,
  # the declared aspects as read back, the declared classes and attributes
  aspects,
  # the same as a configuration reads them
  read,
  classes,
  attributes,
  # what a battery's own arguments supply (batteries/default.nix): `inputs`, `withSystem`, `policy`, `den`
  args ? { },
  # what a configuration adds: raw definitions of `den.batteries`
  definitions ? [ ],
}:
let
  bound = import ../batteries/bind.nix {
    inherit lib aspects;
    A = gen.aspects;
    classesDecl = classes;
    channelsDecl = attributes;
    batteryArgs = args;
  };
  nameOf = n: "den:batteries:${n}";
  who = import ./occurrence.nix { inherit lib gen; };
  battery = n: "aspects:${nameOf n}";
  fixed = builtins.filter (n: bound.batteryAspects ? ${nameOf n}) (
    builtins.attrNames bound.public.batteries
  );
  # the names of the top level under another name, through conditions and merges
  renamed =
    v:
    if v._type or null == "if" || v._type or null == "override" then
      v // { content = renamed v.content; }
    else if v._type or null == "merge" then
      v // { contents = map renamed v.contents; }
    else
      lib.mapAttrs' (n: lib.nameValuePair (nameOf n)) v;
  added = map (d: d // { value = renamed d.value; }) definitions;
  prefix = nameOf "";
  own = lib.mapAttrs' (n: _: lib.nameValuePair (lib.removePrefix prefix n) read.${n}) (
    lib.filterAttrs (
      n: _:
      lib.hasPrefix prefix n
      && !(bound.batteryAspects ? ${n})
      && !(lib.hasInfix ":" (lib.removePrefix prefix n))
    ) aspects
  );
  meta.aspect-chain = [
    "den"
    "batteries"
  ];
  # by value: the declared aspect, its public name and its call
  referenced =
    n: entry:
    # one written as a function has no key: it is named by the place it was declared at
    if gen.aspects.isGuardLeaf aspects.${nameOf n} then
      aspects.${nameOf n} // { meta = aspects.${nameOf n}.meta or { } // meta; }
    else
      (if builtins.elem n called then entry else removeAttrs entry [ "__functor" ])
      // {
        inherit (aspects.${nameOf n}) key id_hash;
        meta = entry.meta or { } // meta;
      };
  # the declared batteries that are also functions
  called = [
    "user-aspects"
    "mutual-provider"
  ];
  # what a battery returns stands where it is included: its place is its includer's, not the catalog's
  placed =
    name: entry:
    if entry ? __functor then
      entry
      // {
        # the battery itself names every call of it
        meta = entry.meta or { } // { denOf.of = battery name; };
        __functor =
          self: x:
          let
            r = entry.__functor self x;
          in
          if builtins.isAttrs r then who.called (battery name) x (removeAttrs r [ "meta" ]) else r;
      }
    else
      entry;
  api = (import ./policy-api.nix { inherit lib; }).policy;
  userAttributes =
    params:
    let
      requests = import ../batteries/user-attributes.nix {
        inherit lib attributes;
        policy = api;
        accepts = import ../batteries/admission.nix {
          inherit lib;
          schema = args.den.schema or { };
          catalog = entries;
        };
        acceptance.userAttributesKey =
          host: claim:
          "den:expose:"
          + builtins.toJSON [
            host.id_hash
            claim
          ];
      };
    in
    {
      includes = [ (api.mkPolicy "user-attributes" (requests.publish params)) ];
    };
  entries =
    own
    // builtins.mapAttrs placed bound.public.batteries
    // lib.genAttrs fixed (n: referenced n bound.public.batteries.${n})
    // {
      # a class of the including entity delivered as another; a source, receiver or adapter of its own is a policy's
      host-aspects = {
        name = "host-aspects";
        includes = [ (api.mkPolicy "host-aspects-project" (import ../batteries/host-aspects.nix api)) ];
      };
      user-attributes = userAttributes { } // {
        __functor = _: userAttributes;
      };
      forward.__functor = _: spec:
        let
          plan = import ../batteries/forward.nix { inherit lib classes; policy = api; } spec;
          simple = x: builtins.attrNames x == [ "fromClass" "intoClass" "path" ] && builtins.isList x.path;
        in if builtins.all simple plan.items then { "den:forwards" = plan.forwardsDecl; }
        else { includes = [ (api.mkPolicy "forward" plan.effects) ]; };
      user-aspects = referenced "user-aspects" bound.public.batteries.user-aspects // {
        __functor =
          _:
          { users }:
          # one call of it; as in Den an exclude of the battery itself keeps its calls
          who.called "${battery "user-aspects"}()" { inherit users; } (removeAttrs (bound.public.batteries.user-aspects { inherit users; }) [
            "includes"
            "meta"
          ]
          // {
            "den:accepts" = [ { inherit users; } ];
          });
      };
    };
in
{
  aspects = bound.batteryAspects // {
    # what a host accepts from its users is a declaration on the host, which the kernel reads (`accepted`)
    ${nameOf "mutual-provider"}."den:accepts" = [ { provides = true; } ];
    ${nameOf "user-aspects"}."den:accepts" = [ { users = null; } ];
  };
  inherit entries;
  environments = import ../batteries/class-routes.nix {
    inherit lib;
    inputs = args.inputs or { };
  };
  definitions = added;
}
