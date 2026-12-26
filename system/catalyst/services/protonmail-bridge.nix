{ lib, pkgs, ... }:
{
  services.protonmail-bridge.enable = true;

  # The module binds the unit to graphical-session.target, which never
  # runs on headless catalyst; run it for the lingered user instead.
  # --grpc is needed for the --cli login.
  systemd.user.services.protonmail-bridge = {
    wantedBy = [ "default.target" ];
    after = [ "network-online.target" ];
    serviceConfig.ExecStart = lib.mkForce "${pkgs.protonmail-bridge}/bin/protonmail-bridge --noninteractive --grpc";
  };

  users.users.protonmail-bridge = {
    isSystemUser = true;
    group = "protonmail-bridge";
    home = "/var/lib/protonmail-bridge";
    createHome = true;
    linger = true;
  };

  users.groups.protonmail-bridge = { };
}
