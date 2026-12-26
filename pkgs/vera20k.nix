{ appimageTools, fetchurl, lndir, lib, ... }:

appimageTools.wrapType2 (finalAttrs: {
  pname = "vera20k";
  version = "0.5.2";

  src = fetchurl {
    url = "https://github.com/YuriPlanet/vera20k/releases/download/v${finalAttrs.version}/vera20k-${finalAttrs.version}-linux-x64.AppImage";
    sha256 = "sha256-kBeqJi91XVMdbYSgNXa8177H4SMYFXh6M6B+1JVNMQA=";
  };

  passthru = {
    inherit (finalAttrs) src;
  };

  # Upstream's AppImage links ALSA, Vulkan and libxkbcommon directly.
  extraPkgs = pkgs: [
    pkgs.alsa-lib
    pkgs.libxkbcommon
    pkgs.vulkan-loader
  ];

  extraInstallCommands = ''
    mkdir -p $out/share/icons
    "${lndir}/bin/lndir" -silent "${finalAttrs.contents}/usr/share" "$out/share"
    ln -s ${finalAttrs.contents}/vera20k.png $out/share/icons/vera20k.png
    mkdir $out/share/applications
    cp ${finalAttrs.contents}/vera20k.desktop $out/share/applications/
  '';

  meta = {
    description = "Red Alert 2: Yuri's Revenge reimplemented in Rust";
    homepage = "https://github.com/YuriPlanet/vera20k";
    license = lib.licenses.gpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "vera20k";
  };
})
