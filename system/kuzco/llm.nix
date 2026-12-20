{
  pkgs,
  ...
}:
let
  llamaPort = 8041;
in
{
  services.llama-cpp = {
    enable = true;
    package = pkgs.pkgsRocm.llama-cpp;

    openFirewall = true;

    settings = {
      host = "0.0.0.0";
      port = llamaPort;
      metrics = true;

      hf-repo = "OS-Software/Swift-Qwen4-35B-A3B-Uncensored-Heretic-GGUF";
      hf-file = "Swift-Qwen4-35B-A3B-Uncensored-Heretic-UD-Q4_K_XL-00001-of-00002.gguf";
      alias = "Qwen4-35B-A3B";

      # The n-gram table needs no VRAM; lazy mode reads its rows on demand.
      override-tensor = "per_layer_token_embd=CPU";
      load-mode = "mmap";
      lazy-mode = "on";

      n-gpu-layers = 99;
      split-mode = "tensor";
      # Otherwise the iGPU joins the tensor split.
      device = "ROCm0,ROCm1";
      # Shared by all slots; at 256K, four long chats overflowed it.
      ctx-size = 524288;
      # On the GPU the vision encoder sits on ROCm0 alone, which then fills up first.
      no-mmproj-offload = "";
      kv-unified-per-slot = 262144;
      # Home Assistant pins itself to slot 1 (llamacpp_id_slot, set in HA).
      parallel = 4;
      kv-unified = "";
      flash-attn = "on";
      # The 8 GiB default holds one long-chat snapshot, so every turn re-prefilled.
      cache-ram = 24576;
      # q4_0 K hurts long-context recall; mixed q8_0/q4_0 has no flash-attn kernel.
      cache-type-k = "q8_0";
      cache-type-v = "q8_0";
      cache-type-k-draft = "q8_0";
      cache-type-v-draft = "q8_0";
      # For requests without max_tokens; a repetition loop once ran to 186K tokens.
      n-predict = 32768;
      spec-type = "draft-mtp";
      jinja = "";
      # Keeps thinking from using up the output budget when the context is nearly full.
      reasoning-budget = 16384;

      # The GGUF sets temp, top-k and top-p but not min-p, whose llama.cpp default is 0.05.
      # Clients must leave thinking on, or tool calls get skipped.
      min-p = 0.0;
    };
  };

  # The model is downloaded on first start.
  systemd.services.llama-cpp = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };
}
