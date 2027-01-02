# Declarations for a scope engine. The engine owns acceptance keys, admissions and effect execution.
{
  lib,
  policy,
  acceptance,
  accepts,
  ...
}:
let
  os =
    host:
    builtins.elem (host.class or null) [
      "nixos"
      "darwin"
    ];
  hostOnly = ctx: ctx ? host.id_hash && !(ctx ? user || ctx ? home);
  active = ctx: ctx ? host && os ctx.host && (ctx.home or null) == null;
  provide =
    host: class: intoPath: module:
    policy.provide {
      inherit class module;
      "path" = intoPath;
      receiver = host;
    };
  publish =
    ctx: key: value:
    lib.optional (hostOnly ctx) (policy.resolve { ${key} = value; });
in
{
  primary-user =
    { host, user, ... }@ctx:
    lib.optionals (active ctx) (
      lib.optional (host.class == "darwin") (
        provide host "darwin" [ ] { system.primaryUser = user.userName; }
      )
      ++ [ (provide host "wsl" [ "defaultUser" ] user.userName) ]
    );
  user-shell =
    shell:
    { host, user, ... }@ctx:
    lib.optional (active ctx) (
      provide host host.class [ ] (
        { pkgs, ... }:
        {
          programs.${shell}.enable = true;
        }
        // lib.optionalAttrs (host.class == "darwin") { environment.shells = [ pkgs.${shell} ]; }
      )
    );
  mutual-provider =
    transition: ctx:
    publish ctx (
      (if transition then acceptance.mutualProviderDefaultKey else acceptance.mutualProviderKey)
        ctx.host
    ) true;
  user-aspects =
    transition: users: ctx:
    if !(hostOnly ctx) || !(accepts ctx.host "user-aspects") then
      [ ]
    else if transition then
      publish ctx (acceptance.userAspectsDefaultKey ctx.host) true
    else
      publish ctx (acceptance.userAspectsKey ctx.host users) { inherit users; };
  packages =
    field: names:
    { host, class, ... }@ctx:
    lib.optional (
      active ctx
      && !(builtins.elem class [
        "nixos"
        "darwin"
      ])
    ) (provide host host.class [ ] { ${field}.packages = names; });
}
