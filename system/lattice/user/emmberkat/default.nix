{
  pkgs,
  ...
}:
{
  imports = [
    ./desktop.nix
  ];

  programs.hermes-agent = {
    enable = true;
    desktop.enable = true;
  };

  # Only merges settings and plugins: the gateway is off, so no service starts.
  services.hermes-agent = {
    enable = true;

    settings.plugins.enabled = [ "git-review" ];

    extraPlugins = [
      (pkgs.fetchFromGitHub {
        owner = "mister-ideas";
        repo = "git-review";
        rev = "a1944377c3f8d5699668b67379be9bf63ca0cee7";
        hash = "sha256-gO0wovB/OIxMLWLF2KovISyTL+8eA+oKGlsjMfs2rEI=";
      })
    ];
  };
}
