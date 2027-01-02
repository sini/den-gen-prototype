username: {
  nixos =
    { pkgs, config, ... }:
    let
      executable = "${pkgs.util-linux}/sbin/agetty";
      login = config.services.getty.loginProgram;
    in
    {
      systemd.services."getty@tty1" = {
        overrideStrategy = "asDropin";
        serviceConfig.ExecStart = [
          ""
          "@${executable} agetty --login-program ${login} --autologin ${username} --noclear --keep-baud %I 115200,38400,9600 $TERM"
        ];
      };
    };
}
