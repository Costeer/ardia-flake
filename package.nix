{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  runtimeShell,
  bash,
  coreutils,
  gnugrep,
  util-linux,
  xdg-utils,

  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gtk3,
  gtk4,
  libdrm,
  libgbm,
  libGL,
  libkrb5,
  libnotify,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxshmfence,
  libxtst,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  speechd-minimal,
  systemd,
  vulkan-loader,
  wayland,
}:

let
  sources = lib.importJSON ./sources.json;

  # Linked by the binaries or loaded with dlopen at run time.
  libraries = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    fontconfig
    freetype
    gdk-pixbuf
    glib
    gtk3
    gtk4
    libdrm
    libgbm
    libGL
    libkrb5
    libnotify
    libpulseaudio
    libsecret
    libva
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxrender
    libxscrnsaver
    libxshmfence
    libxtst
    nspr
    nss
    pango
    pciutils
    pipewire
    speechd-minimal
    stdenv.cc.cc
    systemd
    vulkan-loader
    wayland
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "ardia";
  inherit (sources) version;

  src = fetchurl {
    url = "https://github.com/ardia-browser/ardia/releases/download/v${finalAttrs.version}/Ardia-${finalAttrs.version}-linux-x64.tar.xz";
    inherit (sources) hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
  ];

  buildInputs = [ bash ] ++ libraries;

  dontConfigure = true;
  dontBuild = true;
  # The CLI is a Bun executable with its program appended; stripping drops it.
  dontStrip = true;
  dontWrapGApps = true;

  # dlopen searches the runpath of the calling library, so every ELF file needs
  # the full list. This avoids LD_LIBRARY_PATH, which would leak into every
  # program the browser starts and hide the bundled libwayland-client that
  # Chromium and the app must share.
  appendRunpaths = [ (lib.makeLibraryPath libraries) ];

  # Optional theme integration. The browser skips the shims that don't load.
  autoPatchelfIgnoreMissingDeps = [
    "libQt5*.so.5"
    "libQt6*.so.6"
  ];

  installPhase = ''
    runHook preInstall

    runtime=$out/lib/ardia
    mkdir -p $out/lib $out/share
    cp -r lib/ardia $runtime
    cp -r share/applications share/icons share/polkit-1 $out/share

    # nixpkgs' loader also finds the drivers in /run/opengl-driver.
    ln -sf ${lib.getLib vulkan-loader}/lib/libvulkan.so.1 $runtime/libvulkan.so.1

    # A setuid helper cannot live in the store. Chromium uses user namespaces.
    rm $runtime/chrome-sandbox

    # Ardia asks this helper how it was installed. "managed" turns off the
    # built-in updater and tells the user to update through the package manager.
    cat > $runtime/ardia-update <<'SCRIPT'
    #!${runtimeShell}
    if [ "''${1:-}" = kind ]; then
      echo managed
    else
      echo "failed kind"
      exit 1
    fi
    SCRIPT
    chmod +x $runtime/ardia-update
    rm $runtime/ardia-update-verify $runtime/linux-update.pem

    # Keep the reauthentication action and drop the one for the updater.
    sed -i '/<action id="dev.ardia.linux.update">/,/<\/action>/d' \
      $out/share/polkit-1/actions/dev.ardia.linux.policy
    grep -q dev.ardia.linux.reauthenticate $out/share/polkit-1/actions/dev.ardia.linux.policy

    # The archive also carries the matching CLI, which Ardia would otherwise
    # install into the home directory. This is the layout it expects there.
    cli=$out/lib/ardia-cli
    mkdir -p $cli/${finalAttrs.version}
    tar -xzf $runtime/cli/ardia-cli-${finalAttrs.version}-linux-x64.tar.gz \
      -C $cli/${finalAttrs.version} --strip-components=1
    ln -s ${finalAttrs.version} $cli/current
    rm -r $runtime/cli

    runHook postInstall
  '';

  # ardia-launch hands CLI commands such as "ardia tabs" to ARDIA_CLI_HOME and
  # starts the browser for everything else.
  preFixup = ''
    makeWrapper $out/lib/ardia/ardia-launch $out/bin/ardia \
      "''${gappsWrapperArgs[@]}" \
      --set-default ARDIA_CLI_HOME $out/lib/ardia-cli \
      --suffix PATH : ${
        lib.makeBinPath [
          coreutils
          gnugrep
          util-linux
          xdg-utils
        ]
      }
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    export HOME=$TMPDIR
    # The CLI has its own version number, so only check that it starts.
    $out/lib/ardia-cli/current/bin/ardia --version
    [ "$($out/lib/ardia/ardia-update kind)" = managed ]

    runHook postInstallCheck
  '';

  meta = {
    description = "Chromium browser with a vertical sidebar, spaces and a command-line interface";
    homepage = "https://ardia.dev";
    changelog = "https://github.com/ardia-browser/ardia/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "ardia";
  };
})
