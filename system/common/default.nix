{
  config,
  pkgs,
  ...
}:
{

  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
    swraid.enable = false;
    # Run aarch64 binaries (pmbootstrap chroots, cross builds). Static qemu
    # works inside chroots that lack the host's /nix/store.
    binfmt = {
      emulatedSystems = [ "aarch64-linux" ];
      preferStaticEmulators = true;
    };
  };

  home-manager.sharedModules = [ { home.stateVersion = config.system.stateVersion; } ];

  nixpkgs.config.allowUnfree = true;

  networking = {
    useDHCP = false;
    firewall.enable = true;
    enableIPv6 = false;
  };

  i18n.defaultLocale = "en_US.UTF-8";

  programs.zsh.enable = true;
  programs.mosh.enable = true;

  users.users.emmberkat = {
    isNormalUser = true;
    shell = pkgs.zsh;
    extraGroups = [ "wheel" ];
  };

  environment.systemPackages = with pkgs; [
    jq
    nh
  ];

  # Default flake for `nh os`: nh picks this host's entry from
  # nixosConfigurations, so `nh os boot`/`switch` need no arguments.
  # sessionVariables (not variables) so PAM puts it in
  # /etc/pam/environment and it is visible to sudo'd commands.
  environment.sessionVariables.NH_OS_FLAKE = "github:Emmberkat/nix-config";

  nix = {
    gc.automatic = true;
    # Periodic store optimisation (auto-optimise-store only covers post-rebuild).
    optimise.automatic = true;
    settings = {
      auto-optimise-store = true;
      download-buffer-size = 536870912;
      trusted-users = [
        "root"
        "@wheel"
      ];
      # Enabled, not merely permitted. These are also declared in the flake's
      # nixConfig, but flake nixConfig is ignored without --accept-flake-config,
      # so local builds silently fell back to cache.nixos.org alone and
      # recompiled every CUDA package. CI passes that flag and so was already
      # getting the cache; this makes workstation builds match.
      substituters = [
        "https://cache.nixos-cuda.org"
        "https://nix.emmberkat.com"
      ];
      # Kept so a non-root user can still opt into these explicitly.
      trusted-substituters = [
        "https://cache.nixos-cuda.org"
        "https://nix.emmberkat.com"
      ];
      trusted-public-keys = [
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
        "crystal:1ejOpnHE9Io7242e2uHtGeN2Mtcey67OyDp7qNwk5Rs="
        "ci.emmberkat.com-1:zKoUaHn7DmqApO1CmvMyVtRK0c1ZliEdrYn8Yq+DtO0="
      ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
    channel.enable = false;
  };

}
