{
  lib,
  policy,
  attributes,
  accepts,
  acceptance,
}:
let
  known = builtins.attrNames attributes;
  check =
    args:
    let
      unknown = builtins.attrNames (
        removeAttrs args [
          "users"
          "attributes"
        ]
      );
      bad = builtins.filter (key: !(attributes ? ${key})) (args.attributes or [ ]);
    in
    if unknown != [ ] then
      throw "den: den.batteries.user-attributes takes `attributes` and `users`, not `${lib.concatStringsSep "`, `" unknown}`"
    else if bad != [ ] then
      throw "den: den.batteries.user-attributes: `${builtins.head bad}` isn't a registered Den attribute (den.attributes)"
    else
      args;
  publish =
    args:
    {
      host,
      user ? null,
      ...
    }:
    if user != null || !(host ? id_hash) || !(accepts host "user-attributes") then
      [ ]
    else
      [ (policy.resolve { ${acceptance.userAttributesKey host args} = check args; }) ];
  expose =
    {
      host,
      user,
      home ? null,
      ...
    }@ctx:
    let
      prefix = acceptance.userAttributesPrefix host;
      names = lib.unique (
        lib.concatMap (
          k:
          let
            claim = ctx.${k};
          in
          if claim ? users && !(builtins.elem user.name claim.users) then [ ] else claim.attributes or known
        ) (builtins.filter (lib.hasPrefix prefix) (builtins.attrNames ctx))
      );
    in
    if home != null || !(host ? id_hash) then
      [ ]
    else
      map (k: policy.pipe.from k [ policy.pipe.expose ]) names;
in
{
  inherit check publish expose;
}
