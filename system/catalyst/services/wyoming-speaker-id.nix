{
  config,
  pkgs,
  ...
}:

let
  version = "0.4.0";
  src = pkgs.fetchFromGitHub {
    owner = "witold-gren";
    repo = "home-assistant-assist-speaker-id";
    tag = "v${version}";
    hash = "sha256-qh0UNMup+rVSsFsHm5JX7vwTSnHak0dZQ68aoEczo74=";
  };
  # 3D-Speaker CAM++ zh_en "advanced" (192-dim): the service's default model.
  # Fetched into the store so first boot needs no network.
  model = pkgs.fetchurl {
    url = "https://github.com/k2-fsa/sherpa-onnx/releases/download/speaker-recongition-models/3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx";
    hash = "sha256-U8qyC6jy6y9uLYnswY6I7zIiFpthtEGcvBNmZ0SkV0s=";
  };
  app = pkgs.python3.withPackages (ps: with ps; [
    wyoming
    sherpa-onnx
    numpy
    aiohttp
  ]);
in
{
  age.secrets."wyoming-speaker-id/api-token".file = ../secrets/wyoming-speaker-id/api-token.age;

  # Wyoming proxy in front of faster-whisper that adds speaker recognition to
  # the transcription result (Assist Speaker ID). The voiceprint is computed
  # in parallel with transcription, so the pipeline does not get slower. The
  # speaker_id custom component (homeassistant.nix) reads the speaker from the
  # result and passes it to the conversation agent.
  systemd.services.wyoming-speaker-id = {
    description = "Wyoming speaker-recognition proxy (Assist Speaker ID)";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" "wyoming-faster-whisper-hass.service" ];
    wants = [ "network-online.target" "wyoming-faster-whisper-hass.service" ];
    serviceConfig = {
      Type = "simple";
      DynamicUser = true;
      User = "wyoming-speaker-id";
      StateDirectory = "wyoming-speaker-id";
      EnvironmentFile = config.age.secrets."wyoming-speaker-id/api-token".path;
      Environment = [
        "SPEAKER_ID_URI=tcp://127.0.0.1:10350"
        "SPEAKER_ID_UPSTREAM=tcp://127.0.0.1:10300"
        "SPEAKER_ID_DATA=/var/lib/wyoming-speaker-id"
        "SPEAKER_ID_MODEL=${model}"
        "SPEAKER_ID_THREADS=2"
        "PYTHONPATH=${src}/speaker_id"
      ];
      ExecStart = "${app}/bin/python -m wyoming_speaker_id";
      Restart = "on-failure";
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
    };
  };
}
