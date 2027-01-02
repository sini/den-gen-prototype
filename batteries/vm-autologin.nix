username: {
  nixos.virtualisation.vmVariant = ((import ./tty-autologin.nix) username).nixos;
}
