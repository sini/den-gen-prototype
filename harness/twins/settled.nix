{
  denTest,
  lib,
  inputs,
  ...
}:
let
  test =
    mode:
    denTest (
      {
        den,
        igloo,
        config,
        gear,
        ...
      }:
      let
        p = den.lib.policy;
        is = x: mode == x;
        h = den.hosts.x86_64-linux.igloo;
        g = gear.kit;
        k = den.aspects.kit;
        a = den.policies.give;
        b = den.policies.cut;
        target = if is "qualified" then g else k;
        query = v: [
          (h.hasAspect v)
          (den.lib.__hasLandedAspect { entity = h; } v)
        ];
        read = c: builtins.filter (lib.hasPrefix "s-") (builtins.attrNames c.environment.etc);
      in
      {
        imports = [
          (inputs.den.namespace "gear" false)
        ]
        ++ lib.optional (is "later") { den.aspects.igloo.includes = [ b ]; };
        den.hosts.x86_64-linux.igloo.users.tux.classes = [ "user" ];
        den.hosts.x86_64-linux.iceberg = { };
        den.aspects.igloo.includes =
          if is "first" then
            [
              b
              a
            ]
          else if is "later" || is "self" || is "transfer" then
            [ a ]
          else
            [
              a
              b
            ];
        den.aspects.iceberg.includes = lib.optional (!(is "transfer")) a;
        den.aspects.kit.nixos.environment.etc.s-plain.text = "k";
        gear.kit.nixos.environment.etc.s-gear.text = "g";
        den.policies.give =
          { host, ... }:
          if is "self" then
            [ (p.exclude a) ]
          else if is "transfer" then
            [ (p.resolve.to.withIncludes "user" [ k ] { user = host.users.tux; }) ]
          else
            [ (p.include target) ];
        den.policies.cut =
          { host, ... }:
          if is "cycle" then
            [ (p.exclude den.policies.back) ]
          else
            [ (p.exclude (if is "aspect" || is "qualified" then target else a)) ];
        den.policies.back = { host, ... }: [ (p.exclude b) ];
        den.schema.host.includes = lib.optional (is "cycle") den.policies.back;
        expr =
          if is "self" || is "cycle" then
            read igloo
          else if is "transfer" then
            [
              (h.hasAspect k)
              (h.users.tux.hasAspect k)
              (igloo.environment.etc ? s-plain)
            ]
          else
            {
              member = query target;
              names = read igloo;
              sibling = read config.flake.nixosConfigurations.iceberg.config;
            };
      }
      // (
        if is "self" || is "cycle" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "self-dependent policy cut";
            };
          }
        else
          {
            expected =
              if is "transfer" then
                [
                  true
                  true
                  false
                ]
              else
                {
                  member = [
                    false
                    false
                  ];
                  names = [ ];
                  sibling = [ (if is "qualified" then "s-gear" else "s-plain") ];
                };
          }
      )
    );
in
{
  flake.tests.settlement = lib.genAttrs [
    "first"
    "last"
    "later"
    "self"
    "cycle"
    "aspect"
    "qualified"
    "transfer"
  ] test;
}
