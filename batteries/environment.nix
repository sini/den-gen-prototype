{
  lib,
  inputs,
  policy,
  class,
  option,
  systems ? [
    "nixos"
    "darwin"
  ],
  input,
  moduleKey ? "default",
  target,
  schemaIncludes ? [ ],
}:
let
  receives = u: builtins.elem class (u.classes or [ ]);
  supported = host: host ? class && builtins.elem host.class systems;
  auto = host: builtins.any receives (builtins.attrValues (host.users or { }));
  enabled = host: supported host && (host.${option}.enable or (auto host)) && auto host;
  defaultModule =
    host:
    if host.class == "external" then
      _: throw "den: ${option}: host `${host.name}` has class \"external\", which den never builds"
    else if !(inputs ? ${input}) then
      throw "den: ${class} battery requires inputs.${input} — add ${input} to your flake inputs or set den.hosts.<system>.<name>.${option}.module explicitly"
    else
      inputs.${input}."${host.class}Modules".${moduleKey};
  moduleFor = host: {
    key = "den:${option}-host-module";
    imports = [ (host.${option}.module or (defaultModule host)) ];
  };
  forMember =
    host: value:
    if lib.isFunction value then
      lib.setFunctionArgs (ctx: forMember host (value ctx)) (lib.functionArgs value)
    else if builtins.isAttrs value then
      removeAttrs value [
        host.class
        "os"
      ]
      // lib.optionalAttrs (value ? includes) {
        includes = map (forMember host) value.includes;
      }
    else
      value;
  send =
    host:
    policy.provide {
      class = host.class;
      module = moduleFor host;
      receiver = host;
    };
  forward =
    host: user:
    policy.route {
      fromClass = class;
      intoClass = host.class;
      "path" = target user.userName;
      receiver = host;
    };
in
{
  inherit
    supported
    receives
    class
    option
    enabled
    target
    defaultModule
    moduleFor
    ;
  hostOptions = { host, ... }: {
    options.${option} = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = auto host;
      };
      module = lib.mkOption {
        type = lib.types.deferredModule;
        default = defaultModule host;
      };
    };
  };
  hostPolicy =
    { host, ... }:
    lib.optionals (enabled host) (
      map (
        user:
        policy.resolve.withIncludes (
          [
            ({ host, user, ... }: [ (forward host user) ])
          ]
          ++ map (forMember host) schemaIncludes
        ) { inherit user; }
      ) (builtins.filter receives (builtins.attrValues host.users))
      ++ [
        (policy.provide {
          class = host.class;
          module = moduleFor host;
        })
      ]
    );
  hostSchema = { host, ... }: lib.optionals (enabled host) (map policy.include schemaIncludes);
  userPolicy =
    {
      host,
      user,
      home ? null,
      ...
    }:
    lib.optionals (home == null && supported host && receives user) [
      (forward host user)
      (send host)
    ];
}
