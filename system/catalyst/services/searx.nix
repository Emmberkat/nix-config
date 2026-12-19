{ config, ... }:
{
  age.secrets."searx/environment".file = ../secrets/searx/environment.age;

  # Backend for Hermes's web_search. Loopback only, so the limiter (meant for
  # public instances) is off.
  services.searx = {
    enable = true;
    environmentFile = config.age.secrets."searx/environment".path;
    settings = {
      server = {
        bind_address = "127.0.0.1";
        port = 8888;
        secret_key = "$SEARX_SECRET_KEY";
        limiter = false;
        public_instance = false;
      };
      # The searxng provider queries format=json, which SearXNG rejects with a
      # 403 unless json is listed here.
      search.formats = [
        "html"
        "json"
      ];
    };
  };
}
