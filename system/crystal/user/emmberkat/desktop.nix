_:
{
  programs.hermes-agent.desktop.enable = true;

  wayland.windowManager.sway.config = {
    output = {
      DP-3 = {
        pos = "0 0";
      };
      DP-1 = {
        pos = "1920 0";
      };
      DP-2 = {
        pos = "4480 0";
      };
    };
    workspaceOutputAssign = [
      {
        workspace = "1";
        output = "DP-3";
      }
      {
        workspace = "2";
        output = "DP-1";
      }
      {
        workspace = "3";
        output = "DP-2";
      }
      {
        workspace = "4";
        output = "DP-1";
      }
      {
        workspace = "5";
        output = "DP-1";
      }
      {
        workspace = "6";
        output = "DP-1";
      }
      {
        workspace = "7";
        output = "DP-1";
      }
      {
        workspace = "8";
        output = "DP-1";
      }
      {
        workspace = "9";
        output = "DP-1";
      }
      {
        workspace = "0";
        output = "DP-1";
      }
    ];
  };
}
