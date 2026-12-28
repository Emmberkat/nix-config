{ pkgs, ... }:
let
  comfyPort = 8188;
  comfyHost = "comfy.emmberkat.com";
in
{
  services = {
    comfyui = {
      enable = true;
      # The default comfyui's torch is built without CUDA.
      package = pkgs.pkgsCuda.comfyui;
      extraPackages = ps: with ps; [ comfyui-manager ];
      # The frontend shows the Manager only with the literal --enable-manager, and
      # only the legacy UI has the model downloader.
      extraArgs = [
        "--enable-manager"
        "--enable-manager-legacy-ui"
      ];
      # The Manager refuses model installs unless ComfyUI listens on loopback.
      listen = [ "127.0.0.1" ];
      port = comfyPort;
      dataDir = "/mnt/comfyui";
    };

    nginx.virtualHosts.${comfyHost} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString comfyPort}";
        proxyWebsockets = true;
        extraConfig = ''
          allow 127.0.0.1/32;
          allow 10.0.0.0/8;
          deny all;
        '';
      };
    };

    # ComfyUI has no auth of its own.
    oauth2-proxy.nginx.virtualHosts.${comfyHost} = { };
  };

  # /mnt/comfyui is nofail; don't write to the root drive under it.
  systemd.services.comfyui.unitConfig.RequiresMountsFor = [ "/mnt/comfyui" ];
}
