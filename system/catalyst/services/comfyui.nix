{ config, pkgs, ... }:
let
  comfyPort = 8188;
  comfyHost = "comfy.emmberkat.com";
  # Public Pocket ID client; callback https://comfy.emmberkat.com/oauth2/callback
  pocketIdClientId = "975ccd04-79d6-424d-9a1e-047c74c2e4b4";
in
{
  services = {
    comfyui = {
      enable = true;
      # The default comfyui's torch is built without CUDA.
      package = pkgs.pkgsCuda.comfyui;
      extraPackages = ps: with ps; [ comfyui-manager ];
      # The frontend shows the Manager only with the literal --enable-manager, and
      # only the legacy UI has the model downloader.
      extraArgs = [
        "--enable-manager"
        "--enable-manager-legacy-ui"
      ];
      # The Manager refuses model installs unless ComfyUI listens on loopback.
      listen = [ "127.0.0.1" ];
      port = comfyPort;
      dataDir = "/mnt/comfyui";
    };

    nginx.virtualHosts.${comfyHost} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString comfyPort}";
        proxyWebsockets = true;
        extraConfig = ''
          allow 127.0.0.1/32;
          allow 10.0.0.0/8;
          deny all;
        '';
      };
    };

    # ComfyUI has no auth of its own.
    oauth2-proxy = {
      enable = true;
      provider = "oidc";
      oidcIssuerUrl = "https://auth.emmberkat.com";
      clientID = pocketIdClientId;
      # Placeholder: oauth2-proxy requires a secret; Pocket ID ignores it for public clients.
      clientSecretFile = "${pkgs.writeText "pocketid-public-client-secret" "public-client-pkce"}";
      cookie.secretFile = config.sops.secrets.oauth2-proxy-cookie-secret.path;
      redirectURL = "https://${comfyHost}/oauth2/callback";
      email.addresses = "emmabenkart@gmail.com";
      reverseProxy = true;
      trustedProxyIP = [ "127.0.0.1/32" ];
      setXauthrequest = true;
      # The default "force" shows the consent screen on every login.
      approvalPrompt = "auto";
      passBasicAuth = false;
      extraConfig = {
        code-challenge-method = "S256";
        skip-provider-button = true;
      };
      nginx = {
        domain = comfyHost;
        virtualHosts.${comfyHost} = { };
      };
    };
  };

  # 32 random bytes, base64url.
  sops.secrets.oauth2-proxy-cookie-secret = {
    sopsFile = ../secrets/oauth2-proxy.yaml;
    key = "cookie_secret";
    restartUnits = [ "oauth2-proxy.service" ];
  };

  # /mnt/comfyui is nofail; don't write to the root drive under it.
  systemd.services = {
    comfyui.unitConfig.RequiresMountsFor = [ "/mnt/comfyui" ];
    # OIDC discovery goes through nginx to Pocket ID and fails until both are up.
    oauth2-proxy = {
      after = [
        "nginx.service"
        "pocket-id.service"
      ];
      serviceConfig.RestartSec = "5s";
    };
  };
}
