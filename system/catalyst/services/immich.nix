{ config, ... }:
{
  services = {
    nginx.virtualHosts = {
      "photos.emmberkat.com" = {
        enableACME = true;
        forceSSL = true;
        locations."/" = {
          proxyPass = "http://localhost:${toString config.services.immich.port}";
          proxyWebsockets = true;
        };
      };
    };

    immich = {
      enable = true;
      port = 2283;
      mediaLocation = "/mnt/immich";

      # The microservices default, 8082, is taken by Frigate's jsmpeg.
      environment = {
        IMMICH_TELEMETRY_INCLUDE = "all";
        IMMICH_API_METRICS_PORT = "8081";
        IMMICH_MICROSERVICES_METRICS_PORT = "8083";
      };

      # Locks the admin settings page; anything unset reverts to Immich's defaults.
      settings = {
        server.externalDomain = "https://photos.emmberkat.com";

        # Redirect URIs: https://photos.emmberkat.com/auth/login,
        # https://photos.emmberkat.com/user-settings, app.immich:///oauth-callback
        oauth = {
          enabled = true;
          issuerUrl = "https://auth.emmberkat.com";
          # Public client: the empty secret means PKCE.
          clientId = "301e6638-6ba8-4229-a9f6-f6752191ce36";
          scope = "openid email profile";
          buttonText = "Login with Pocket ID";
          # Existing Immich users are linked by matching email on first login.
          autoRegister = true;
          autoLaunch = false;
        };
        passwordLogin.enabled = true;
      };
    };

    prometheus.scrapeConfigs = [
      {
        job_name = "immich";
        static_configs = [
          {
            targets = [
              "127.0.0.1:8081"
              "127.0.0.1:8083"
            ];
          }
        ];
      }
    ];
  };
}
