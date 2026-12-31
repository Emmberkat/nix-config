{
  config,
  lib,
  pkgs,
  ...
}:
let
  officialPlugins = pkgs.fetchFromGitHub {
    owner = "NousResearch";
    repo = "hermes-official-plugins";
    rev = "80025332933bf84fb3c7b68f369d9fe59a771e98";
    hash = "sha256-eI0XGxwrM9D9a6Vdoj+yAGDGJalaUgLE1fw+aLHjb8c=";
  };

  # Nix builds of Hermes report version 0.0.0, so the plugin's
  # requires_hermes gate would skip it even though this core has
  # pluggable delegation providers.
  advancedDelegationPlugin = pkgs.runCommandLocal "advanced-delegation" { } ''
    cp -r --no-preserve=mode ${officialPlugins}/advanced-delegation $out
    sed -i '/^requires_hermes:/d' $out/plugin.yaml
  '';
in
{
  imports = [
    (import ./instance.nix {
      user = "hermes";
      port = 9119;
      domain = "hermes.emmberkat.com";
      clientId = "4a326920-c869-423c-bbd6-e201a99e4f8b";
    })
  ];

  age.secrets = {
    "hermes/messaging-env" = {
      file = ../../secrets/hermes/messaging-env.age;
      owner = "hermes";
    };

    "hermes/mcp" = {
      file = ../../secrets/hermes/mcp.age;
      owner = "hermes";
    };

    "hermes/claude-oauth-token" = {
      file = ../../secrets/hermes/claude-oauth-token.age;
      owner = "hermes";
    };

    "hermes/api-server-key" = {
      file = ../../secrets/hermes/api-server-key.age;
      owner = "hermes";
    };

    # NEXTCLOUD_PASSWORD=<app password of the "hermes" Nextcloud user>
    "hermes/nextcloud-env" = {
      file = ../../secrets/hermes/nextcloud-env.age;
      owner = "hermes";
    };

    # FORGEJO_TOKEN=<git.emmberkat.com PAT: read:repository, write:repository,
    # read:issue; scoped to Muster/kitdata, so it can open PRs there>
    "hermes/forgejo-env" = {
      file = ../../secrets/hermes/forgejo-env.age;
      owner = "hermes";
    };
  };

  home-manager.users.hermes = {
    home.packages = [ pkgs.gmkit ];

    # Without it, gmcli mcp auto-starts a daemon that exits after 10 idle
    # minutes; staying connected keeps the pairing refreshed and the archive live.
    # Sends go out directly; Hermes confirms each text in chat first.
    systemd.user.services.gmcli = {
      Unit.Description = "gmkit Google Messages daemon";
      Service = {
        ExecStart = "${lib.getExe pkgs.gmkit} serve --read-only=false --sends direct";
        # always: re-pairing (gmcli auth) stops the daemon with a clean exit.
        # Backoff so a persistent error doesn't redo the phone import every 30s.
        Restart = "always";
        RestartSec = 30;
        RestartSteps = 6;
        RestartMaxDelaySec = "1h";
      };
      Install.WantedBy = [ "default.target" ];
    };

    services.hermes-agent = {
      mcpServers = {
        # Google Messages (RCS/SMS/MMS) via gmkit: `gmcli mcp` auto-starts
        # the `gmcli serve` daemon. Pair once with `gmcli auth` (QR).
        google-messages = {
          command = lib.getExe pkgs.gmkit;
          args = [ "mcp" ];
        };

        github = {
          command = "npx";
          args = [
            "-y"
            "@modelcontextprotocol/server-github"
          ];
        };

        # The app password is read from $HERMES_HOME/.env at spawn, not from the store.
        nextcloud = {
          command = lib.getExe pkgs.nextcloud-mcp-server;
          args = [
            "run"
            "--transport"
            "stdio"
          ];
          env = {
            NEXTCLOUD_HOST = "https://${config.services.nextcloud.hostName}";
            NEXTCLOUD_USERNAME = "emmberkat";
            NEXTCLOUD_PASSWORD = "\${NEXTCLOUD_PASSWORD}";
          };
        };

        # The public URL: the Pocket ID token's resource must match it.
        # Sign in once with `hermes mcp login muster`.
        muster = {
          url = "https://muster.emmberkat.com/mcp";
          auth = "oauth";
          timeout = 120;
          connect_timeout = 30;
        };
      };

      settings = {
        model = {
          provider = "custom";
          base_url = "http://10.1.0.2:8041/v1";
          api_key = "llama-cpp-local";
          default = "Muse-Glimmer-1.5";
          # Hermes can't detect vision for a local GGUF; kuzco loads the mmproj.
          supports_vision = true;
        };

        skills = {
          external_dirs = [ "${pkgs.field-guide-skill}" ];
          # Empty, not unset: the config merge keeps a removed key on disk.
          auto_load = [ ];
        };

        # Device flow (no browser on catalyst). The scope must be explicit, or the
        # token carries no Muster permissions.
        mcp_servers.muster.oauth = {
          client_id = "f4b5eabb-ca92-4187-a0aa-d713073f6e43";
          flow = "device";
          scope = "muster:read muster:write offline_access";
        };

        plugins.enabled = [
          "advanced-delegation"
          "comfyui"
          "git-review"
        ];

        delegation = {
          backend = "model_map";
          backends.model_map.options = [
            {
              name = "fast";
              description = "Claude Sonnet; well-specified subtasks: research, lookups, summaries, routine edits.";
              provider = "anthropic";
              model = "claude-sonnet-5-5";
            }
            {
              name = "deep";
              description = "Claude Opus, high effort; hard debugging, design and review.";
              provider = "anthropic";
              model = "claude-opus-5-5";
              reasoning_effort = "high";
            }
            {
              name = "local";
              description = "Local model on kuzco; private and free, but slower and weaker.";
              base_url = "http://10.1.0.2:8041/v1";
              api_key = "llama-cpp-local";
              model = "Muse-Glimmer-1.5";
            }
          ];
        };
        image_gen.provider = "comfyui";

        # Persistent browser profile, so logins survive sessions.
        browser.user_data_dir = "/var/lib/hermes/.hermes/hermes-browser-profile";
      };

      extraPackages = [ pkgs.bitwarden-cli ];

      extraPlugins = [
        (pkgs.fetchFromGitHub {
          owner = "mister-ideas";
          repo = "git-review";
          rev = "a1944377c3f8d5699668b67379be9bf63ca0cee7";
          hash = "sha256-gO0wovB/OIxMLWLF2KovISyTL+8eA+oKGlsjMfs2rEI=";
        })
        (pkgs.runCommandLocal "comfyui" { } "cp -r ${./plugins/comfyui} $out")
        advancedDelegationPlugin
      ];

      environment = {
        TELEGRAM_ALLOWED_USERS = "1629004256";
        DISCORD_ALLOWED_USERS = "288503618250735616";
        API_SERVER_ENABLED = "true";
        API_SERVER_HOST = "127.0.0.1";
        API_SERVER_PORT = "8642";
      };

      environmentFiles = [
        config.age.secrets."hermes/mcp".path
        config.age.secrets."hermes/messaging-env".path
        config.age.secrets."hermes/claude-oauth-token".path
        config.age.secrets."hermes/api-server-key".path
        config.age.secrets."hermes/nextcloud-env".path
        config.age.secrets."hermes/forgejo-env".path
      ];
    };
  };
}
