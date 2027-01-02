{
  lib,
  gen,
  hosts,
}:
let
  publicId = name: gen.identity.hashIdentity "host" [ "name" ] (_: name);
  ids = lib.genAttrs (map publicId (lib.concatMap builtins.attrNames (builtins.attrValues hosts))) (
    _: true
  );
  # A matching public id permits looking up the origin. It cannot select a declaration by itself.
  originOf =
    value:
    let
      id = value.id_hash or null;
      origin = value.hasAspect.__denOrigin or { };
    in
    if builtins.isString id && ids ? ${id} && origin.publicId or null == id then origin else { };
in
{
  inherit publicId originOf;
  internal =
    value:
    let
      origin = originOf value;
    in
    if origin ? position then value // { id_hash = origin.position; } else value;
}
