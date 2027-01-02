{ denTest, lib, ... }:
{
  flake.tests.exposePosition.duplicates = denTest (
    { den, igloo, ... }:
    let
      inherit (den.lib.policy) pipe;
      send = stages: { user, ... }: [ (pipe.from "items" (stages ++ [ pipe.expose ])) ];
    in
    {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.attributes.items.description = "item occurrences";
      den.aspects.tux.items = [
        "a"
        "a"
        "b"
      ];
      den.policies.all = send [ ];
      den.policies.onlyA = send [ (pipe.filter (x: x == "a")) ];
      den.policies.fresh = send [ (pipe.transform (x: x + "!")) ];
      den.schema.user.includes = [
        den.policies.all
        den.policies.onlyA
        den.policies.fresh
      ];
      den.aspects.igloo.nixos = { items, ... }: {
        options.report = lib.mkOption { type = lib.types.listOf lib.types.str; };
        config.report = items;
      };
      expr = lib.sort builtins.lessThan igloo.report;
      expected = [
        "a"
        "a"
        "a!"
        "a!"
        "b"
        "b!"
      ];
    }
  );
  flake.tests.px.append.list = denTest (
    { den, igloo, ... }:
    let
      inherit (den.lib.policy) pipe;
    in
    {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.attributes.q.description = "exposed letters";
      den.aspects.tux.q = [ "a" "b" ];
      den.aspects.igloo = {
        q = [ "a" "h" ];
        nixos = { q, ... }: {
          options.report = lib.mkOption { type = lib.types.raw; };
          config.report = q;
        };
      };
      den.policies.append = { user, ... }: [ (pipe.from "q" [ (pipe.append "z") pipe.expose ]) ];
      den.policies.bare = { user, ... }: [ (pipe.from "q" [ pipe.expose ]) ];
      den.schema.user.includes = [ den.policies.append den.policies.bare ];
      expr = lib.sort builtins.lessThan igloo.report;
      expected = [ "a" "a" "a" "b" "b" "h" "z" ];
    }
  );
}
