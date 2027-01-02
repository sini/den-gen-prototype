{ denTest, lib, ... }:
let
  p =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        pol = den.lib.policy;
        host = den.hosts.x86_64-linux.igloo;
        m = den.aspects.target;
        user = host.users.tux;
        h = mode == "host";
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux.classes = [ "homeManager" ];
        den.default.homeManager.home.stateVersion = "25.11";
        den.aspects.target.homeManager.home.file.user-marker.text = "yes";
        den.aspects.target.nixos.environment.etc.host-marker.text = "yes";
        den.aspects.igloo.includes =
          if mode == "aspect" then [ m ] else lib.optional (mode != "schema") den.policies.add;
        den.policies.add =
          if h then
            ({ host, ... }: [ (pol.include m) ])
          else
            ({ host, user, ... }: [ (pol.include { includes = [ m ]; }) ]);
        den.schema.host.includes = lib.optional (mode == "schema") m;
        expr = [
          (igloo.home-manager.users.tux.home.file ? user-marker)
          (igloo.environment.etc ? host-marker)
          (user.hasAspect m)
          (host.hasAspect m)
        ];
        expected = [
          (mode == "user")
          true
          (mode == "user")
          true
        ];
      }
    );
  ask =
    mode:
    denTest (
      { den, ... }:
      let
        reg = den.hosts.x86_64-linux;
        p = den.lib.policy;
        k = den.aspects;
        direct = mode == "independent";
        policy =
          peer:
          { host, ... }:
          lib.optional (reg.${peer}.hasAspect (if direct then k.anchor else k.mark)) (p.include k.mark);
      in
      {
        den.hosts.x86_64-linux = {
          a = { };
          b = { };
          c = { };
        };
        den.aspects.anchor.nixos.environment.etc.anchor.text = "ok";
        den.aspects.mark.nixos.environment.etc.mark.text = "yes";
        den.policies.ab = policy "b";
        den.policies.bc = policy "c";
        den.policies.ca = policy "a";
        den.aspects.a.includes = [
          k.anchor
          den.policies.ab
        ];
        den.aspects.b.includes = [
          k.anchor
          den.policies.bc
        ];
        den.aspects.c.includes = [
          k.anchor
        ]
        ++ (if mode == "chain" then [ k.mark ] else [ den.policies.ca ]);
        expr = reg.a.hasAspect k.mark;
        expected = true;
      }
    );
in
{
  flake.tests.where3 =
    lib.genAttrs [ "user" "host" "aspect" "schema" ] p // lib.genAttrs [ "chain" ] ask;
}
