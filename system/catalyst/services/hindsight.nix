{
  config,
  lib,
  pkgs,
  ...
}:
let
  port = 8890;

  # One router-mode llama.cpp serves both models; the section names are the
  # model names Hindsight sends.
  llamaPort = 8891;
  models = {
    bge-m3 = pkgs.fetchurl {
      url = "https://huggingface.co/ggml-org/bge-m3-Q8_0-GGUF/resolve/main/bge-m3-q8_0.gguf";
      sha256 = "aa473d51f451a22f0fcf39ba3330c14bed38a385712b1113440f69df4047a173";
    };
    bge-reranker-v2-m3 = pkgs.fetchurl {
      url = "https://huggingface.co/gpustack/bge-reranker-v2-m3-GGUF/resolve/main/bge-reranker-v2-m3-Q8_0.gguf";
      sha256 = "a43c7c9b11a4c1517e5bf95151960e1621d1b72f7a493364b01e386cf1aaa1d3";
    };
  };
  llamaPreset = pkgs.writeText "llama-cpp-models.ini" ''
    version = 1

    [*]
    n-gpu-layers = 99

    [bge-m3]
    model = ${models.bge-m3}
    embedding = true
    load-on-startup = true

    [bge-reranker-v2-m3]
    model = ${models.bge-reranker-v2-m3}
    reranking = true
    load-on-startup = true
    # Default batch (512) makes the reranker 500 ("input too large to
    # process") when a recall's candidate set is big; raise it so those
    # recalls rerank instead of failing. 0.5B Q8_0 model, fits the 3060.
    batch-size = 4096
  '';

  # fastmcp-slim is broken with mcp >= 2. Pin the whole scope: claude-agent-sdk
  # also pulls in mcp.
  hindsight = pkgs.hindsight-api-slim.override {
    python3Packages = pkgs.python3Packages.overrideScope (f: _: { mcp = f.mcp_1; });
  };
in
{
  users = {
    users.hindsight = {
      isSystemUser = true;
      group = "hindsight";
    };
    groups.hindsight = { };
  };

  services = {
    postgresql = {
      # stateVersion 23.05 would otherwise default to postgresql_14 (EOL).
      package = pkgs.postgresql_18;
      ensureDatabases = [ "hindsight" ];
      ensureUsers = [
        {
          name = "hindsight";
          ensureDBOwnership = true;
          ensureClauses.login = true;
        }
      ];
      extensions = ps: [ ps.pgvector ];
    };

    llama-cpp = {
      enable = true;
      package = pkgs.llama-cpp-cuda;
      settings = {
        port = llamaPort;
        models-preset = "${llamaPreset}";
        no-webui = true;
        metrics = true;
      };
    };

    prometheus.scrapeConfigs = [
      {
        job_name = "hindsight";
        static_configs = [ { targets = [ "127.0.0.1:${toString port}" ]; } ];
      }
      {
        # In router mode /metrics answers per model, selected by ?model=.
        job_name = "llama-server-catalyst";
        static_configs = map (model: {
          targets = [ "127.0.0.1:${toString llamaPort}" ];
          labels = {
            inherit model;
            __param_model = model;
          };
        }) (builtins.attrNames models);
      }
    ];
  };

  systemd.services = {
    # pgvector is not a trusted extension, so the owner role can't create it.
    postgresql-setup.serviceConfig.ExecStartPost =
      let
        sql = pkgs.writeText "hindsight-setup.sql" ''
          CREATE EXTENSION IF NOT EXISTS "vector";
          CREATE EXTENSION IF NOT EXISTS "pg_trgm";
          CREATE EXTENSION IF NOT EXISTS "btree_gin";
          ALTER SCHEMA public OWNER TO hindsight;
        '';
      in
      [ "${lib.getExe' config.services.postgresql.package "psql"} -d hindsight -f ${sql}" ];

    hindsight = {
      description = "Hindsight agent memory server";
      after = [
        "postgresql-setup.service"
        "llama-cpp.service"
      ];
      requires = [ "postgresql-setup.service" ];
      wants = [ "llama-cpp.service" ];
      wantedBy = [ "multi-user.target" ];
      environment =
        let
          llamaUrl = "http://127.0.0.1:${toString llamaPort}";
        in
        {
          HOME = "/var/lib/hindsight";
          HINDSIGHT_API_HOST = "127.0.0.1";
          HINDSIGHT_API_PORT = toString port;
          HINDSIGHT_API_DATABASE_URL = "postgresql://hindsight@/hindsight?host=/run/postgresql";
          HINDSIGHT_API_LLM_PROVIDER = "openai";
          HINDSIGHT_API_LLM_BASE_URL = "http://10.1.0.2:8041/v1";
          HINDSIGHT_API_LLM_API_KEY = "llama-cpp-local";
          HINDSIGHT_API_LLM_MODEL = "Muse-Glimmer-1.5";
          HINDSIGHT_API_LLM_EXTRA_BODY = builtins.toJSON {
            chat_template_kwargs.reasoning_effort = "low";
          };
          HINDSIGHT_API_LLM_MAX_CONCURRENT = "1";
          HINDSIGHT_API_EMBEDDINGS_PROVIDER = "openai";
          HINDSIGHT_API_EMBEDDINGS_OPENAI_BASE_URL = "${llamaUrl}/v1";
          HINDSIGHT_API_EMBEDDINGS_OPENAI_MODEL = "bge-m3";
          HINDSIGHT_API_EMBEDDINGS_OPENAI_API_KEY = "llama-cpp-local";
          # llama.cpp's /v1/rerank speaks the cohere format; "tei" sends no model
          # field, so the router can't route it.
          HINDSIGHT_API_RERANKER_PROVIDER = "cohere";
          HINDSIGHT_API_RERANKER_COHERE_BASE_URL = "${llamaUrl}/v1/rerank";
          HINDSIGHT_API_RERANKER_COHERE_MODEL = "bge-reranker-v2-m3";
          HINDSIGHT_API_RERANKER_COHERE_API_KEY = "llama-cpp-local";
        };
      serviceConfig = {
        ExecStart = lib.getExe hindsight;
        User = "hindsight";
        Group = "hindsight";
        StateDirectory = "hindsight";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
