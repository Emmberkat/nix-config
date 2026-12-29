{
  lib,
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    swaybg
    nautilus
    vlc
    file-roller
    nextcloud-client
    zulip
    # Open-source RDP client (xfreerdp) for Citrix VDI / RDP; runs under XWayland.
    freerdp
    makemkv
    # Icons for waybar's tray, which resolves them from the user profile.
    networkmanagerapplet
  ];

  services = {
    # Shows polkit password prompts (e.g. fprintd-enroll); sway has no agent.
    polkit-gnome.enable = true;

    nextcloud-client = {
      enable = true;
      startInBackground = true;
    };

    network-manager-applet.enable = true;
  };

  # waybar's tray only speaks StatusNotifierItem, so nm-applet needs --indicator.
  xsession.preferStatusNotifierItems = true;

  gtk = {
    enable = true;
    colorScheme = "dark";
  };
  qt = {
    enable = true;
    style.name = "adwaita-dark";
  };

  wayland.windowManager.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
    config = {
      assigns."4" = [ { class = "^steam$"; } ];
      startup = [
        {
          command = "swaybg -i .background-image";
        }
      ];
      modifier = "Mod4";
      menu = "${pkgs.wofi}/bin/wofi --show drun";
      terminal = "${pkgs.foot}/bin/foot";
      keybindings = lib.mkOptionDefault {
        "Mod4+l" = "exec swaylock";
        "--locked XF86AudioRaiseVolume" =
          "exec ${pkgs.wireplumber}/bin/wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+";
        "--locked XF86AudioLowerVolume" =
          "exec ${pkgs.wireplumber}/bin/wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-";
        "--locked XF86AudioMute" =
          "exec ${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
        "--locked XF86AudioMicMute" =
          "exec ${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle";
        # brightnessctl sets the backlight through logind, so no video group or udev rule is needed.
        "--locked XF86MonBrightnessUp" = "exec ${pkgs.brightnessctl}/bin/brightnessctl set 5%+";
        "--locked XF86MonBrightnessDown" = "exec ${pkgs.brightnessctl}/bin/brightnessctl set 5%-";
      };
      bars = [ ];
    };
  };
  programs = {
    foot.enable = true;
    swaylock.enable = true;
    waybar = {
      enable = true;
      systemd.enable = true;
      settings = {
        mainBar = {
          modules-left = [ "sway/workspaces" ];
          modules-center = [ "sway/window" ];
          # battery hides itself on machines without one.
          modules-right = [
            "wireplumber"
            "cpu"
            "memory"
            "temperature"
            "battery"
            "clock"
            "tray"
          ];
        };
      };
    };
  };
}
