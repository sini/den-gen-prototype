{ denTest, lib, ... }:
let
  trial =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        step = name: p.resolve.to "branch" { branch = { inherit name; }; };
        bind = name: p.resolve.to "box" { box = { inherit name; }; };
        give = text: p.include { nixos.boot.kernelParams = [ "proof-${text}" ]; };
        late = mode == "late";
        pair = mode == "pair" || mode == "cut";
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.schema.branch.isEntity = true;
        den.schema.box.isEntity = true;
        den.schema.host.includes = lib.optional (!late) den.policies.create;
        den.aspects.igloo.includes = [ den.aspects.present ] ++ lib.optional late den.policies.member;
        den.aspects.present.nixos = { };
        den.aspects.box-alpha.includes = lib.optional (mode == "own") den.policies.mark;
        den.policies.create =
          { host, ... }:
          if pair then
            [
              (step "left")
              (step "right")
            ]
          else if mode == "closure" then
            [
              (p.resolve.to "box" {
                box = {
                  name = "a";
                  fn = _: 0;
                };
              })
            ]
          else if mode == "content" then
            [
              (p.include {
                nixos = { host, ... }: {
                  boot.kernelParams = [
                    (if host.hasAspect den.aspects.present then "proof-present" else "proof-absent")
                    (if host.hasAspect den.aspects.box-alpha then "proof-bad" else "proof-closed")
                  ];
                };
              })
            ]
          else
            [ (bind "box-alpha") ];
        den.policies.member = { host, user, ... }: [ (bind "a") ];
        den.policies.fork =
          { branch, ... }:
          lib.optional (mode == "cut" && branch.name == "left") (p.exclude den.policies.mark)
          ++ [ (bind "one") ];
        den.schema.branch.includes = [ den.policies.fork ];
        den.schema.box.includes = lib.optional (mode != "own") den.policies.mark;
        den.policies.mark =
          {
            box,
            branch ? null,
            ...
          }:
          [ (give (if branch == null then box.name else branch.name)) ];
        expr = lib.sort builtins.lessThan (
          builtins.filter (lib.hasPrefix "proof-") igloo.boot.kernelParams
        );
      }
      // (
        if mode == "late" || mode == "closure" then
          {
            expectedError = {
              type = "ThrownError";
              msg = if mode == "late" then "late dispatch" else "lambda in an identity position";
            };
          }
        else
          {
            expected =
              {
                own = [ "proof-box-alpha" ];
                content = [
                  "proof-closed"
                  "proof-present"
                ];
                cut = [ "proof-right" ];
                pair = [
                  "proof-left"
                  "proof-right"
                ];
              }
              .${mode};
          }
      )
    );
in
{
  flake.tests.branch = lib.genAttrs [ "own" "late" "closure" "content" "cut" "pair" ] trial;
}
