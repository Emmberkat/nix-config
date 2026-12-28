{ config, ... }:
{
  imports = [
    ./comfyui.nix
    ./forgejo.nix
    ./garage.nix
    ./gifts.nix
    ./grafana.nix
    ./homeassistant.nix
    ./hermes
    ./hindsight.nix
    ./immich.nix
    ./jellyfin.nix
    ./mastodon.nix
    ./muster.nix
    ./mysql.nix
    ./nextcloud.nix
    ./nextcloud-music-sync.nix
    ./oauth2-proxy.nix
    ./pocketid.nix
    ./prometheus.nix
    ./protonmail-bridge.nix
    ./qbittorrent.nix
    ./searx.nix
    ./unifi.nix
    ./wyoming-speaker-id.nix
  ];

  networking.firewall.allowedTCPPorts = [
    80
    443
  ];

  age.secrets = {
    "ddclient/password".file = ../secrets/ddclient/password.age;
  };

  services.ddclient = {
    enable = true;
    protocol = "namecheap";
    server = "dynamicdns.park-your-domain.com";
    username = "emmberkat.com";
    passwordFile = config.age.secrets."ddclient/password".path;
    domains = [
      "@.emmberkat.com"
      "*.emmberkat.com"
    ];
  };

  # The prestart's `install -o ddclient` needs the DynamicUser resolvable,
  # which races nscd at boot.
  systemd.services.ddclient.after = [ "nss-user-lookup.target" ];

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    clientMaxBodySize = "0";
    virtualHosts."emmberkat.com" = {
      default = true;
      enableACME = true;
      forceSSL = true;
    };
  };

  security.acme = {
    acceptTerms = true;
    defaults.email = "emmabenkart@gmail.com";
  };

}
