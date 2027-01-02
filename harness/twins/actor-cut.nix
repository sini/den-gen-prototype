{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        w = den.policies.write;
        c = den.policies.remove;
        is = v: mode == v;
        hm = lib.hasSuffix "Home" mode;
      in
      {
        den.hosts.x86_64-linux.igloo.users = lib.genAttrs [ "tux" "pingu" ] (_: {
          classes = if hm then [ "homeManager" ] else [ "user" ];
        });
        den.default.homeManager.home.stateVersion = "25.11";
        den.policies.write = { user, host, ... }: [
          (p.provide {
            class = "nixos";
            receiver = host;
            module.environment.etc."u-${user.name}".text = "yes";
          })
        ];
        den.policies.remove = { user, ... }: [ (p.exclude w) ];
        den.aspects.pingu.includes = [ w ];
        den.aspects.tux.includes =
          if lib.hasPrefix "early" mode then
            [
              c
              w
            ]
          else if is "later" then
            [ w ]
          else
            [
              w
              c
            ];
        imports = lib.optional (is "later") { den.aspects.tux.includes = [ c ]; };
        expr = map (name: igloo.environment.etc ? ${"u-" + name}) [
          "tux"
          "pingu"
        ];
        expected = [
          false
          true
        ];
      }
    );
in
{
  flake.tests.userExclude = lib.genAttrs [ "early" "late" "earlyHome" "lateHome" "later" ] test;
}
