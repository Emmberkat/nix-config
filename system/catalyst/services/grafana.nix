{ config, ... }:
let
  grafHost = "grafana.emmberkat.com";
in
{
  services = {
    prometheus.scrapeConfigs = [
      {
        job_name = "grafana";
        static_configs = [ { targets = [ "127.0.0.1:3100" ]; } ];
      }
    ];

    grafana = {
      enable = true;
      settings = {
        server = {
          # 3000 is forgejo's.
          http_addr = "127.0.0.1";
          http_port = 3100;
          root_url = "https://${grafHost}/";
        };
        # oauth2-proxy handles login; Grafana trusts the X-User header it passes.
        "auth.anonymous".enabled = false;
        "auth.proxy" = {
          enabled = true;
          auto_sign_in = true;
          header_name = "X-User";
          org_name = "Main Org.";
        };
        security = {
          secret_key =
            "$__file" + "{" + config.age.secrets."grafana/secret-key".path + "}";
        };
      };
      provision = {
        datasources.settings = {
          apiVersion = 1;
          datasources = [
            {
              # The provisioned dashboards select their datasource by the
              # name "prometheus" via a template variable.
              name = "prometheus";
              type = "prometheus";
              access = "proxy";
              url = "http://127.0.0.1:9090";
              isDefault = true;
            }
          ];
        };
        dashboards.settings = {
          apiVersion = 1;
          providers = [
            {
              name = "default";
              type = "file";
              options.path = ../grafana/dashboards;
            }
          ];
        };
      };
    };

    # Shares comfyui.nix's oauth2-proxy and its *.emmberkat.com cookie.
    oauth2-proxy.nginx.virtualHosts.${grafHost} = { };
  };

  services.nginx.virtualHosts.${grafHost} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:3100";
      proxyWebsockets = true;
    };
  };

  age.secrets."grafana/secret-key" = {
    file = ../secrets/grafana/secret-key.age;
    # Grafana reads the file at startup as the grafana user.
    group = "grafana";
    mode = "0440";
  };
}
