{ pkgs, ... }:
{
  imports = [
    ./audio.nix
    ./bluetooth.nix
    ./browser.nix
    ./sway.nix
  ];

  # MakeMKV reads optical drives through the SCSI generic interface.
  boot.kernelModules = [ "sg" ];

  networking.networkmanager = {
    enable = true;
    plugins = [ pkgs.networkmanager-openconnect ];
  };
  users.users.emmberkat.extraGroups = [ "networkmanager" ];

  environment.systemPackages = [ pkgs.musl.dev ];

  home-manager.users.emmberkat.imports = [ ./home.nix ];
}
