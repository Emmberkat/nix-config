# gmkit (johnlindquist/gmkit): Google Messages web-protocol client —
# gmcli (pairing, sync, MCP server) plus the gmtui Rust client.
# gmtui is a separate Cargo crate; package it only if needed.
{
  lib,
  buildGoModule,
  src,
  version,
}:
buildGoModule {
  pname = "gmkit";
  inherit version src;

  modRoot = ".";
  subPackages = [ "cmd/gmcli" ];
  # Upstream's libgm can't pair any more (Google now wants a BotGuard token);
  # drop once gmkit moves past mautrix-gmessages v0.6.4.
  patches = [ ./gmkit-libgm-v0.2612.patch ];
  ldflags = [
    "-X=github.com/johnlindquist/gmkit/internal/cmd.Version=${version}"
  ];

  vendorHash = "sha256-uSaIdePdRfWF3Ihq2+3PWZsQa7NaGvPiTA0SdKkQZVY=";

  meta = {
    description = "Google Messages for your terminal and AI agents (RCS/SMS/MMS via the web protocol)";
    homepage = "https://github.com/johnlindquist/gmkit";
    license = lib.licenses.agpl3Only;
    mainProgram = "gmcli";
  };
}
