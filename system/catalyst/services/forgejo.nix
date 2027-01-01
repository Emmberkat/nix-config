{ config, ... }:
{
  # The runner is created in Forgejo's site administration, so it serves every repo.
  sops.secrets.forgejo-runner-token = {
    sopsFile = ../secrets/forgejo-runner.yaml;
    key = "token";
    restartUnits = [ "forgejo-runner-catalyst.service" ];
  };

  services = {
    forgejo = {
      enable = true;
      settings = {
        server = {
          DOMAIN = "git.emmberkat.com";
          ROOT_URL = "https://git.emmberkat.com/";
          HTTP_ADDR = "127.0.0.1";
          HTTP_PORT = 3000;
        };
        # Public repos are readable without signing in (cargo fetches a fork); new repos are private.
        service = {
          DISABLE_REGISTRATION = true;
          REQUIRE_SIGNIN_VIEW = false;
        };
        "service.explore".REQUIRE_SIGNIN_VIEW = true;
        repository.DEFAULT_PRIVATE = "private";
        # Still lets OIDC logins create accounts while local sign-up is off.
        oauth2_client = {
          ENABLE_AUTO_REGISTRATION = true;
          USERNAME = "nickname";
          OPENID_CONNECT_SCOPES = "profile email";
        };
        session.COOKIE_SECURE = true;
        metrics.ENABLED = true;
      };
    };

    forgejo-runner.instances.catalyst = {
      enable = true;
      settings = {
        runner.labels = [
          "python:docker://docker.io/library/python:3.13-bookworm"
          # Has Node, so workflows can use actions such as actions/checkout.
          "node:docker://docker.io/library/node:24-bookworm"
          "nix:docker://docker.io/nixos/nix:2.36.1"
        ];
        container.force_pull = true;
        server.connections.default = {
          url = config.services.forgejo.settings.server.ROOT_URL;
          uuid = "c3f7b368-157f-4b8a-9e41-61305cf85eb4";
        };
      };
      secrets.server.connections.default.token_url = config.sops.secrets.forgejo-runner-token.path;
    };

    nginx.virtualHosts."git.emmberkat.com" = {
      enableACME = true;
      forceSSL = true;
      locations."/".proxyPass = "http://127.0.0.1:3000";
      # Without a token Forgejo serves /metrics to anyone; keep it on loopback.
      locations."= /metrics".return = "404";
    };

    prometheus.scrapeConfigs = [
      {
        job_name = "forgejo";
        static_configs = [ { targets = [ "127.0.0.1:3000" ]; } ];
      }
    ];
  };

  # Job containers get their own uids: with the host's, a host build's cleanup SIGKILLs CI
  # builders sharing its nixbld uid. The runner's own --userns option only accepts "host".
  systemd.services.podman.environment.PODMAN_USERNS = "auto";
  # Podman takes auto ranges from this user's subordinate ids.
  users = {
    users.containers = {
      isSystemUser = true;
      group = "containers";
      subUidRanges = [
        {
          startUid = 2147483647;
          count = 2147483648;
        }
      ];
      subGidRanges = [
        {
          startGid = 2147483647;
          count = 2147483648;
        }
      ];
    };
    groups.containers = { };
  };

  # Rootful until the runner module supports rootless Podman (its TODO).
  virtualisation = {
    podman = {
      enable = true;
      autoPrune.enable = true;
    };
    # Podman's default pools are all inside 10.0.0.0/8, which the LAN route covers.
    containers.containersConf.settings.network.default_subnet_pools = [
      {
        base = "172.16.0.0/12";
        size = 24;
      }
    ];
  };
}
