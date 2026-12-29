{ pkgs, config, ... }: {

  age.secrets = {
    "nextcloud/s3secret".file = ../secrets/nextcloud/s3secret.age;
  };

  services = {

    nginx.virtualHosts = {
      ${config.services.nextcloud.hostName} = {
        enableACME = true;
        forceSSL = true;
      };
    };

    nextcloud = {
      enable = true;
      package = pkgs.nextcloud35;
      hostName = "nextcloud.emmberkat.com";
      config = {
        dbtype = "sqlite";
        objectstore.s3 = {
          enable = true;
          bucket = "nextcloud";
          verify_bucket_exists = true;
          key = "GK265d6dd741412011f662a2c7";
          secretFile = config.age.secrets."nextcloud/s3secret".path;
          hostname = "s3.emmberkat.com";
          useSsl = true;
          port = 443;
          usePathStyle = true;
          region = "sea";
        };
      };
      settings = {
        overwriteprotocol = "https";
        maintenance_window_start = 1;
        default_phone_region = "US";
        log_type = "systemd";
        serverid = 0;
        # Mail reaches Proton Mail Bridge on 127.0.0.1, which Nextcloud blocks by default.
        allow_local_remote_servers = true;
        # user_oidc's defaults, pinned: an OIDC uid that matches a user signs in as them.
        user_oidc = {
          auto_provision = true;
          soft_auto_provision = true;
        };
      };
      extraApps = {
        inherit (config.services.nextcloud.package.packages.apps)
          news
          contacts
          calendar
          tasks
          maps
          spreed
          mail
          cookbook
          user_oidc
          ;
        integration_immich = pkgs.fetchNextcloudApp {
          url = "https://github.com/xXRoxXeRXx/integration_immich/releases/download/v1.7.0/integration_immich.tar.gz";
          hash = "sha256-BgZzbYCmY4qvcFB4Pb6TVyH9mZS1pXcCnasnM3CN9Hc";
          license = "agpl3Only";
        };
      };
      extraAppsEnable = true;
    };

  };

  # Pocket ID provider. It lives only in Nextcloud's DB; create it once by hand:
  #
  #   sudo nextcloud-occ user_oidc:provider pocketid \
  #     --clientid=bf5eae97-a695-4124-a9e5-0492d3267ebc \
  #     --clientsecret=public-client-pkce \
  #     --discoveryuri=https://auth.emmberkat.com/.well-known/openid-configuration \
  #     --scope="openid email profile" \
  #     --unique-uid=0 \
  #     --mapping-uid=preferred_username \
  #     --mapping-display-name=name \
  #     --mapping-email=email
  #
  # The secret is a placeholder: user_oidc always sends one, Pocket ID ignores it.
  # Redirect URI: https://nextcloud.emmberkat.com/apps/user_oidc/code

}
