{
  lib,
  policy,
  run,
  instantiate,
  sys,
  gen,
}:
let
  read =
    where:
    let
      fn = { host, user, ... }: [
        (policy.include.at (where host user) { nixos.environment.etc.at.text = user.name; })
      ];
      m = run {
        hostsDecl.${sys} = {
          igloo = {
            inherit instantiate;
            users.tux = { };
          };
          other = { inherit instantiate; };
        };
        policiesDecl.give = fn;
        policyAt.user = [ "give" ];
        aspects = {
          igloo = { };
          tux = { };
        };
      };
    in
    m.outputs.nixosConfigurations.igloo.config.environment.etc.at.text or null;
in
{
  includeAt = {
    expr = read (host: _: host);
    expected = "tux";
  };
  foreignAt = {
    expr =
      (builtins.tryEval (
        builtins.deepSeq (read (
          _: _: {
            name = "other";
            id_hash = gen.identity.hashIdentity "den-entity" [ "coordinate" ] (_: "host/${sys}/other");
          }
        )) true
      )).success;
    expected = false;
  };
}
