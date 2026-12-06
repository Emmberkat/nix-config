{
  config,
  pkgs,
  ...
}:
let
  port = 8042;
  swsPort = 8787;
in
{

  age.secrets = {
    "frigate/environment".file = ../secrets/frigate/environment.age;
  };

  # HA 2026.11's mcp client integration pins mcp==2.3.0, so the HA package
  # set runs the mainline mcp 2 (a pin to mcp_1 1.29.0 fails with "cannot
  # import name 'MCPError'"). nixpkgs marks fastmcp-slim 3.4.7 broken against
  # mcp 2, but that only affects pylitterbot.mcp, which HA's litterrobot
  # integration never imports (it imports top-level pylitterbot only), so
  # ignore the flag. Upstream fastmcp-slim has since un-pinned mcp (3.4.13+),
  # so this can go once nixpkgs updates fastmcp past 3.4.7.
  nixpkgs.config.problems.handlers."fastmcp-slim".broken = "ignore";

  systemd.services = {
    frigate.serviceConfig.EnvironmentFile = config.age.secrets."frigate/environment".path;
    home-assistant.path = [ pkgs.ffmpeg-headless ];
  };

  services = {
    nginx.virtualHosts = {
      "home.emmberkat.com" = {
        enableACME = true;
        forceSSL = true;
        locations."/" = {
          proxyPass = "http://localhost:${toString port}";
          proxyWebsockets = true;
        };
      };
      "frigate.emmberkat.com" = {
        enableACME = true;
        forceSSL = true;
      };
    };
    home-assistant = {
      enable = true;
      package = pkgs.home-assistant.overrideAttrs { doInstallCheck = false; };
      # The local_openai custom component negotiates HTTP/2 for LLM requests
      # but does not declare h2 in its manifest; HA runs with --skip-pip, so
      # add it here or setup fails with "ImportError: h2 not installed".
      extraPackages = python3Packages: with python3Packages; [ h2 ];
      customComponents = with pkgs.home-assistant-custom-components; [
        auth_oidc
        frigate
        local_openai

        (pkgs.buildHomeAssistantComponent rec {
          owner = "valentinfrlch";
          domain = "llmvision";
          version = "1.7.0";

          src = pkgs.fetchFromGitHub {
            owner = "valentinfrlch";
            repo = "ha-llmvision";
            tag = "v${version}";
            hash = "sha256-EjbnkMQQdcKgSNEQLEmMdsifi/FdPW33te+0l9RRk00=";
          };

          dependencies = with pkgs.home-assistant.python3Packages; [
            boto3
            aiosqlite
            aiofile
          ];

          ignoreVersionRequirement = [
            "boto3"
            "aiosqlite"
            "aiofile"
          ];

        })

      ];

      extraComponents = [
        "esphome"
        "zha"
        "zwave_js"
        "isal"
        "usb"
        "tts"
        "stt"
        "whisper"
        "piper"
        "wyoming"
        "ollama"
        "imap"
        "roborock"
        "met"
        "nextcloud"
        "shopping_list"
        "scl"
        "tile"
        "webostv"
        "waze_travel_time"
        "opower"
        "habitica"
        "steam_online"
        "google"
        "google_mail"
        "tesla_fleet"
        "jellyfin"
        "litterrobot"
        "lutron_caseta"
        "reolink"
        "homekit_controller"
        "androidtv_remote"
        "surepetcare"
      ];
      configDir = "/mnt/hass";
      config = {
        default_config = { };
        homeassistant = {
          allowlist_external_dirs = [ "/media" ];
        };
        http = {
          server_port = port;
          use_x_forwarded_for = true;
          trusted_proxies = [
            "127.0.0.1"
            "::1"
          ];
        };
        "automation ui" = "!include automations.yaml";
        "scene ui" = "!include scenes.yaml";
        "script ui" = "!include scripts.yaml";

        # Pocket ID (pocketid.nix) login, added next to the built-in
        # username/password provider, which stays for the companion app,
        # local-only access, and recovery when auth.emmberkat.com is down.
        # Public client: no secret, PKCE (on by default) instead. Redirect
        # URI registered on the Pocket ID client:
        #   https://home.emmberkat.com/auth/oidc/callback
        auth_oidc = {
          client_id = "eac92317-0eb9-4c22-9161-f4735e526252";
          discovery_url = "https://auth.emmberkat.com/.well-known/openid-configuration";
          display_name = "Pocket ID";
          features = {
            # First OIDC login attaches to the existing HA user whose local
            # username equals the Pocket ID preferred_username, instead of
            # creating a second account.
            automatic_user_linking = true;
            # Links to existing users, so no duplicate person entities.
            automatic_person_creation = false;
            # nginx terminates TLS; build https:// redirect URIs regardless
            # of how the forwarded scheme reaches HA.
            force_https = true;
          };
          # Defaults: username <- preferred_username, name <- name, and new
          # (unlinked) users become admins only if in the Pocket ID
          # "admins" group, otherwise regular users.
        };
      };
    };

    wyoming = {
      piper = {
        # jarvis is an English (en_GB) voice, so skip piper-tts's Japanese
        # extra: pyopenjtalk-plus's own test suite fails on Python 3.14
        # (expects "must be str", pydantic raises "Expected str, got int").
        package = pkgs.wyoming-piper.override {
          piper-tts = pkgs.piper-tts.override { withJapanese = false; };
        };

        servers.hass = {
          enable = true;
          uri = "tcp://0.0.0.0:10200";

          voice = "jarvis-high";
          extraArgs =
            let
              repo = pkgs.fetchgit {
                url = "https://huggingface.co/jgkawell/jarvis";
                rev = "37f8763122312665f091d1fc760abaf1f79b02cc";
                fetchLFS = true;
                nonConeMode = true;
                sparseCheckout = [ "/en/en_GB/jarvis/high/jarvis-high.onnx*" ];
                hash = "sha256-4to5pqyNtn3BlxXzw69dcJjEfAosBiXs46Hkb4eQgJE=";
              };
            in
            [
              "--data-dir"
              "${repo}/en/en_GB/jarvis/high"
            ];
        };
      };

      faster-whisper = {
        package = pkgs.pkgsCuda.wyoming-faster-whisper.override {
          python3Packages = pkgs.pkgsCuda.python3Packages.overrideScope (
            _: _: { inherit (pkgs.python3Packages) onnxruntime; }
          );
        };
        servers.hass = {
          enable = true;
          uri = "tcp://0.0.0.0:10300";
          language = "en";
          model = "medium.en";
          sttLibrary = "faster-whisper";
          device = "cuda";
        };
      };

    };

    mosquitto = {
      enable = true;
      listeners = [
        {
          acl = [ "pattern readwrite #" ];
          omitPasswordAuth = true;
          settings.allow_anonymous = true;
        }
      ];
    };

    # The module's nginx serves the API without auth on this loopback port.
    prometheus.scrapeConfigs = [
      {
        job_name = "frigate";
        metrics_path = "/api/metrics";
        static_configs = [ { targets = [ "127.0.0.1:5000" ]; } ];
      }
    ];

    frigate = {
      enable = true;
      package = pkgs.pkgsCuda.frigate;
      checkConfig = false;
      hostname = "frigate.emmberkat.com";
      vaapiDriver = "nvidia";
      settings = {
        ffmpeg.hwaccel_args = "preset-nvidia";
        face_recognition = {
          enabled = true;
          model_size = "small";
        };

        detectors = {
          onnx_0 = {
            type = "onnx";
          };
        };

        model = {
          model_type = "yolo-generic";
          width = 640;
          height = 640;
          input_tensor = "nchw";
          input_dtype = "float";
          input_pixel_format = "rgb";
          labelmap_path = ./coco-80.txt;
          path = pkgs.stdenv.mkDerivation {
            name = "yolo26";
            buildInputs = [
              (pkgs.python3.withPackages (
                ps: with ps; [
                  ultralytics
                  onnxruntime
                  onnx
                  onnxslim
                ]
              ))
            ];
            src = pkgs.fetchurl {
              url = "https://github.com/ultralytics/assets/releases/download/v8.4.0/yolo26m.pt";
              hash = "sha256-QBzqmrI60ZJG/3dEhZgWvFmfNQ6Tyd0wNntvCgdF0Lc=";
            };
            dontUnpack = true;
            buildPhase = ''
              cp $src yolo.pt
              yolo export model=yolo.pt format=onnx end2end=False imgsz=640 simplify=True opset=17
            '';
            installPhase = ''
              cp yolo.onnx $out
            '';
          };
        };

        classification.custom = {
          cats = {
            enabled = true;
            name = "cats";
            threshold = 0.8;
            object_config = {
              objects = [ "cat" ];
              classification_type = "sub_label";
            };
          };

          people = {
            enabled = true;
            name = "people";
            threshold = 0.8;
            object_config = {
              objects = [ "person" ];
              classification_type = "attribute";
            };
          };

        };

        detect.enabled = true;
        objects.track = [
          "person"
          "cat"
          "cell phone"
          "laptop"
        ];
        record = {
          enabled = true;
          continuous.days = 3;
          motion.days = 7;
          alerts.retain = {
            days = 30;
            mode = "all";
          };
          detections.retain = {
            days = 30;
            mode = "all";
          };
        };
      };
      # Pin the config version so Frigate skips its in-place 0.13->0.18
      # migration. The 0.17-0 step misreads the named-provider `genai`
      # block (genai.kuzco) as legacy flat keys and relocates it under
      # objects.genai, which fails validation and drops Frigate into safe
      # mode with zero cameras.
      settings.version = "0.18-0";
      # Vision provider for the chat API behind Assist's frigate_query tool.
      # Roles are explicit: embeddings needs a dedicated embedding model.
      settings.genai.kuzco = {
        provider = "llamacpp";
        base_url = "http://10.1.0.2:8041";
        model = "Qwen3.8-27B";
        roles = [ "chat" "descriptions" ];
      };
      settings.mqtt = {
        enabled = true;
        host = "localhost";
      };
      settings.cameras = {
        "front_door" = {
          ffmpeg.inputs = [
            {
              path = "rtsp://frigate:{FRIGATE_RTSP_PASSWORD}@10.0.1.135:554/Preview_01_main";
              roles = [
                "detect"
                "record"
                "audio"
              ];
            }
          ];
        };
        "master_bedroom" = {
          ffmpeg.inputs = [
            {
              path = "rtsp://frigate:{FRIGATE_RTSP_PASSWORD}@10.0.1.139:554/cam/realmonitor?channel=1&subtype=0";
              roles = [
                "detect"
                "record"
                "audio"
              ];
            }
          ];
        };
        "office" = {
          ffmpeg.inputs = [
            {
              path = "rtsp://frigate:{FRIGATE_RTSP_PASSWORD}@10.0.1.137:554/cam/realmonitor?channel=1&subtype=0";
              roles = [
                "detect"
                "record"
                "audio"
              ];
            }
          ];
        };
        "entry_stairs" = {
          ffmpeg.inputs = [
            {
              path = "rtsp://frigate:{FRIGATE_RTSP_PASSWORD}@10.0.1.132:554/cam/realmonitor?channel=1&subtype=0";
              roles = [
                "detect"
                "record"
                "audio"
              ];
            }
          ];
        };
        "living_room" = {
          ffmpeg.inputs = [
            {
              path = "rtsp://frigate:{FRIGATE_RTSP_PASSWORD}@10.0.1.131:554/cam/realmonitor?channel=1&subtype=0";
              roles = [
                "detect"
                "record"
                "audio"
              ];
            }
          ];
        };
      };
    };

  };

  networking.firewall.allowedTCPPorts = [ swsPort ];

}
