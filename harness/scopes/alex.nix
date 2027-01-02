{ denTest, lib, ... }:
let
  run =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        host = den.hosts.x86_64-linux.igloo;
        extra = {
          user.description = "extra";
        };
      in
      {
        den.internal.transitionDefaults = lib.mkForce false;
        den.hosts.x86_64-linux.igloo.users.alex = {
          userName = "alex";
          classes = [ "user" ];
        };
        den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
        den.schema.flake.includes = [ den.policies.up ];
        den.policies.up = _: [
          (p.resolve.to "host" { inherit host; })
          (p.instantiate host)
        ];
        den.schema.host.includes = lib.optional (mode != "declared") den.policies.grant;
        den.policies.grant =
          { host, ... }:
          let
            user =
              if mode == "inline" then
                {
                  name = "alex";
                  userName = "alex";
                  classes = [ "user" ];
                }
              else
                host.users.alex;
          in
          [ (p.resolve.to.withIncludes "user" [ extra ] { inherit user; }) ];
        den.aspects.alex.user.extraGroups = [ "wheel" ];
        expr = [
          (igloo.users.users.alex.description or "-")
          (igloo.users.users.alex.extraGroups or [ ])
        ];

      }
      // (
        if mode == "inline" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "two different records.*host.users.alex";
            };
          }
        else
          {
            expected = [
              (if mode == "registered" then "extra" else "")
              [ "wheel" ]
            ];
          }
      )
    );
in
{
  flake.tests.alex = lib.genAttrs [ "declared" "registered" "inline" ] run;
}
