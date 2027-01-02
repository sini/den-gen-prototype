# A policy that places an entity hands over its record, and may say more of it: `resolve.to "host" { host = h // { zone = "env"; }; }`, and so a home or a user. That is the
# same entity with more said about it. What is changed is a contribution to the entity where it stands, joined before anything there reads it;
# the registry, and who reads it from elsewhere, have it as it was declared (Den, too).
#
# A field is changed where the registry has none, or where it is written elsewhere than the registry's. Several policies may change one record:
# a field that two changed must say one value, and is refused by name where it is read. Den keeps the first policy's record whole.
# known: the registry's record, handed: [ { by; record; } ] -> the fields that are as they were handed
{ lib }:
known: label: handed:
let
  at = builtins.unsafeGetAttrPos;
  changed = n: x: x.record ? ${n} && (!(known ? ${n}) || at n x.record != at n known);
  # what the kernel makes of an entity, and what belongs to who asks for a build (core/targets.nix)
  made = [ "aspects" "hasAspect" "id_hash" "instantiate" "intoAttr" "mainModule" "name" "pkgs" "resolved" "system" ];
  # what the registry fills in itself: here the change alone counts
  filled = [ "aspect" "excludes" "host" "includes" "settings" "user" "users" ];
  names = lib.subtractLists made (builtins.attrNames (lib.mergeAttrsList (map (x: x.record) handed)));
in
lib.listToAttrs (lib.concatMap (n:
  let
    by = builtins.filter (changed n) handed;
    first = (builtins.head (if by == [ ] then builtins.filter (x: x.record ? ${n}) handed else by)).record.${n};
  in lib.optional (by != [ ] || !(builtins.elem n filled)) (lib.nameValuePair n (
    if by != [ ] && n == "users" then
      throw "den: ${builtins.concatStringsSep " and " (map (x: x.by) by)} hands over ${label} with other `users`. Who is its user is said by `resolve.to \"user\"` at it, or where it is declared"
    else if builtins.all (x: x.record.${n} == first) (lib.drop 1 by) then first
    else throw "den: ${builtins.concatStringsSep " and " (map (x: x.by) by)} each say another `${n}` of ${label}. Say it in one of them, or where it is declared"
  ))
) names)
