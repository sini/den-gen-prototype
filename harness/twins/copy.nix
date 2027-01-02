{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        k = den.aspects.kit;
        a = k // {
          nixos.environment.etc.red.text = "red";
        };
        b = k // {
          nixos.environment.etc.blue.text = "blue";
        };
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.aspects.kit.nixos.environment.etc.original.text = "old";
        den.aspects.igloo.includes =
          if mode == "both" then
            [
              a
              b
            ]
          else if mode == "again" then
            [
              a
              a
            ]
          else if mode == "original" then
            [
              k
              a
            ]
          else
            [ a ];
        den.aspects.igloo.excludes = lib.optional (mode == "cut") k;
        expr = {
          member = den.hosts.x86_64-linux.igloo.hasAspect k;
          files = builtins.filter (
            n:
            builtins.elem n [
              "original"
              "red"
              "blue"
            ]
          ) (builtins.attrNames igloo.environment.etc);
        };
      }
      // (
        if mode == "both" || mode == "original" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "two different aspects claim the identity";
            };
          }
        else
          {
            expected = {
              member = mode != "cut";
              files = lib.optional (mode != "cut") "red";
            };
          }
      )
    );
in
{
  flake.tests.copy = lib.genAttrs [ "one" "both" "again" "original" "cut" ] test;
}
