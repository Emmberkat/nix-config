{ config, pkgs, ... }:

let
  ncUser = "emmberkat";
  ncHost = "nextcloud.emmberkat.com";
  # nextcloudcmd keeps its sync DB here, so emmberkat must be able to write it.
  localDir = "/mnt/media/music";
in
{
  age.secrets."nextcloud-music-sync/password" = {
    file = ../secrets/nextcloud-music-sync/password.age;
    owner = "emmberkat";
    group = "jellyfin";
    mode = "0400";
  };

  systemd.services.nextcloud-music-sync = {
    description = "Pull emmberkat's Nextcloud Music folder into the Jellyfin library";
    wantedBy = [ "multi-user.target" ];
    after = [
      "network-online.target"
      "mnt-media.mount"
    ];
    wants = [
      "network-online.target"
      "mnt-media.mount"
    ];
    serviceConfig = {
      Type = "oneshot";
      User = "emmberkat";
      Group = "jellyfin";
      # New files must land world-readable (644) so Jellyfin can stream them.
      UMask = "0022";
      # nextcloudcmd is a Qt app and core-dumps without a display.
      Environment = [ "QT_QPA_PLATFORM=offscreen" ];
      EnvironmentFile = [ config.age.secrets."nextcloud-music-sync/password".path ];
      ExecStart = ''
        ${pkgs.nextcloud-client}/bin/nextcloudcmd \
          --non-interactive \
          --user ${ncUser} \
          --password "$NEXTCLOUD_PASSWORD" \
          --max-sync-retries 5 \
          --path /Music \
          ${localDir} \
          https://${ncHost}
      '';
    };
  };

  systemd.timers.nextcloud-music-sync = {
    description = "Periodically sync the Jellyfin music library from Nextcloud";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*:0/10";
      Persistent = true;
      AccuracySec = "1min";
    };
  };
}
