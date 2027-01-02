{ denTest, ... }:
let
  give = api: text: { host, user, ... }: [
    (api.provide {
      class = "nixos";
      receiver = host;
      module.environment.etc.gift.text = text;
    })
  ];
  fromElsewhere =
    (denTest (
      { den, ... }: {
        den.policies.gift = give den.lib.policy "foreign";
        expr = den.policies.gift;
        expected = null;
      }
    )).expr;
  probe =
    mode:
    denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.policies.gift = give den.lib.policy "local";
        den.policies.pair = give den.lib.policy "pair";
        den.aspects.tux.includes = [ (if mode == "loop" then den.policies.pair else fromElsewhere) ];
        den.aspects.igloo.admits =
          if mode == "open" then
            { }
          else
            {
              default = "deny";
              allow = [ den.policies.gift ];
            };
        expr = igloo.environment.etc.gift.text or null;
        expected = null;
      }
    );
in
{
  flake.tests.captures = {
    open = probe "open";
    closed = probe "closed";
    loop = probe "loop";
  };
}
