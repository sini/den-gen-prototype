# Membership includes contained users and does not cross to siblings.
{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        h = den.hosts.x86_64-linux.igloo;
        ref = den.aspects.probe;
        b = x: if x then "T" else "f";
        read = name: igloo.home-manager.users.${name}.home.file."membership".text;
      in
      {
        den.internal.transitionDefaults = lib.mkForce false;
        den.default.homeManager.home.stateVersion = "25.11";
        den.default.includes = [
          den._.define-user
          {
            nixos = { host, ... }: { environment.etc."membership".text = b (host.hasAspect ref); };
            homeManager = { user, ... }: { home.file."membership".text = b (user.hasAspect ref); };
          }
        ];
        den.schema.user.classes = [ "homeManager" ];
        den.hosts.x86_64-linux.igloo.users = {
          tux = { };
          pingu = { };
        };
        den.classes.proof.description = "another class";
        den.aspects.probe.proof.present = true;
        den.aspects.igloo.includes = lib.optional (mode == "otherClass") ref;
        den.aspects.tux.includes = lib.optional (mode != "otherClass") ref;
        expr =
          if mode == "sibling" then
            [
              (read "tux")
              (read "pingu")
            ]
          else
            {
              registry = h.hasAspect ref;
              inContext = igloo.environment.etc."membership".text;
              late = den.lib.__hasLandedAspect { entity = h; } ref;
            };
        expected =
          if mode == "sibling" then
            [
              "T"
              "f"
            ]
          else
            {
              registry = true;
              inContext = "T";
              late = false;
            };
      }
    );
in
{
  flake.tests.membership0041 = lib.genAttrs [ "otherClass" "contained" "sibling" ] cell;
}
