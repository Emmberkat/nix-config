_:
let
  root = "/var/www/gifts";
in
{
  services.nginx.virtualHosts."gifts.emmberkat.com" = {
    enableACME = true;
    forceSSL = true;
    inherit root;
  };

  # Static files are deployed by hand, not from this repo.
  systemd.tmpfiles.settings.gifts.${root}.d = {
    user = "hermes";
    group = "nginx";
    mode = "755";
  };
}
