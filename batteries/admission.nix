# Compare host policy references through the catalog selected by the caller.
{
  lib,
  schema,
  catalog,
}:
host: key:
let
  kind = host.kind or (builtins.head (lib.splitString ":" host.id_hash));
  layers = [
    (schema.${kind}.admits or { })
    (host.aspect.admits or { })
  ];
  contains = rule: builtins.any (v: builtins.elem catalog.${key} (v.${rule} or [ ])) layers;
in
if contains "deny" then
  false
else if builtins.any (v: (v.default or null) == "deny") layers && !(contains "allow") then
  throw "den: ${host.name} includes den.batteries.${key} but admits.default = \"deny\" and it is not in admits.allow; add it to admits.allow"
else
  true
