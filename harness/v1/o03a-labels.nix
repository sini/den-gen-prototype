# The Den-today twin of harness/labels/o03a.nix: the same aspects and host, declared through Den today, read from a real
# nixosSystem. Which definition label does Den today put on each path's class module? `conflict` selects the
# disagreeing pair. Run inside a copy of Den (status/generate places it under templates/ci/modules/).
{ denTest, lib, ... }:
let
  mk =
    conflict:
    denTest (
      { den, config, ... }:
      let
        sys = config.flake.nixosConfigurations.igloo;
        files = o: map (d: d.file) o.definitionsWithLocations;
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.aspects.igloo = {
          nixos = {
            networking.hostName = "from-igloo";
          } // lib.optionalAttrs (conflict == "p5") { users.users.tux.description = "from-host"; };
          includes = [
            den.aspects.other
            den.aspects.param
            den.aspects.monitoring.exporter
          ];
        };
        den.aspects.other.nixos = lib.optionalAttrs (conflict == "p1") { networking.hostName = "from-other"; } // {
          time.timeZone = "UTC";
        };
        den.aspects.param.nixos = { host, ... }: { networking.domain = "param-${host.name}"; };
        den.aspects.monitoring.exporter.nixos.networking.domain =
          if conflict == "p2" then "from-nested" else "param-igloo";
        den.aspects.tux = {
          user.description = "from-tux";
          includes = [ den.aspects.tuxextra ];
        };
        den.aspects.tuxextra.user = lib.optionalAttrs (conflict == "p4") { description = "from-tuxextra"; };
        expr =
          if conflict == "none" then
            {
              hostName = files sys.options.networking.hostName;
              domain = files sys.options.networking.domain;
              timeZone = files sys.options.time.timeZone;
              values = {
                hostName = sys.config.networking.hostName;
                domain = sys.config.networking.domain;
                tux = sys.config.users.users.tux.description;
              };
            }
          else if conflict == "p1" then
            sys.config.networking.hostName
          else if conflict == "p2" then
            sys.config.networking.domain
          else
            sys.config.users.users.tux.description;
        expected = null;
      }
    );
in
{
  flake.tests.zz-o03a-labels = {
    none = mk "none";
    p1 = mk "p1";
    p2 = mk "p2";
    p4 = mk "p4";
    p5 = mk "p5";
  };
}
