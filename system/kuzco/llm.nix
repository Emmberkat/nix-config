{
  lib,
  pkgs,
  ...
}:
let
  llamaPort = 8041;

  # nixpkgs has 1.1.1, which can't load Muse Glimmer 1.5's vision projector.
  llamaSrc = pkgs.fetchFromGitHub {
    owner = "ggml-org";
    repo = "llama.cpp";
    tag = "b13544";
    hash = "sha256-0fPBAebn5V8D954P4PUiwDVL8+VmlG0/DLkDwwspaUU=";
  };
  llama-cpp =
    (pkgs.pkgsRocm.llama-cpp.override { rocmGpuTargets = [ "gfx1100" ]; }).overrideAttrs
      (old: {
        version = "1.2.0-b13544";
        src = llamaSrc;
        npmDeps = pkgs.fetchNpmDeps {
          name = "llama-cpp-b13544-npm-deps";
          src = llamaSrc;
          sourceRoot = "${llamaSrc.name}/ui/apps/chat";
          hash = "sha256-DTRhawes52okfj8z8F5fhrU7KeAOUoxyAcb1xaaRyiw=";
        };
        # nixpkgs bakes its build number and commit into the flags.
        cmakeFlags = map (builtins.replaceStrings
          [ "=12977" "=1579b02" ]
          [
            "=13544"
            "=9dfd26f"
          ]
        ) old.cmakeFlags;
      });

  metaRepo = "https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-GGUF/resolve/916bf4e6737f6e99751310a7d4c569f21da516aa";
  # llama.cpp can only download a draft model by quant tag, which also matches Meta's main file.
  drafter = pkgs.fetchurl {
    url = "${metaRepo}/dflash-Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf";
    hash = "sha256-9gq23uEIfYMM6hYei5qgGQ/k4d2FenjKqJKqJmT0YdI=";
  };
in
{
  services.llama-cpp = {
    enable = true;
    package = llama-cpp;

    openFirewall = true;

    settings = {
      host = "0.0.0.0";
      port = llamaPort;
      metrics = true;

      model-url = "https://huggingface.co/AtomicChat/Muse-Glimmer-1.5-30B-Uncensored-GGUF/resolve/8ef2a4b676103e8541a885c86f28203a9b0e49d4/Muse-Glimmer-1.5-30B-Uncensored-Q4_K_M.gguf";
      # Meta's projector and drafter work with these weights.
      mmproj-url = "${metaRepo}/mmproj-Muse-Glimmer-1.5-30B-INT4.gguf";
      alias = "Muse-Glimmer-1.5";
      # llama.cpp caps images at 1024 tokens by default; the model takes up to 4096.
      image-max-tokens = 4096;

      n-gpu-layers = 99;
      # Layer split: with the tensor split the DFlash drafter crashes on load.
      # Otherwise the iGPU gets a share of the layers.
      device = "ROCm0,ROCm1";
      # Shared by all slots; at 256K, four long chats overflowed it.
      ctx-size = 524288;
      # Home Assistant pins itself to slot 1 (llamacpp_id_slot, set in HA).
      parallel = 4;
      kv-unified = "";
      flash-attn = "on";
      # The 8 GiB default holds one long-chat snapshot, so every turn re-prefilled.
      cache-ram = 24576;
      cache-disk = "/var/cache/llama-cpp/prompts";
      cache-disk-max-size = 65536;
      # For requests without max_tokens; a repetition loop once ran to 186K tokens.
      n-predict = 32768;
      model-draft = "${drafter}";
      spec-type = "draft-dflash";
      spec-draft-n-max = 15;
      # Cuts each draft where the drafter is unsure; full-length drafts mostly fail at long context.
      spec-draft-p-min = 0.5;
      n-gpu-layers-draft = 99;
      jinja = "";

      # The GGUF sets temp, top-k and top-p but not min-p, whose llama.cpp default is 0.05.
      min-p = 0.0;
    };
  };

  # The model is downloaded on first start.
  systemd.services.llama-cpp = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    # llama-server doesn't create the disk cache directory.
    serviceConfig.CacheDirectory = lib.mkForce [
      "llama-cpp"
      "llama-cpp/prompts"
    ];
  };
}
