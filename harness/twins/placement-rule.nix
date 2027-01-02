{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        is = m: mode == m;
        mark = den.aspects.admin;
        give = p.include mark;
        users =
          host:
          map (user: p.resolve.to "user" { inherit user; }) [
            host.users.tux
            host.users.pingu
          ];
        root = den.policies.place;
        cut = den.policies.cut;
      in
      {
        den.hosts.x86_64-linux.igloo.users = lib.genAttrs [ "tux" "pingu" ] (_: {
          classes = [ "user" ];
        });
        den.schema.host.excludes = [ den.policies.host-to-users ];
        den.schema.pet = {
          isEntity = true;
          parent = "host";
        };
        den.aspects.admin = {
          user.extraGroups = [ "wheel" ];
          nixos.environment.etc.admin.text = "admin";
        };
        den.policies.place =
          { host, ... }:
          if is "bound" || is "boundReverse" then
            (if is "boundReverse" then lib.reverseList else lib.id) [
              (p.resolve.to.withIncludes "user" [ mark ] { user = host.users.tux; })
              (p.resolve.to "user" { user = host.users.pingu; })
            ]
          else if is "cutBound" then
            [ (p.resolve.to.withIncludes "user" [ mark ] { user = host.users.tux; }) ]
          else
            (if is "two" then users host else [ (builtins.head (users host)) ])
            ++ lib.optional (is "mixed") (p.resolve.to "pet" { pet.name = "pet"; })
            ++ lib.optional (!(is "apart")) give;
        den.policies.separate = { host, ... }: [ give ];
        den.policies.cut = { host, ... }: [ (p.exclude root) ];
        den.aspects.igloo.includes =
          if is "cutFirst" then
            [
              cut
              root
            ]
          else if is "cutLast" || is "cutBound" then
            [
              root
              cut
            ]
          else if is "apart" then
            [
              root
              den.policies.separate
            ]
          else
            [ root ];
        expected = {
          host = is "mixed" || is "apart";
          users = [
            (builtins.elem mode [
              "one"
              "two"
              "mixed"
              "bound"
              "boundReverse"
            ])
            (is "two")
          ];
        };
        expr = {
          host = igloo.environment.etc ? admin;
          users = map (n: builtins.elem "wheel" (igloo.users.users.${n}.extraGroups or [ ])) [
            "tux"
            "pingu"
          ];
        };
      }
    );
in
{
  flake.tests.rule114 = lib.genAttrs [
    "one"
    "two"
    "mixed"
    "cutFirst"
    "cutLast"
    "apart"
    "bound"
    "boundReverse"
    "cutBound"
  ] test;
}
