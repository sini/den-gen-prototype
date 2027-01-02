{ denTest, lib, ... }:
let
  fixture =
    names:
    denTest (
      {
        den,
        igloo,
        iceberg,
        ...
      }:
      let
        p = den.lib.policy;
        pol = den.policies;
        mark = name: p.include { nixos.environment.etc."model-${name}".text = name; };
        take = h: builtins.filter (lib.hasPrefix "model-") (builtins.attrNames h.environment.etc);
        read =
          x:
          let
            q = builtins.tryEval (builtins.deepSeq x x);
          in
          if q.success then q.value else "undefined";
      in
      {
        den.hosts.x86_64-linux = {
          igloo = { };
          iceberg = { };
        };
        den.policies.a = { host, ... }: [
          (p.exclude pol.b)
          (mark "a")
        ];
        den.policies.b = { host, ... }: [
          (p.exclude pol.a)
          (mark "b")
        ];
        den.policies.c = { host, ... }: [
          (p.exclude pol.a)
          (mark "c")
        ];
        den.policies.d = { host, ... }: [
          (p.exclude pol.d)
          (mark "d")
        ];
        den.policies.e = { host, ... }: [
          (p.exclude pol.d)
          (mark "e")
        ];
        den.aspects.igloo.includes = map (n: pol.${n}) (lib.stringToCharacters names);
        den.aspects.iceberg.includes = [ pol.a ];
        expr = [
          (read (take igloo))
          (take iceberg)
        ];
      }
    );
  sibling =
    beside:
    denTest (
      { den, igloo, ... }:
      let
        k = den.aspects;
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.aspects.x.nixos.environment.etc.model-x.text = "x";
        den.aspects.role = {
          includes = [ k.x ];
          excludes = [ k.x ];
        };
        den.aspects.igloo.includes = [ k.role ] ++ lib.optional beside k.x;
        expr = igloo.environment.etc ? model-x;
        expected = beside;
      }
    );
in
{
  flake.tests.cutModel =
    lib.genAttrs
      [
        "abc"
        "acb"
        "bac"
        "bca"
        "cab"
        "cba"
        "de"
        "ed"
        "d"
        "ab"
        "ba"
      ]
      (
        order:
        (fixture order)
        // {
          expected = [
            (
              if builtins.stringLength order == 3 then
                [
                  "model-b"
                  "model-c"
                ]
              else if lib.hasInfix "e" order then
                [ "model-e" ]
              else
                "undefined"
            )
            [ "model-a" ]
          ];
        }
      )
    // {
      below = sibling false;
      beside = sibling true;
    };
}
