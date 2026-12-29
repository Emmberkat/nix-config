{ pkgs, ... }:
{
  # Not services.protonmail-bridge: that module is a user unit for desktop
  # sessions, which never starts headless and would run once per user.
  # Log in once with the service stopped:
  #   sudo -u protonmail-bridge HOME=/var/lib/protonmail-bridge protonmail-bridge --cli
  systemd.services.protonmail-bridge = {
    description = "Proton Mail Bridge";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      User = "protonmail-bridge";
      Group = "protonmail-bridge";
      Environment = "HOME=/var/lib/protonmail-bridge";
      StateDirectory = "protonmail-bridge";
      ExecStart = "${pkgs.protonmail-bridge}/bin/protonmail-bridge --noninteractive";
      Restart = "always";
    };
  };

  users = {
    users.protonmail-bridge = {
      isSystemUser = true;
      group = "protonmail-bridge";
      home = "/var/lib/protonmail-bridge";
    };
    groups.protonmail-bridge = { };
  };

  environment.systemPackages = [ pkgs.protonmail-bridge ];
}
