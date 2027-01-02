{ lib, inputs }:
let
  at =
    dir:
    let
      root = toString dir;
      entries = if builtins.pathExists root then builtins.readDir root else { };
      selected = lib.filterAttrs (name: kind: kind == "directory" && lib.hasPrefix "_" name) entries;
    in
    lib.mapAttrs' (
      name: _:
      lib.nameValuePair (lib.removePrefix "_" name) {
        imports = [ (inputs.import-tree "${root}/${name}") ];
      }
    ) selected;
in
{
  __functor = _: at;
  provides = {
    host = root: { host, ... }: at "${toString root}/${host.name}";
    user = root: { user, ... }: at "${toString root}/${user.name}";
    home = root: { home, ... }: at "${toString root}/${home.name}";
  };
}
