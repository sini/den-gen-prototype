# Non-flake import calling `entry.nix` directly (`default.nix` -> `entry.nix`).
# Pass `{ gen = ...; nixpkgs = ...; }` for explicit inputs, or `{ }` to use the pinned fallback
# from `../../flake.lock`.
args:
let
  den = import ../.. args;
in
den.flake {
  modules = [
    {
      den.hosts.x86_64-linux.igloo.users.tux = {
        classes = [ "user" ];
      };

      den.aspects.igloo = {
        includes = [ "base" ];
        nixos = {
          networking.hostName = "igloo";
          boot.loader.grub.enable = false;
          fileSystems."/".device = "/dev/null";
          fileSystems."/".fsType = "auto";
          system.stateVersion = "25.11";
        };
      };

      den.aspects.base.nixos.time.timeZone = "UTC";

      den.aspects.tux = {
        user = {
          isNormalUser = true;
          description = "Tux";
        };
      };
    }
  ];
}
