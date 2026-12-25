# A synthetic example: one NixOS host `igloo` with one member `tux`, declared as Den aspects and evaluated by
# core/den-core.nix on Gen, to a real nixosSystem (nixpkgs nixos/lib/eval-config.nix). Read it with
#
#   nix eval .#examples.igloo.summary --json
#
# Its Den-today twin (the same aspects declared through Den as it is today) is harness/v1/o03a-labels.nix; status/generate runs both
# and compares them (the report's `v1` and `labels` sections).
{ h, corePath ? h.cores.den-core }:
let
  np = h.np;
  nixosSystem = { modules, ... }: import (h.nixpkgsPath + "/nixos/lib/eval-config.nix") { system = null; inherit modules; };
  core = h.applyCore corePath (
    h.genArgs
    // {
      lib = np;
      inherit (h) terminalOf;
      hostsDecl.x86_64-linux.igloo = {
        instantiate = nixosSystem;
        users.tux = { };
      };
      aspects = {
        igloo = {
          nixos.networking.hostName = "igloo";
          includes = [ "base" "param" "monitoring/exporter" ];
        };
        base.nixos.time.timeZone = "UTC";
        # a class value that is a function of the host it lands on
        param.nixos = { host, ... }: { networking.domain = "${host.name}.example"; };
        # a nested aspect
        monitoring.exporter.nixos.services.prometheus.exporters.node.enable = true;
        # the member's own aspect: its `user` class lands at users.users.tux on every host it is a member of
        tux.user.description = "Tux";
      };
      homesDecl = _: { };
      pkgsFor = _: throw "this example reads options only";
      classesDecl = { };
      forwardsDecl = [ ];
    }
  );
  sys = core.outputs.nixosConfigurations.igloo;
  files = o: map (d: d.file) o.definitionsWithLocations;
in
{
  inherit (core.outputs) nixosConfigurations;
  summary = {
    hostName = sys.config.networking.hostName;
    domain = sys.config.networking.domain;
    timeZone = sys.config.time.timeZone;
    nodeExporter = sys.config.services.prometheus.exporters.node.enable;
    tux = sys.config.users.users.tux.description;
    # where each value was defined: Den's definition labels, as the module system reports them
    labels = {
      hostName = files sys.options.networking.hostName;
      domain = files sys.options.networking.domain;
    };
  };
}
