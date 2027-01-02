{ denTest, lib, ... }:
{
  flake.tests.reference-shapes = lib.genAttrs [ "host" "kind" "aspect" ] (
    site:
    lib.genAttrs
      [
        "none"
        "one"
        "string"
        "nested"
        "empty"
        "integer"
        "bool"
        "null"
        "nestedString"
      ]
      (
        what:
        denTest (
          { den, igloo, ... }:
          let
            x = den.aspects.x;
            refs =
              {
                none = [ ];
                one = [ x ];
                string = [ "x" ];
                nested = [ [ x ] ];
                empty = [ [ ] ];
                integer = [ 42 ];
                bool = [ true ];
                null = [ null ];
                nestedString = [ [ "x" ] ];
              }
              .${what};
          in
          {
            imports = [
              {
                host.den.hosts.x86_64-linux.igloo.excludes = refs;
                kind.den.schema.host.excludes = refs;
                aspect.den.aspects.igloo.excludes = refs;
              }
              .${site}
            ];
            den.hosts.x86_64-linux.igloo.users.tux = { };
            den.aspects.igloo.includes = [ x ];
            den.aspects.x.nixos.environment.etc.x.text = "x";
            expr = igloo.environment.etc ? x;
          }
          // (
            if what == "one" || (what == "nested" && site != "aspect") then
              { expected = false; }
            else if
              site == "host"
              || builtins.elem what [
                "none"
                "empty"
              ]
            then
              { expected = true; }
            else
              {
                expectedError.type = "ThrownError";
              }
          )
        )
      )
  );
}
