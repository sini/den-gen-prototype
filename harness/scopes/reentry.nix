{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, ... }:
      let
        create = job: den.lib.policy.resolve.to "job" { inherit job; };
        original = {
          name = "sable";
          priority = 4;
        };
        edit =
          job:
          if mode == "same" then
            job
          else if mode == "rebuilt" then
            original
          else if mode == "priority" then
            job // { priority = 5; }
          else if mode == "callback" then
            job // { callback = x: x; }
          else
            job // { hasAspect = x: x; };
      in
      {
        den.hosts.x86_64-linux.igloo = { };
        den.schema.job.isEntity = true;
        den.schema.job.includes = [ den.policies.next ];
        den.schema.host.includes = [ den.policies.start ];
        den.policies.start = { host, ... }: [ (create original) ];
        den.policies.next = { job, ... }: [ (create (edit job)) ];
        expr = map (f: f.name) (builtins.filter (f: f.kind == "job") den.core.graph.discovery.all);
      }
      // (
        if mode == "same" || mode == "rebuilt" then
          { expected = [ "sable" ]; }
        else
          {
            expectedError = {
              type = "ThrownError";
              msg = if mode == "priority" then "two different records" else "identity position at job.${mode}";
            };
          }
      )
    );
in
{
  flake.tests.reentry = lib.genAttrs [ "same" "rebuilt" "priority" "callback" "hasAspect" ] cell;
}
