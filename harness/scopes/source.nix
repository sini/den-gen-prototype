{ denTest, ... }: {
  flake.tests.creator.named = denTest (
    { den, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.schema.box.isEntity = true;
      den.schema.host.includes = [ den.policies.make-box ];
      den.policies.make-box = { host, ... }: [ (den.lib.policy.resolve.to "box" { box.name = "a"; }) ];
      expr = den.core.graph.scopeSourcePolicy."box=a,host=igloo,system=x86_64-linux";
      expected = "make-box";
    }
  );
}
