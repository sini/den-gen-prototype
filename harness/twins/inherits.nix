# A kind written from another kind: `inherits = [ den.schema.conf ]` reads the schema while the schema is read. `expected` is Den's.
{ denTest, lib, ... }:
let
  kinds =
    { den, ... }:
    {
      den.schema.conf.options.owner = lib.mkOption { default = "ops"; };
      den.schema.site = {
        inherits = [ den.schema.conf ];
        options.code = lib.mkOption { default = "s1"; };
      };
      den.schema.campus.inherits = [ den.schema.site ];
    };
  registry =
    { den, ... }:
    {
      options.den.campuses = lib.mkOption {
        type = lib.types.attrsOf (den.lib.schema.mkInstanceType { } den.schema.campus);
        default = { };
      };
      config.den.campuses.north.code = "n";
    };
  cell = parts: read: expected: denTest ({ den, config, ... }@args: { imports = [ kinds ] ++ parts; expr = read args; inherit expected; });
in
{
  flake.tests.inherits = {
    instance = cell [ registry ] ({ config, ... }: { inherit (config.den.campuses.north) name owner code; }) { name = "north"; owner = "ops"; code = "n"; };
    is-entity = cell [ ] ({ den, ... }: den.schema.campus.isEntity) true;
    names = cell [ ] ({ den, ... }: den.schema.campus.inherits) [ "site" ];
    # Den's own kinds take what a configuration adds to `conf`
    host = cell [ { den.hosts.x86_64-linux.igloo.owner = "me"; den.hosts.x86_64-linux.iceberg = { }; } ] ({ den, ... }: lib.mapAttrs (_: h: h.owner) den.hosts.x86_64-linux) { igloo = "me"; iceberg = "ops"; };
    # an unsupported or unknown statement elsewhere does not stop the read of a kind
    beside = cell [ { den.schema.campus.includes = [ (throw "an include was read") ]; } ] ({ den, ... }: den.schema.site.kind) "site";
    # a parent named by a string
    string = cell [ { den.schema.yard.inherits = [ "conf" ]; } ] ({ den, ... }: den.schema.yard.options.owner.default) "ops";
    circle = cell [ ({ den, ... }: { den.schema.a.inherits = [ den.schema.b ]; den.schema.b.inherits = [ den.schema.a ]; }) ] ({ den, ... }: den.schema.site.kind) "site";
  };
}
