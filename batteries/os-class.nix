{
  lib,
  classes,
  policy,
}:
{
  classes = {
    os = { };
    nixos.receivesOs = true;
    darwin.receivesOs = true;
  };
  default =
    { host, ... }:
    lib.optional (host ? class && (classes.${host.class}.receivesOs or false)) (
      policy.route {
        fromClass = "os";
        intoClass = host.class;
        path = [ ];
      }
    );
}
