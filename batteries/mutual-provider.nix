{ aspects, pathKey }:
{ host, user, ... }:
let
  offered = aspects.${user.name}.provides or { };
in
{
  includes =
    map
      (
        key:
        pathKey [
          user.name
          "provides"
          key
        ]
      )
      (
        builtins.filter (key: offered ? ${key}) [
          "to-hosts"
          host.name
        ]
      );
}
