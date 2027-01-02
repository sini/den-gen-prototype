# A class module that names an entity the module system also supplies (`_module.args`): the three policies, and the same
# module written in an aspect function's result.
{ denTest, lib, ... }:
let
  module =
    { host, config, ... }:
    {
      networking.hostName = if builtins.isString host then host else host.name;
    };
  cell =
    policy: probe: name: warn:
    denTest (
      { den, igloo, ... }:
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.schema.host.collisionPolicy = policy;
        den.aspects.igloo = {
          nixos._module.args.host = "from-module-system";
          includes = [ den.aspects.probe ];
        };
        den.aspects.probe = probe;
        expr = {
          name = igloo.networking.hostName;
          warn = builtins.tryEval (builtins.filter (lib.hasInfix "collision") igloo.warnings);
        };
        expected = {
          inherit name;
          warn =
            if warn == null then
              {
                success = false;
                value = false;
              }
            else
              {
                success = true;
                value = [ "den: class module arg 'host' collision — ${warn}" ];
              };
        };
      }
    );
  cells = suffix: probe: {
    "test-error${suffix}" = cell "error" probe "igloo" null;
    "test-den-wins${suffix}" = cell "den-wins" probe "igloo" "den-wins, module-system value shadowed";
    "test-class-wins${suffix}" =
      cell "class-wins" probe "from-module-system"
        "class-wins, den value dropped";
  };
in
{
  flake.tests.collision =
    cells "" { nixos = module; } // cells "-in-result" ({ host, ... }: { nixos = module; });
}
