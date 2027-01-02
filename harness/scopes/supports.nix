{ denTest, lib, ... }:
let
  case =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        box = n: { name = n; };
        write = text: p.include { nixos.boot.kernelParams = [ "proof-${text}" ]; };
        go =
          tag:
          p.resolve.to.withIncludes "box" [ { nixos.boot.kernelParams = [ "proof-${tag}" ]; } ] {
            box = box "a";
          };
        root =
          { host, ... }:
          if mode == "routing" then
            [
              (p.resolve.to "left" { inherit host; })
              (p.resolve.to "right" { inherit host; })
            ]
          else if mode == "support" then
            [ (go "a") ]
          else if mode == "pending" || mode == "known" then
            lib.optional (host.hasAspect den.aspects.mark) (p.resolve.to "box" { box = box "a"; })
          else if mode == "inline" then
            [ (p.resolve.to.withIncludes "box" [ den.policies.writes ] { box = box "a"; }) ]
          else
            [ (p.resolve.to "box" { box = box "a"; }) ];
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.aspects.mark.nixos = { };
        den.aspects.igloo.includes = lib.optional (mode == "known") den.aspects.mark;
        den.schema.box.isEntity = true;
        den.policies.writes = { host, ... }: [ (write "once") ];
        den.policies.root = root;
        den.policies.more = { host, ... }: [ (go "b") ];
        den.schema.host.includes = [
          den.policies.root
        ]
        ++ lib.optional (mode == "support") den.policies.more;
        den.schema.left.includes = [ den.policies.writes ];
        den.schema.right.includes = [ den.policies.writes ];
        den.schema.box.includes = lib.optional (mode != "inline") den.policies.writes;
        expr = lib.sort builtins.lessThan (
          builtins.filter (lib.hasPrefix "proof-") igloo.boot.kernelParams
        );
      }
      // (
        if mode == "pending" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "pending hasAspect";
            };
          }
        else
          {
            expected =
              if mode == "support" then
                [
                  "proof-a"
                  "proof-b"
                  "proof-once"
                ]
              else
                [ "proof-once" ];
          }
      )
    );
in
{
  flake.tests.scope-probe = lib.genAttrs [ "known" "pending" "routing" "inline" "support" ] case;
}
