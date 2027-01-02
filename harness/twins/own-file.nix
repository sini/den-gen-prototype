# One file imported by several owners: users with ports 2 and 4 on a host with port 9. A file that reads the attribute is another
# module for each reader; one that reads nothing is one module, as in nixpkgs. `expected` is what the core must give. Den gives it
# too where the file reads nothing, and stops with "attribute 'ports' missing" where it reads.
{ denTest, lib, ... }:
let
  text = tag: "{ boot.kernelParams = [ \"tw-${tag}\" ]; }";
  reading = builtins.toFile "reading.nix" "{ ports, ... }: { boot.kernelParams = [ \"tw-\${builtins.toJSON ports}\" ]; }";
  plain = builtins.toFile "plain.nix" "{ ... }: ${text "plain"}";
  option = builtins.toFile "option.nix" "{ lib, config, ... }: { options.tw.x = lib.mkOption { default = \"x\"; }; config.boot.kernelParams = [ \"tw-\${config.tw.x}\" ]; }";
  # reads nothing itself, imports one that does: written out, and only when applied
  through = builtins.toFile "through.nix" "{ imports = [ (builtins.toFile \"reading.nix\" ''{ ports, ... }: { boot.kernelParams = [ \"tw-''\${builtins.toJSON ports}\" ]; }'') ]; }";
  late = builtins.toFile "late.nix" "{ ... }: { imports = [ ({ ports, ... }: { boot.kernelParams = [ \"tw-\${builtins.toJSON ports}\" ]; }) ]; }";
  keyed = { key = "tw-key"; imports = [ ({ ... }: { boot.kernelParams = [ "tw-keyed" ]; }) ]; };
  cell =
    expected:
    { alice ? [ ], tux ? [ ], host ? [ ], more ? { } }:
    denTest (
      { den, igloo, ... }:
      {
        den.attributes.ports.description = "local";
        den.hosts.x86_64-linux.igloo.users = { alice = { }; tux = { }; };
        den.schema.host.includes = [ den.batteries.user-aspects ];
        den.aspects.igloo = { ports = [ 9 ]; nixos = { imports = host; } // more; };
        den.aspects.alice = { ports = [ 2 ]; nixos.imports = alice; };
        den.aspects.tux = { ports = [ 4 ]; nixos.imports = tux; };
        expr = lib.sort lib.lessThan (lib.filter (lib.hasPrefix "tw-") igloo.boot.kernelParams);
        inherit expected;
      }
    );
in
{
  flake.tests.own-file = {
    two-users = cell [ "tw-[2]" "tw-[4]" ] { alice = [ reading ]; tux = [ reading ]; };
    one-user-twice = cell [ "tw-[2]" ] { alice = [ reading reading ]; };
    user-and-host = cell [ "tw-[2]" "tw-[9]" ] { alice = [ reading ]; host = [ reading ]; };
    host-twice = cell [ "tw-[9]" ] { host = [ reading reading ]; };
    through-two-users = cell [ "tw-[2]" "tw-[4]" ] { alice = [ through ]; tux = [ through ]; };
    plain-two-users = cell [ "tw-plain" ] { alice = [ plain ]; tux = [ plain ]; };
    plain-user-and-host = cell [ "tw-plain" ] { alice = [ plain ]; host = [ plain ]; };
    option-two-users = cell [ "tw-x" ] { alice = [ option ]; tux = [ option ]; };
    disabled-plain = cell [ ] { alice = [ plain ]; more.disabledModules = [ plain ]; };
    disabled-reading = cell [ ] { alice = [ reading ]; more.disabledModules = [ reading ]; };
    disabled-by-user = cell [ ] { alice = [ reading { disabledModules = [ reading ]; } ]; host = [ reading ]; };
    own-key-two-users = cell [ "tw-keyed" ] { alice = [ keyed ]; tux = [ keyed ]; };
    # a reader the file gives only when it is applied
    late-host = cell [ "tw-[9]" ] { host = [ late ]; };
    late-user-and-host = cell [ "tw-[2]" "tw-[9]" ] { alice = [ late ]; host = [ late ]; };
    # met at the host before it is met at the user
    late-deep-and-host = cell [ "tw-[2]" "tw-[9]" ] { alice = [ { imports = [ { imports = [ late ]; } ]; } ]; host = [ late ]; };
    late-user = cell [ "tw-[2]" ] { alice = [ late ]; };
    late-two-users = cell [ "tw-[2]" "tw-[4]" ] { alice = [ late ]; tux = [ late ]; };
  };
}
