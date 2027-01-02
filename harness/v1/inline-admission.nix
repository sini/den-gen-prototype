{ denTest, lib, ... }:
let
  check =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        give =
          text:
          den.lib.policy.mkPolicy "gift" (
            { host, user, ... }: [
              (den.lib.policy.provide {
                class = "nixos";
                receiver = host;
                module.environment.etc.gift.text = text;
              })
            ]
          );
        gift = give "from-user";
        custom = den.lib.policy.mkPolicy "alternative" (
          { host, user, ... }: [
            (den.lib.policy.include { smug.value = user.name; })
          ]
        );
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.classes.smug.description = "another class";
        den.aspects.tux.includes = [ (if mode == "custom" then custom else gift) ];
        den.aspects.igloo.admits =
          if mode == "custom" then
            { }
          else
            {
              default = "deny";
              allow = [ (if mode == "other" then give "not-the-same" else gift) ];
            };
        expr = igloo.environment.etc.gift.text or "absent";
      }
      // (
        if mode == "other" then
          {
            expectedError = {
              type = "ThrownError";
              msg = "denied on igloo";
            };
          }
        else
          { expected = if mode == "custom" then "absent" else "from-user"; }
      )
    );
in
{
  flake.tests.policy-admission = lib.genAttrs [ "same" "other" "custom" ] check;
}
