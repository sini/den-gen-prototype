# A class module that names an argument with a default: who supplies it, by argument. `expected` is what Den reads.
{ denTest, lib, ... }:
let
  t =
    extra: fn: expected:
    denTest (
      { den, igloo, ... }:
      {
        imports = [ extra ];
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.default.homeManager.home.stateVersion = "25.11";
        den.attributes.q.description = "q";
        den.aspects.igloo.nixos = fn;
        expr = igloo.environment.etc.r.text;
        inherit expected;
      }
    );
  put = v: { environment.etc.r.text = builtins.toJSON v; };
  none = { };
  home =
    extra: fn: expected:
    denTest (
      { den, tuxHm, ... }:
      {
        imports = [ extra ];
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.default.homeManager.home.stateVersion = "25.11";
        den.attributes.q.description = "q";
        den.aspects.tux.homeManager = fn;
        expr = tuxHm.home.sessionVariables.R;
        inherit expected;
      }
    );
  say = v: { home.sessionVariables.R = builtins.toJSON v; };
  emits = { den.aspects.igloo.q = [ "h" ]; den.aspects.tux.q = [ "u" ]; };
in
{
  flake.tests.defaults = {
    attribute = t emits ({ q ? "none", ... }: put q) ''["h"]'';
    attribute-silent = t none ({ q ? "none", ... }: put q) "[]";
    attribute-config = t emits ({ q ? "none", config, ... }: put (q ++ [ config.networking.hostName ])) ''["h","nixos"]'';
    attribute-imported = t emits ({ imports = [ ({ q ? "none", ... }: put q) ]; }) ''["h"]'';
    attribute-user = home emits ({ q ? "none", ... }: say q) ''["u"]'';
    given = t none ({ foo ? "none", ... }: { imports = [ { _module.args.foo = "given"; } ]; } // put foo) ''"none"'';
    given-imported = t none ({ imports = [ { _module.args.foo = "given"; } ({ foo ? "none", ... }: put foo) ]; }) ''"given"'';
    entity = t none ({ host ? null, ... }: put (host != null)) "true";
    entity-absent = t none ({ user ? null, ... }: put (user != null)) "false";
    package-set = t none ({ pkgs ? null, ... }: put (pkgs != null)) "false";
    os-config = home none ({ osConfig ? null, ... }: say (osConfig != null)) "true";
    attribute-and-entity = t emits ({ q ? "none", host, ... }: put [ q host.name ]) ''[["h"],"igloo"]'';
    attribute-list = t emits [ ({ q ? "none", ... }: put q) ] ''["h"]'';
  };
}
