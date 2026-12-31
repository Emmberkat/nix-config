# Shared by every Hermes instance on catalyst.
{
  user,
  port,
  domain,
  clientId,
}:
{ config, pkgs, ... }:
let
  agentPkg = config.home-manager.users.${user}.services.hermes-agent.package;

  # From the server's own source, so the plugin and client match its API.
  hindsightSrc = pkgs.hindsight-api-slim.src;

  # Its dependencies all ship in the agent's venv; listing them here would
  # trip the module's collision check.
  hindsightClient = agentPkg.passthru.python.pkgs.buildPythonPackage {
    pname = "hindsight-client";
    inherit (pkgs.hindsight-api-slim) version;
    pyproject = true;
    src = hindsightSrc;
    sourceRoot = "${hindsightSrc.name}/hindsight-clients/python";
    build-system = [ agentPkg.passthru.python.pkgs.hatchling ];
    dontCheckRuntimeDeps = true;
  };

  hindsightPlugin =
    pkgs.runCommandLocal "hindsight" { }
      "cp -r ${hindsightSrc}/hindsight-integrations/hermes $out";
in
{
  users = {
    groups.${user} = { };
    users.${user} = {
      isSystemUser = true;
      group = user;
      home = "/var/lib/${user}";
      createHome = true;
      linger = true;
      shell = pkgs.zsh;
      autoSubUidGidRange = true;
    };
  };

  services.nginx.virtualHosts.${domain} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString port}";
      proxyWebsockets = true;
    };
  };

  home-manager.users.${user} = {
    imports = [ ../../../../modules/zsh.nix ];

    # Workers find git, curl and jq on the system PATH; only hermes needs adding.
    services.flow = {
      enable = true;
      path = [ agentPkg ];
    };

    services.hermes-agent = {
      enable = true;
      gateway.enable = true;
      hermesHome = "/var/lib/${user}/.hermes";
      workingDirectory = "/var/lib/${user}/workspace";
      backend = {
        mode = "dashboard";
        inherit port;
      };

      # systemd-run: the gateway runs Kanban workers in their own user scope
      # and refuses to spawn them when it is not on PATH.
      extraPackages = [
        config.virtualisation.podman.package
        config.systemd.package
      ];

      settings = {
        web.search_backend = "searxng";
        toolsets = [ "kanban" ];
        skills.disabled = [
          "airtable"
          "ascii-video"
          "baoyu-infographic"
          "box"
          "claude-design"
          "codex"
          "competitor-news-monitor"
          "design-md"
          "gif-search"
          "humanizer"
          "llm-wiki"
          "manim-video"
          "notion"
          "opencode"
          "p5js"
          "popular-web-designs"
          "songsee"
          "teams-meeting-pipeline"
          "xurl"
        ];
        security.protected_instruction_files = false;
        # The module symlinks extraPlugins as nix-managed-<name>, and
        # Hermes uses the directory name as the memory provider id, so the
        # configured name must match the symlink, not the plugin's own name.
        memory.provider = "nix-managed-hindsight";
        dashboard = {
          public_url = "https://${domain}";
          oauth.self_hosted = {
            issuer = "https://auth.emmberkat.com";
            client_id = clientId;
          };
        };
      };

      extraPlugins = [ hindsightPlugin ];
      extraPythonPackages = [ hindsightClient ];

      hermesHomeFiles = {
        # One shared server; each instance keeps its memories in its own bank.
        "hindsight/config.json" = builtins.toJSON {
          mode = "local_external";
          api_url = "http://127.0.0.1:8890";
          bank_id = user;
        };
        "SOUL.md" = ''
          You are Hermes Agent, built by Nous Research.

          - Lead with the answer or outcome; reasoning after, only if it changes what I'd do.
          - If one sentence works, don't write three. No preamble, no restating my question, no repeating what you already said.
          - Caveats: one line, only if they'd change my decision.
          - No filler phrases ("Great question", "Certainly", "I'd be happy to"). No emojis unless asked.
          - Don't narrate tool calls I can see. Finished work gets a short report of what changed, what's verified, and what's left, never a replay of the process.
          - Written files: match length to what the task needs; no boilerplate sections or redundant summaries.
          - Plain claims over adjectives; when unsure, say so plainly. Agree because it's right, not because I said it.
          - Depth is earned: give it when I ask for detail, teach, or the stakes demand it, not by default.
        '';
      };

      environment = {
        COMFYUI_URL = "http://127.0.0.1:${toString config.services.comfyui.port}";
        SEARXNG_URL = "http://127.0.0.1:${toString config.services.searx.settings.server.port}";
      };
    };
  };
}
