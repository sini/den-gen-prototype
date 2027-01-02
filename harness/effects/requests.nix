{
  policy,
  lib,
  reverse ? false,
  rename ? false,
}:
let
  name = if rename then "z" else "a";
  order = if reverse then lib.reverseList else lib.id;
  give = port: { host, user, ... }: [
    (policy.provide {
      receiver = host;
      class = host.class;
      module.networking.firewall.allowedTCPPorts = [ port ];
    })
  ];
in
{
  policies = {
    ${name} = give 22;
    b = give 443;
    publish = { host, ... }: [ (policy.resolve { networks = [ "lan-${host.name}" ]; }) ];
    login = { host, user, ... }: [
      (policy.provide {
        receiver = host;
        class = host.class;
        module.environment.etc.login.text = user.userName;
      })
    ];
  };
  host = [ "publish" ];
  user = order [
    name
    "b"
    "login"
  ];
  module = { networks, ... }: {
    environment.etc.networks.text = builtins.concatStringsSep "," networks;
  };
  view = cfg: {
    tags = lib.sort lib.lessThan (
      builtins.filter (p: p == 22 || p == 443) cfg.networking.firewall.allowedTCPPorts
    );
    login = cfg.environment.etc.login.text or null;
    networks = cfg.environment.etc.networks.text or null;
  };
}
