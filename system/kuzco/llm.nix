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

    # Hermes and Home Assistant on catalyst call this directly over the LAN;
    # there is no proxy in front of it.
    openFirewall = true;

    settings = {
      host = "0.0.0.0";
      port = llamaPort;
      metrics = true;

      # The dense 27B, not catalyst's Qwen3.6-35B-A3B MoE. This is the model
      # measured on crystal's 7900 XTX, and on the same task it made 12 distinct
      # tool calls and delivered an answer in 10m49s where the MoE model made 21
      # identical repeats and died twice. llama-server fetches it into
      # LLAMA_CACHE on first start, so there is no GGUF to copy by hand.
      #
      # Uncensored (abliterated) build: huihui-ai re-quantizes straight from
      # unsloth's own GGUF weights, so this file is the same base model and
      # the same dynamic quant family as unsloth/Qwen3.8-27B-GGUF, just with
      # refusals ablated. huihui-ai's card notes MTP and the vision tower are
      # left unmodified, so draft-mtp below still applies.
      #
      # Q4_K_XL, not Q6_K_XL: Q6_K_XL decoded at ~37 tok/s against IQ4_XS's
      # ~53 on kuzco, and published task benchmarks put Q4_K_XL level with
      # Q6 and bf16 while its KL divergence is about half of IQ4_XS's.
      hf-repo = "huihui-ai/Huihui-Qwen3.8-27B-abliterated-GGUF";
      hf-file = "Huihui-Qwen3.8-27B-abliterated-UD-Q4_K_XL.gguf";
      alias = "Qwen3.8-27B";

      n-gpu-layers = 99;
      # Both cards compute every layer together instead of taking turns:
      # measured ~+40% decode and ~-20% prompt reading against the layer
      # split. Only stable with the power cap below.
      split-mode = "tensor";
      # Otherwise the iGPU (ROCm2) joins the split and the allreduce falls
      # back to a slow host-staged path.
      device = "ROCm0,ROCm1";
      # The KV pool shared by all slots. Measured in tensor mode with Q4_K_XL:
      # each extra 128K costs 3.5 GiB per card (~57 KiB/token incl. the MTP
      # draft KV), and 384K peaked at 21.7 and 20.0 of 24.0 GiB with an image
      # in flight. At 256K, four 85K chats generating at once overflowed the
      # pool and every one of them failed with "Context size has been
      # exceeded" (as on 2026-12-03); at 384K all four completed. 448K, or
      # Q5_K_XL weights on top of 384K, would leave under 1 GiB on card1.
      ctx-size = 393216;
      # Each chat stays at the model's trained 256K window; /props reports
      # this, so Hermes keeps compacting at 0.75 of 256K.
      kv-unified-per-slot = 262144;
      # Four slots share one unified KV pool, so Hermes's main session, Home
      # Assistant and two subagents each keep their prefix resident; each
      # extra slot measured ~0.5 GiB of VRAM. Sharing a slot, a Hermes turn
      # evicts HA's cached prefix and the next Jarvis request pays a cold
      # re-prefill. llama.cpp routes by LCP prefix similarity, so workloads
      # self-segregate; the HA entry additionally pins itself to slot 1
      # (llamacpp_id_slot). That pin is on the HA side, not in this repo.
      #
      # Idle slots flush to cache-ram and restore from RAM instead of a full
      # re-prefill.
      parallel = 4;
      kv-unified = "";
      flash-attn = "on";
      # Prompt cache, in host RAM. Each ~60K-token conversation snapshot is
      # about 4.3 GB, and the 8192 MiB default holds exactly one, so every
      # turn evicted the last and reprocessed the whole prompt: ~80 s at
      # ~730 tok/s, against a logged prefix similarity of 0.977. 24 GiB holds
      # five such snapshots; during a 368K-token stress run the host kept
      # 10.6 GiB available, and the swapfile covers spikes.
      cache-ram = 24576;
      # q4_0 K degrades long-context recall on Qwen. Mixed q8_0 K / q4_0 V has
      # no flash-attn kernel in the default build (GGML_CUDA_FA_QUANTS).
      cache-type-k = "q8_0";
      cache-type-v = "q8_0";
      # The MTP draft has its own KV cache, which defaults to f16.
      cache-type-k-draft = "q8_0";
      cache-type-v-draft = "q8_0";
      # Default output cap for requests without max_tokens; a repetition
      # loop once generated 186K tokens over 70 minutes.
      n-predict = 32768;
      # Multi-token prediction. Measured on Q6_K_XL: ~0.5-0.9 draft
      # acceptance, 43-65 tok/s at <25K depth.
      spec-type = "draft-mtp";
      jinja = "";
      # Cap thinking so a squeezed context can't eat the whole output budget.
      # 2026-09-21: an 88,750-token prompt left ~9.5K tokens for output and
      # the model spent it all reasoning, so the turn ended with no visible
      # answer and OpenClaw surfaced "Agent couldn't generate a response"
      # after two reasoning-only retries. At 4096 the model must stop
      # thinking and answer, leaving ~5K for the reply even at the
      # worst-case prompt depth.
      reasoning-budget = 4096;

      temp = 0.6;
      top-k = 20;
      top-p = 0.95;
      presence-penalty = 0.0;
    };
  };

  # The model is fetched over the network on first start, and network.target
  # alone does not mean the link is actually up.
  systemd.services.llama-cpp = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };
}
