{ denTest, ... }:
let
  pet = { den.schema.pet = { isEntity = true; parent = "host"; }; };
  tag = n: { nixos.environment.etc."tag-${n}".text = "x"; };
  port = p: { nixos.networking.firewall.allowedTCPPorts = [ p ]; };
  two = den: pa: pb: ca: cb: {
    den.policies.${pa} = { host, ... }: [ (den.lib.policy.resolve.withIncludes [ ca ] { pet.name = "a"; }) ];
    den.policies.${pb} = { host, ... }: [ (den.lib.policy.resolve.withIncludes [ cb ] { pet.name = "a"; }) ];
    den.schema.host.includes = [ den.policies.${pa} den.policies.${pb} ];
  };
  etcTags = igloo: builtins.filter (n: builtins.substring 0 4 n == "tag-") (builtins.attrNames igloo.environment.etc);
in
{
  flake.tests.deadbugs.issue-868-probe = {
    test-issue-repro = denTest ({ den, lib, igloo, ... }: { imports = [ pet (two den "a-carry-x" "b-carry-y" (tag "x") (tag "y")) ];
      den.hosts.x86_64-linux.igloo.users.tux = { };
      expr = etcTags igloo; expected = [ "tag-x" "tag-y" ];
    });
    test-renamed-policies = denTest ({ den, lib, igloo, ... }: { imports = [ pet (two den "z-carry-x" "b-carry-y" (tag "x") (tag "y")) ];
      den.hosts.x86_64-linux.igloo.users.tux = { };
      expr = etcTags igloo; expected = [ "tag-x" "tag-y" ];
    });
    test-ports = denTest ({ den, lib, igloo, ... }: { imports = [ pet (two den "a-open" "b-open" (port 22) (port 443)) ];
      den.hosts.x86_64-linux.igloo.users.tux = { };
      expr = lib.sort (a: b: a < b) (lib.filter (p: p == 22 || p == 443) igloo.networking.firewall.allowedTCPPorts); expected = [ 22 443 ];
    });
    test-ports-renamed = denTest ({ den, lib, igloo, ... }: { imports = [ pet (two den "z-open" "b-open" (port 22) (port 443)) ];
      den.hosts.x86_64-linux.igloo.users.tux = { };
      expr = lib.sort (a: b: a < b) (lib.filter (p: p == 22 || p == 443) igloo.networking.firewall.allowedTCPPorts); expected = [ 22 443 ];
    });
    test-named-control = denTest ({ den, lib, igloo, ... }: { imports = [ pet (two den "a-carry-x" "b-carry-y" ({ name = "tx"; } // tag "x") ({ name = "ty"; } // tag "y")) ];
      den.hosts.x86_64-linux.igloo.users.tux = { };
      expr = etcTags igloo; expected = [ "tag-x" "tag-y" ];
    });
  };
}
