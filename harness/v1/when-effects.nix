{ denTest, lib, ... }:
let
  cell =
    effect:
    denTest (
      { den, ... }:
      let
        p = den.lib.policy;
        item =
          {
            provide = p.provide {
              class = "nixos";
              module = { };
            };
            route = p.route {
              fromClass = "os";
              intoClass = "nixos";
              path = [ ];
            };
            spawn = p.spawn { };
            resolve = p.resolve { flag = true; };
            exclude = p.exclude { name = "off"; };
            instantiate = p.instantiate { name = "item"; };
            include = p.include { name = "payload"; };
            plain = {
              name = "payload";
            };
          }
          .${effect};
        wrapped = p.when (_: throw "predicate should not run") item;
        allowed = builtins.elem effect [
          "plain"
          "include"
        ];
      in
      {
        expr = (builtins.head wrapped.meta.aspects).name or "dropped";
      }
      // (
        if allowed then
          { expected = "payload"; }
        else
          {
            expectedError = {
              type = "ThrownError";
              msg = "policy.when does not support ${effect} effect descriptors";
            };
          }
      )
    );
in
{
  flake.tests.when-effects = lib.genAttrs [
    "provide"
    "route"
    "spawn"
    "resolve"
    "exclude"
    "instantiate"
    "include"
    "plain"
  ] cell;
}
