_: {
  services.nginx.virtualHosts."muster.emmberkat.com" = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      # Not 8080: the UniFi controller hardcodes it and crash-loops without it.
      proxyPass = "http://127.0.0.1:8085";
      proxyWebsockets = true;
    };
  };
}
