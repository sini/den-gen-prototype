{ denTest, lib, ... }:
let
  fields = [
    "hasAspect"
    "class"
    "system"
    "aspect"
    "id_hash"
    "own"
  ];
  test =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        field = lib.removePrefix "read-" mode;
        record = {
          name = "r";
          id_hash = "rid";
        }
        // (
          if mode == "authored" then { hasAspect = _: "author"; } else { ${field} = throw "UNREAD-${field}"; }
        );
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.schema.region = {
          isEntity = true;
          isolated = true;
        };
        den.aspects.igloo.includes = [ den.policies.open ];
        den.policies.open = { host, ... }: [ (p.resolve.to "region" { region = record; }) ];
        den.schema.region.includes = [ den.policies.fill ];
        den.policies.fill = { region, host, ... }: [
          (p.provide {
            receiver = host;
            class = "nixos";
            module.networking.hostName = if mode == "authored" then region.hasAspect { } else region.name;
          })
        ];
        expr =
          if lib.hasPrefix "read-" mode then
            (p.resolve.to "region" { region = record; }).value.region.${field}
          else
            igloo.networking.hostName;
      }
      // (
        if
          lib.hasPrefix "read-" mode
          || builtins.elem field [
            "aspect"
            "id_hash"
          ]
        then
          {
            expectedError = {
              type = "ThrownError";
              msg = "UNREAD-${field}";
            };
          }
        else
          {
            expected = if mode == "authored" then "author" else "r";
          }
      )
    );
in
{
  flake.tests.customRecord = lib.genAttrs (
    fields ++ map (x: "read-${x}") fields ++ [ "authored" ]
  ) test;
}
