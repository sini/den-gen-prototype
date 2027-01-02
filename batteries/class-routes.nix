# The member arm still delivers when the host's automatic detection is disabled.
{ lib, inputs }:
let
  env = {
    inherit lib inputs;
    policy = null;
  };
  hjem = import ./hjem.nix env;
  maid = import ./maid.nix env;
  wsl = import ./wsl.nix env;
  environments = [
    hjem
    maid
  ];
  uses =
    host: user: e:
    e.supported host && e.receives user;
  windows = host: host.class == "nixos" && host.wsl.enable or false;
  destination = {
    fromClass = "wsl";
    at = [ "wsl" ];
  };
in
{
  classes = {
    hjem.description = "Hjem user environment";
    maid.description = "nix-maid user environment";
    wsl.description = "WSL support class forwarding to host OS";
  };
  schema = {
    file = "<environment batteries>";
    value.host.imports = [
      ({ config, ... }: hjem.hostOptions { host = config; })
      ({ config, ... }: maid.hostOptions { host = config; })
      wsl.hostOptions
    ];
  };
  plan =
    {
      nodes,
      keys,
      hostOf,
      builds,
      route,
      forwardAt,
      forwardModule,
      at,
    }:
    let
      hosts = builtins.filter (k: nodes.${k}.kind == "host" && builds ? ${k}) keys;
      hostKey = k: if nodes.${k}.kind == "host" then k else hostOf k;
      record = k: nodes.${k}.record;
      active =
        k:
        if nodes.${k}.kind != "user" then
          [ ]
        else
          builtins.filter (uses (record (hostKey k)) (record k)) environments;
      wslAt =
        k:
        builtins.elem nodes.${k}.kind [
          "host"
          "user"
        ]
        && windows (record (hostKey k));
      classesAt = k: map (e: e.class) (active k) ++ lib.optional (wslAt k) "wsl";
      routesAt =
        i: k:
        let
          h = hostKey k;
        in
        map (
          e:
          route h "${e.class}:${k}" [ 6 i ] {
            inherit (e) class;
            node = k;
          } (e.target (record k).userName)
        ) (active k)
        ++ lib.optional (wslAt k) (
          route h "wsl:${k}" [ 7 i ] {
            class = "wsl";
            node = k;
          } (forwardAt destination)
        );
      modulesAt =
        k:
        let
          host = record k;
          needed = e: e.supported host && builtins.any e.receives (builtins.attrValues host.users);
        in
        map (e: e.moduleFor host) (builtins.filter needed environments)
        ++ lib.optionals (windows host) [
          {
            imports = [ host.wsl.module ];
            wsl.enable = true;
          }
          (forwardModule destination)
        ];
    in
    {
      inherit classesAt;
      routes = lib.concatLists (lib.imap0 routesAt keys);
      modules = map (k: at builds.${k}.class k (modulesAt k)) hosts;
    };
}
