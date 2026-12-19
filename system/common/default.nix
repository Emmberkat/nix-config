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

  # sessionVariables, so sudo'd `nh os` sees it too.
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
      # Not just trusted: flake nixConfig is ignored without --accept-flake-config.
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
