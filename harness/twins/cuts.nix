# Where an exclude of one battery call reaches (an exclude acts below its place). `expected` is the value decided for this core; the den arm shows Den's.
# Den differs from that in role-beside and role-shared (it depends on order) and in role-policy, and gives host-default
# twice. Policy positions carry the same battery cuts as the roles that register them.
{ denTest, lib, ... }:
let
  cell =
    expected: mod:
    denTest (
      { den, igloo, ... }:
      let
        call = n: den.batteries.unfree [ n ];
      in
      {
        imports = [ (mod { inherit den call; }) ];
        den.hosts.x86_64-linux.igloo.users.tux = { };
        expr = lib.sort lib.lessThan igloo.unfree.packages;
        inherit expected;
      }
    );
  both = call: [
    (call "red")
    (call "blue")
  ];
in
{
  flake.tests.cuts = {
    # on a host's own aspect
    host-list = cell [ "blue" ] ({ call, ... }: {
      den.aspects.igloo = { includes = both call; excludes = [ (call "red") ]; };
    });
    host-role = cell [ "blue" ] ({ den, call }: {
      den.aspects.role.includes = both call;
      den.aspects.igloo = { includes = [ den.aspects.role ]; excludes = [ (call "red") ]; };
    });
    host-inline = cell [ "blue" ] ({ call, ... }: {
      den.aspects.igloo = { includes = [ { name = "part"; includes = both call; } ]; excludes = [ (call "red") ]; };
    });
    host-function = cell [ "blue" ] ({ call, ... }: {
      den.aspects.igloo = { includes = [ ({ host, ... }: { includes = both call; }) ]; excludes = [ (call "red") ]; };
    });
    host-user = cell [ "blue" ] ({ den, call }: {
      den.schema.host.includes = [ den.batteries.user-aspects ];
      den.aspects.tux.includes = both call;
      den.aspects.igloo.excludes = [ (call "red") ];
    });
    host-kind-includes = cell [ "blue" ] ({ call, ... }: {
      den.schema.host.includes = both call;
      den.aspects.igloo.excludes = [ (call "red") ];
    });
    host-default = cell [ "blue" ] ({ call, ... }: {
      den.default.includes = both call;
      den.aspects.igloo.excludes = [ (call "red") ];
    });
    host-policy = cell [ "blue" ] ({ den, call }: {
      den.policies.brings = { host, ... }: map den.lib.policy.include (both call);
      den.aspects.igloo = { includes = [ den.policies.brings ]; excludes = [ (call "red") ]; };
    });
    # an exclude on a part inside a function's result
    function-part = cell [ "blue" ] ({ call, ... }: {
      den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ { name = "part"; includes = both call; excludes = [ (call "red") ]; } ]; }) ];
    });
    function-part-aspect = cell [ "blue" ] ({ den, call }: {
      den.aspects.role.includes = [ (call "red") ];
      den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ { name = "part"; includes = [ den.aspects.role (call "blue") ]; excludes = [ den.aspects.role ]; } ]; }) ];
    });
    # a declared aspect that a policy includes; a role's exclude over its own policy; an exclude in what a policy includes
    host-policy-aspect = cell [ "blue" ] ({ den, call }: {
      den.aspects.role.includes = [ (call "red") ];
      den.policies.brings = { host, ... }: [ (den.lib.policy.include den.aspects.role) ];
      den.aspects.igloo = { includes = [ den.policies.brings (call "blue") ]; excludes = [ den.aspects.role ]; };
    });
    host-policy-role = cell [ "blue" ] ({ den, call }: {
      den.aspects.role.includes = both call;
      den.policies.brings = { host, ... }: [ (den.lib.policy.include den.aspects.role) ];
      den.aspects.igloo = { includes = [ den.policies.brings ]; excludes = [ (call "red") ]; };
    });
    user-policy = cell [ "blue" ] ({ den, call }: {
      den.schema.host.includes = [ den.batteries.user-aspects ];
      den.policies.brings = { user, ... }: map den.lib.policy.include (both call);
      den.aspects.tux.includes = [ den.policies.brings ];
      den.aspects.igloo.excludes = [ (call "red") ];
    });
    role-policy = cell [ "blue" ] ({ den, call }: {
      den.policies.brings = { host, ... }: map den.lib.policy.include (both call);
      den.aspects.role = { includes = [ den.policies.brings ]; excludes = [ (call "red") ]; };
      den.aspects.igloo.includes = [ den.aspects.role ];
    });
    policy-role = cell [ "blue" ] ({ den, call }: {
      den.aspects.role = { includes = both call; excludes = [ (call "red") ]; };
      den.policies.brings = { host, ... }: [ (den.lib.policy.include den.aspects.role) ];
      den.aspects.igloo.includes = [ den.policies.brings ];
    });
    policy-diamond = cell [ "blue" "red" ] ({ den, call }: {
      den.policies.brings = {host,...}: map den.lib.policy.include (both call);
      den.aspects.left = { includes = [ den.policies.brings ]; excludes = [ (call "red") ]; };
      den.aspects.right.includes = [ den.policies.brings ];
      den.aspects.igloo.includes = [den.aspects.left den.aspects.right];
    });
    policy-diamond-reversed = cell [ "blue" "red" ] ({ den, call }: {
      den.policies.brings = {host,...}: map den.lib.policy.include (both call);
      den.aspects.left = { includes = [ den.policies.brings ]; excludes = [ (call "red") ]; };
      den.aspects.right.includes = [ den.policies.brings ];
      den.aspects.igloo.includes = [den.aspects.right den.aspects.left];
    });
    host-function-excludes = cell [ "blue" ] ({ call, ... }: {
      den.aspects.igloo = { host, ... }: { includes = both call; excludes = [ (call "red") ]; };
    });
    other-host = cell [ "blue" "red" ] ({ call, ... }: {
      den.hosts.x86_64-linux.iceberg = { };
      den.aspects.igloo.includes = both call;
      den.aspects.iceberg.excludes = [ (call "red") ];
    });
    # on the kind, the root's default and a host's declaration
    kind = cell [ "blue" ] ({ den, call }: {
      den.schema.host.excludes = [ (call "red") ];
      den.aspects.role.includes = both call;
      den.aspects.igloo.includes = [ den.aspects.role ];
    });
    record = cell [ "blue" ] ({ call, ... }: {
      den.hosts.x86_64-linux.igloo.excludes = [ (call "red") ];
      den.aspects.igloo.includes = both call;
    });
    # on a role: below it only, whatever the order
    role = cell [ "blue" ] ({ den, call }: {
      den.aspects.role = { includes = both call; excludes = [ (call "red") ]; };
      den.aspects.igloo.includes = [ den.aspects.role ];
    });
    role-below = cell [ "blue" ] ({ den, call }: {
      den.aspects.low.includes = both call;
      den.aspects.role = { includes = [ den.aspects.low ]; excludes = [ (call "red") ]; };
      den.aspects.igloo.includes = [ den.aspects.role ];
    });
    role-beside = cell [ "blue" "red" ] ({ den, call }: {
      den.aspects.left = { includes = both call; excludes = [ (call "red") ]; };
      den.aspects.right.includes = [ (call "red") ];
      den.aspects.igloo.includes = [ den.aspects.left den.aspects.right ];
    });
    role-beside-reversed = cell [ "blue" "red" ] ({ den, call }: {
      den.aspects.left = { includes = both call; excludes = [ (call "red") ]; };
      den.aspects.right.includes = [ (call "red") ];
      den.aspects.igloo.includes = [ den.aspects.right den.aspects.left ];
    });
    # the same aspect under the role that excludes and beside it
    role-shared = cell [ "blue" "red" ] ({ den, call }: {
      den.aspects.low.includes = both call;
      den.aspects.left = { includes = [ den.aspects.low ]; excludes = [ (call "red") ]; };
      den.aspects.igloo.includes = [ den.aspects.left den.aspects.low ];
    });
    # on a user: what the user brings; the host's own stays
    user = cell [ "blue" ] ({ den, call }: {
      den.schema.host.includes = [ den.batteries.user-aspects ];
      den.aspects.tux = { includes = both call; excludes = [ (call "red") ]; };
    });
    user-host-keeps = cell [ "blue" "red" ] ({ den, call }: {
      den.schema.host.includes = [ den.batteries.user-aspects ];
      den.aspects.igloo.includes = [ (call "red") ];
      den.aspects.tux = { includes = both call; excludes = [ (call "red") ]; };
    });
  };
}
