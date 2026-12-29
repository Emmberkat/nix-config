{ config, pkgs, ... }:
let
  ssoHost = "sso.emmberkat.com";
  # Public Pocket ID client; callback https://sso.emmberkat.com/oauth2/callback
  pocketIdClientId = "975ccd04-79d6-424d-9a1e-047c74c2e4b4";
in
{
  services = {
    oauth2-proxy = {
      enable = true;
      provider = "oidc";
      oidcIssuerUrl = "https://auth.emmberkat.com";
      clientID = pocketIdClientId;
      # Placeholder: oauth2-proxy requires a secret; Pocket ID ignores it for public clients.
      clientSecretFile = "${pkgs.writeText "pocketid-public-client-secret" "public-client-pkce"}";
      cookie = {
        domain = ".emmberkat.com";
        secretFile = config.sops.secrets.oauth2-proxy-cookie-secret.path;
      };
      redirectURL = "https://${ssoHost}/oauth2/callback";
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
        whitelist-domain = ".emmberkat.com";
      };
      nginx.domain = ssoHost;
    };

    nginx.virtualHosts.${ssoHost} = {
      enableACME = true;
      forceSSL = true;
      locations."/".return = "302 https://auth.emmberkat.com/";
    };
  };

  # 32 random bytes, base64url.
  sops.secrets.oauth2-proxy-cookie-secret = {
    sopsFile = ../secrets/oauth2-proxy.yaml;
    key = "cookie_secret";
    restartUnits = [ "oauth2-proxy.service" ];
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
