{ denTest, ... }:
let
  check =
    mode:
    denTest (
      { den, igloo, ... }:
      let
        policy = { host, user, ... }: [
          (den.lib.policy.include.at host { nixos.environment.etc.proof.text = user.name; })
        ];
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.aspects.tux.policies.deliver = policy;
        den.aspects.other.policies.deliver = policy;
        den.aspects.tux.includes = [ den.aspects.tux.policies.deliver ];
        den.aspects.igloo.admits.deny = [ den.aspects.${mode}.policies.deliver ];
        expr = igloo.environment.etc.proof.text or null;
        expected = if mode == "tux" then null else "tux";
      }
    );
in
{
  flake.tests.declared-admission = {
    test-denied = check "tux";
    test-distinct = check "other";
  };
}
