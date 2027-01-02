{ denTest, ... }:
let
  trial =
    enabled:
    denTest (
      { den, igloo, ... }:
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.attributes.signal.description = "input";
        den.aspects.igloo.signal = [ 1 ];
        den.policies.push = _: [ (den.lib.policy.resolve.to "peer" { peer.name = "next"; }) ];
        den.schema.peer.includes = [ den.aspects.leaf ];
        den.aspects.leaf.nixos.boot.kernelParams = [ "indirect" ];
        den.aspects.igloo.includes = [
          ({ signal, ... }: {
            nixos.networking.hostName = "direct";
            includes = if enabled then [ den.policies.push ] else [ ];
          })
        ];
        expr = igloo.networking.hostName;
      }
      // (
        if enabled then
          {
            expectedError = {
              type = "ThrownError";
              msg = "left undeliverable content";
            };
          }
        else
          { expected = "direct"; }
      )
    );
in
{
  flake.tests.deferred-policy = {
    test-on = trial true;
    test-off = trial false;
  };
}
