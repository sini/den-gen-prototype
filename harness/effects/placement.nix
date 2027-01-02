# Same authored placements at both entry points. The plain neighbour is a reach control.
{
  lib,
  policy,
  read,
}:
let
  mark = n: { nixos.environment.etc."tag-${n}".text = n; };
  fn = { host, ... }: [ (policy.include (mark "raw")) ];
  raw = {
    __isPolicy = true;
    name = "p";
    inherit fn;
  };
  mk = policy.mkPolicy "p" fn;
  tests = {
    literal = raw;
    named = mk;
    yes = policy.when ({ host, ... }: true) (mark "when");
    no = policy.when ({ host, ... }: false) (mark "off");
    wrapped = lib.mkIf true mk;
    disabled = lib.mkIf false mk;
  };
  run =
    e:
    read [
      e
      (mark "ctl")
    ];
in
builtins.mapAttrs (_: e: {
  static = run e;
  fired = run ({ host, ... }: { includes = [ e ]; });
}) tests
