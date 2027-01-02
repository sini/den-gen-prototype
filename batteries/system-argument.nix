withSystem: key:
let
  provide = platform: class: {
    ${class}.imports = [
      {
        key = "den.batteries.${key}/${platform}";
        _module.args.${key} = withSystem platform (args: args.${key});
      }
    ];
  };
  entity = record: if record ? class then provide record.system record.class else { };
in
{
  os = { host, ... }: entity host;
  member =
    { host, user, ... }: builtins.foldl' (a: class: a // provide host.system class) { } user.classes;
  home = { home, ... }: entity home;
}
