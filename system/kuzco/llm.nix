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

      # Qwen4-35B-A3B MoE. Stock Qwen4 measured against the dense Qwen3.8-27B
      # on this box: prompt reading is ~1.9x faster (1.8-2.1K tok/s on 24K
      # agent prompts), decode is about even, and with thinking on it made
      # every HA tool call, faking none. llama-server fetches both shards and
      # the mmproj into LLAMA_CACHE on first start.
      #
      # This build is UkisAI's Swift fine-tune (trained to spend fewer
      # thinking tokens), uncensored with Heretic: its card reports 3/208
      # refusals and MMLU within 0.25 pt, with the routed experts and the MTP
      # layer untouched. Unlike AtomicChat's uncensored Qwen4, it carries
      # Qwen's updated (Dec 7) MTP layer, whose 2nd and 3rd drafts are
      # accepted far more often.
      #
      # UD-Q4_K_XL: the same layout and size (23.0 GiB on the GPUs) as
      # unsloth's UD-Q4_K_XL that the pool sizes below were measured with.
      # Shard 2 is the 10.7 GiB n-gram table, which stays in host RAM.
      hf-repo = "OS-Software/Swift-Qwen4-35B-A3B-Uncensored-Heretic-GGUF";
      hf-file = "Swift-Qwen4-35B-A3B-Uncensored-Heretic-UD-Q4_K_XL-00001-of-00002.gguf";
      alias = "Qwen4-35B-A3B";

      # The n-gram table is looked up a few rows per token, so it doesn't need
      # VRAM; lazy mode reads those rows from the mmapped file on demand.
      override-tensor = "per_layer_token_embd=CPU";
      load-mode = "mmap";
      lazy-mode = "on";

      n-gpu-layers = 99;
      # Both cards compute every layer together instead of taking turns:
      # measured ~+40% decode and ~-20% prompt reading against the layer
      # split. Only stable with the power cap below.
      split-mode = "tensor";
      # Otherwise the iGPU (ROCm2) joins the split and the allreduce falls
      # back to a slow host-staged path.
      device = "ROCm0,ROCm1";
      # The KV pool shared by all slots. With Qwen4 Q4 weights in tensor mode,
      # 384K peaked at 21.5 and 19.8 of 24.0 GiB with an image in flight; each
      # extra 128K costs ~1.7 GiB per card. At 256K, four 85K chats generating
      # at once overflowed the pool and every one of them failed with "Context
      # size has been exceeded" (as on 2026-12-03, with the 27B).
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
      # Multi-token prediction from the MTP layer in the GGUF. With Qwen's
      # original MTP layer kuzco measured only ~0.35-0.65 acceptance; the
      # updated layer in this build drafts tokens 2 and 3 far better.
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

      # Qwen4's thinking-mode preset. Clients must leave thinking on (the
      # model's default effort is high; "low" is fine for Home Assistant):
      # with thinking off it sometimes answered "Done" without calling the
      # tool, and on the 27B's temp 0.6 it failed more HA commands.
      temp = 1.0;
      top-k = 20;
      top-p = 0.95;
      min-p = 0.0;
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
