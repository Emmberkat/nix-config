let
  promHost = "prometheus.emmberkat.com";
in
{
  services = {
    prometheus = {
      enable = true;
      listenAddress = "127.0.0.1";
      webExternalUrl = "https://${promHost}/";
      # 15s so fan and temperature changes under GPU load stay visible.
      globalConfig.scrape_interval = "15s";
      scrapeConfigs = [
        {
          job_name = "prometheus";
          static_configs = [ { targets = [ "127.0.0.1:9090" ]; } ];
        }
        {
          job_name = "node";
          static_configs = [
            {
              targets = [
                "127.0.0.1:9100"
                "10.1.0.2:9100"
              ];
            }
          ];
        }
        {
          job_name = "smartctl";
          static_configs = [
            {
              targets = [
                "127.0.0.1:9633"
                "10.1.0.2:9633"
              ];
            }
          ];
        }
        {
          job_name = "nvidia-gpu";
          static_configs = [
            { targets = [ "127.0.0.1:9835" ]; }
          ];
        }
        {
          job_name = "oauth2-proxy";
          static_configs = [ { targets = [ "127.0.0.1:4181" ]; } ];
        }
        {
          job_name = "llama-server";
          static_configs = [
            { targets = [ "10.1.0.2:8041" ]; }
          ];
        }
      ];
    };

    # Shares comfyui.nix's oauth2-proxy; the callback stays on the comfy vhost.
    oauth2-proxy = {
      cookie.domain = ".emmberkat.com";
      nginx.virtualHosts.${promHost} = { };
      extraConfig.metrics-address = "127.0.0.1:4181";
    };
  };

  services.nginx.virtualHosts.${promHost} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:9090";
      proxyWebsockets = true;
    };
  };

  systemd.services.oauth2-proxy = {
    # OIDC discovery goes through nginx to Pocket ID and fails until both are up.
    after = [
      "nginx.service"
      "pocket-id.service"
    ];
    serviceConfig.RestartSec = "5s";
  };
}
