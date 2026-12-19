# Built from upstream's uv.lock: nixpkgs can't satisfy its pins (mcp>=2.1,
# pymupdf==1.28.2, starlette<1, pythonvcard4).
{
  lib,
  pkgs,
  src,
  pyproject-nix,
  uv2nix,
  pyproject-build-systems,
}:
let
  inherit (pkgs) python3;

  workspace = uv2nix.lib.workspace.loadWorkspace { workspaceRoot = src; };

  # Prebuilt manylinux wheels expect libstdc++ and zlib from the FHS.
  patchWheels =
    _final: prev:
    lib.mapAttrs (
      _: drv:
      if drv ? overrideAttrs && lib.hasSuffix ".whl" (toString (drv.src or "")) then
        drv.overrideAttrs (old: {
          nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.autoPatchelfHook ];
          buildInputs = (old.buildInputs or [ ]) ++ [
            pkgs.stdenv.cc.cc.lib
            pkgs.zlib
          ];
          # Optional GPU/accelerator libs some wheels probe for at runtime.
          autoPatchelfIgnoreMissingDeps = true;
        })
      else
        drv
    ) prev;

  # urllib3-future (via caldav) overwrites urllib3's files; Nix refuses the
  # collision, so keep only urllib3's metadata, as a uvx install ends up.
  urllib3Future = _final: prev: {
    urllib3 = prev.urllib3.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        rm -r $out/${python3.sitePackages}/urllib3
      '';
    });
  };

  pythonSet = (pkgs.callPackage pyproject-nix.build.packages { python = python3; }).overrideScope (
    lib.composeManyExtensions [
      pyproject-build-systems.overlays.wheel
      (workspace.mkPyprojectOverlay { sourcePreference = "wheel"; })
      patchWheels
      urllib3Future
    ]
  );

  venv = pythonSet.mkVirtualEnv "nextcloud-mcp-server-env" workspace.deps.default;
in
pkgs.runCommand "nextcloud-mcp-server-${pythonSet.nextcloud-mcp-server.version}"
  {
    meta = {
      description = "MCP server for Nextcloud (notes, calendar, contacts, files, deck, ...)";
      homepage = "https://github.com/cbcoutinho/nextcloud-mcp-server";
      license = lib.licenses.agpl3Only;
      mainProgram = "nextcloud-mcp-server";
    };
  }
  ''
    mkdir -p $out/bin
    ln -s ${venv}/bin/nextcloud-mcp-server $out/bin/nextcloud-mcp-server
  ''
