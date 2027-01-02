{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, config, ... }:
      let
        host =
          if
            builtins.elem mode [
              "third"
              "thirdUser"
              "thirdHome"
              "typo"
            ]
          then
            "third"
          else if mode == "other" then
            "healthy"
          else
            "igloo";
        target =
          h:
          {
            copy = h // {
              extra = true;
            };
            thirdUser = den.hosts.x86_64-linux.healthy;
            thirdHome = den.hosts.x86_64-linux.healthy;
            typo.name = "nowhere";
            third = den.hosts.x86_64-linux.healthy;
            sibling = den.hosts.x86_64-linux.healthy;
            other = den.hosts.x86_64-linux.healthy;
            plain = {
              name = "elsewhere";
            };
            same = {
              name = "igloo";
            };
            string = "igloo";
          }
          .${mode};
        errors = {
          other = "delivery receiver 'healthy' is not an entity";
          sibling = "delivery receiver 'healthy' is not an entity";
          same = "share a name but only one carries an id_hash";
          plain = "delivery receiver 'elsewhere' is not an entity";
          string = "is not an entity record";
        };
      in
      {
        den.hosts.x86_64-linux = {
          igloo.users.tux = { };
          healthy = { };
          third.users.reader = { };
        };
        den.homes.x86_64-linux = lib.optionalAttrs (mode == "thirdHome") { "reader@third" = { }; };
        den.aspects.reader.user.description = "unrelated";
        den.aspects.third.nixos.environment.etc.sentinel.text = "built";
        den.default.includes = lib.optional (mode == "thirdHome") den.batteries.define-user;
        den.schema.user.includes = [ den.policies.gift ];
        den.policies.gift =
          { host, user, ... }:
          lib.optionals (user.name == "tux") [
            (den.lib.policy.provide {
              class = host.class;
              receiver = target host;
              module.environment.etc.gift.text = user.name;
            })
          ];
        expr =
          if mode == "thirdHome" then
            config.flake.homeConfigurations."reader@third".config.home.username
          else if mode == "thirdUser" then
            config.flake.nixosConfigurations.third.config.users.users.reader.description
          else if host == "third" then
            config.flake.nixosConfigurations.third.config.environment.etc.sentinel.text
          else
            config.flake.nixosConfigurations.${host}.config.environment.etc.gift.text or "-";
      }
      // (
        if errors ? ${mode} then
          {
            expectedError = {
              type = "ThrownError";
              msg = errors.${mode};
            };
          }
        else
          {
            expected =
              {
                copy = "tux";
                third = "built";
                thirdHome = "reader";
                thirdUser = "unrelated";
                typo = "built";
              }
              .${mode};
          }
      )
    );
in
{
  flake.tests.receiverCheck = lib.genAttrs [
    "copy"
    "thirdUser"
    "thirdHome"
    "typo"
    "third"
    "other"
    "sibling"
    "plain"
    "same"
    "string"
  ] cell;
}
