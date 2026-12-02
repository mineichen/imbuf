# NOTE for agents: you are inside `nix run .#isolated`, so the environment is built from the flake.nix.
# Edits to this file are NOT visible until the sandbox is restarted externally, you are expected not be able to run "nix run .#isolated" yourself
{
  description = "Deterministic Rust";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    fenix.url = "github:nix-community/fenix";
    devtools.url = "github:mineichen/nix-devtools";
  };

  outputs = inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
      perSystem = { system, ... }:
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfreePredicate = pkg: builtins.elem (inputs.nixpkgs.lib.getName pkg) [ "claude-code" ];
          };
          lib = pkgs.lib;
          fenix = inputs.fenix.packages.${system};

          # Latest stable for `nix develop` and `nix run .#isolated` (e.g. a current rust-analyzer)
          rust = fenix.stable.toolchain;
          # Pinned to the MSRV (`rust-version` in Cargo.toml), used by `nix run .#test`, also when
          # called from `nix develop` or `nix run .#isolated`. Update both together.
          rustMsrvChannel = {
            channel = "1.89.0";
            sha256 = "sha256-+9FmLhAOezBZCOziO0Qct1NOrfpjNsXxc/8I0c7BdKE=";
          };
          rustMsrv = fenix.combine [
            (fenix.toolchainOf rustMsrvChannel).toolchain
            # For the browser tests of imbuf-websys
            (fenix.targets.wasm32-unknown-unknown.toolchainOf rustMsrvChannel).rust-std
          ];
          rustNightlyWithMiri = fenix.latest.withComponents [ "rustc" "cargo" "miri" ];

          # Everything needed to build the workspace, besides the Rust toolchain
          buildTools = [
            pkgs.stdenv.cc
            pkgs.llvmPackages.libclang
            pkgs.cmake
            pkgs.opencv
            pkgs.pkg-config
            pkgs.git
            pkgs.coreutils
          ];
          # Runs the imbuf-websys tests in a headless Firefox. Firefox and geckodriver are only
          # packaged for Linux in nixpkgs
          wasmTestTools = lib.optionals pkgs.stdenv.hostPlatform.isLinux [
            pkgs.wasm-pack
            pkgs.firefox
            pkgs.geckodriver
          ];

          # Links the native binaries with the rpath of these libraries, so no LD_LIBRARY_PATH is
          # needed. Not with RUSTFLAGS: cargo doesn't apply them to build scripts and proc-macros
          # with --target (e.g. wasm32), so the wasm build would replace the native ones in target/.
          rpathLinker = pkgs.writeShellScript "cc-with-rpath" ''
            exec ${pkgs.stdenv.cc}/bin/cc ${lib.concatMapStringsSep " " (pkg: "-Wl,-rpath,${pkg}/lib") [
              pkgs.llvmPackages.libclang.lib
              pkgs.opencv
              pkgs.stdenv.cc.cc.lib
              pkgs.openssl.out
            ]} "$@"
          '';

          # The build environment of `nix develop`, `nix run .#isolated` and `nix run .#test`.
          # All of them build in target/, so they must not differ in a variable tracked by a build
          # script. Otherwise switching between them reruns e.g. opencv's for minutes, which
          # tracks CC, CXX, AR, PKG_CONFIG_PATH, SOURCE_DATE_EPOCH, ...
          # Toolchains of different versions (e.g. stable and MSRV) don't invalidate each other.
          devEnv = {
            "CARGO_TARGET_${pkgs.stdenv.hostPlatform.rust.cargoEnvVarTarget}_LINKER" = "${rpathLinker}";
            # Don't let the host's libraries shadow the rpath
            LD_LIBRARY_PATH = "";
            LIBCLANG_PATH = "${pkgs.llvmPackages.libclang.lib}/lib";
            # The unwrapped libclang used by the opencv binding generator doesn't know
            # the include paths of the nix toolchain ('type_traits' file not found).
            OPENCV_CLANG_ARGS = lib.concatStringsSep " " (
              let
                gcc = pkgs.stdenv.cc.cc;
                cxxInclude = "${gcc}/include/c++/${gcc.version}";
                clangMajor = lib.versions.major pkgs.llvmPackages.libclang.version;
              in
              lib.optionals pkgs.stdenv.cc.isGNU [
                "-isystem ${cxxInclude}"
                "-isystem ${cxxInclude}/${pkgs.stdenv.hostPlatform.config}"
              ]
              ++ [
                "-isystem ${pkgs.llvmPackages.libclang.lib}/lib/clang/${clangMajor}/include"
              ]
              ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
                "-idirafter ${pkgs.stdenv.cc.libc.dev}/include"
              ]
            );
            PKG_CONFIG_PATH = lib.makeSearchPath "lib/pkgconfig" [
              pkgs.glib.dev
              pkgs.opencv
            ];
            # `nix develop` always exports it (with this default), so the others need it as well
            SOURCE_DATE_EPOCH = "315532800";
          };
          # Cargo hashes the absolute path of the dependencies' sources (e.g. of opencv) into
          # its fingerprints. So CARGO_HOME must have the same path on the host and in
          # `nix run .#isolated`, whose HOME is an empty tmpfs. The workspace has the same path in both.
          setCargoHome = ''
            export CARGO_HOME="$(git rev-parse --show-toplevel)/target/cargo-home"
          '';
          greet = ''
            echo "Deterministic dev shell: $(rustc --version), $(cargo --version)"
          '';

          # The whole test suite with the MSRV toolchain. Arguments are passed to `cargo test`.
          # Runs with exactly devEnv, so it builds the same on the host (e.g. in `nix develop`)
          # and in `nix run .#isolated`. Only variables that don't affect the build are passed on.
          testScript = pkgs.writeShellScript "test" ''
            set -euo pipefail
            pass=()
            for var in HOME TERM SSL_CERT_FILE RUST_BACKTRACE CARGO_LOG; do
              if [ -n "''${!var-}" ]; then pass+=("$var=''${!var}"); fi
            done
            exec ${pkgs.coreutils}/bin/env -i "''${pass[@]}" \
              ${lib.escapeShellArgs (lib.mapAttrsToList (name: value: "${name}=${value}") devEnv)} \
              PATH=${lib.makeBinPath ([ rustMsrv ] ++ buildTools ++ wasmTestTools)} \
              ${testInDevEnv} "$@"
          '';
          testInDevEnv = pkgs.writeShellScript "test-in-dev-env" ''
            set -euo pipefail
            cd "$(git rev-parse --show-toplevel)"
            ${setCargoHome}
            rustc --version
            cargo test --workspace --all-features "$@"
            ${if pkgs.stdenv.hostPlatform.isLinux then ''
              # wasm-pack downloads the wasm-bindgen test runner matching Cargo.lock on first use
              wasm-pack test --headless --firefox --geckodriver "${pkgs.geckodriver}/bin/geckodriver" imbuf-websys
            '' else ''
              echo "Skipping the browser tests of imbuf-websys (Firefox is only packaged for Linux)"
            ''}
          '';

          # Miri cannot execute the OpenCV FFI calls of imbuf-opencv, so it only
          # covers the pure Rust imbuf crate.
          miriScript = pkgs.writeShellScript "miri" ''
            export PATH="${rustNightlyWithMiri}/bin:${pkgs.stdenv.cc}/bin:${pkgs.openssl.out}/bin:$PATH"
            export LD_LIBRARY_PATH="${lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib pkgs.openssl.out ]}"
            exec ${rustNightlyWithMiri}/bin/cargo miri test -p imbuf-image -p imbuf
          '';
          coverageScript = inputs.devtools.lib.cargoTarpaulin {
            inherit pkgs rust;
            path = buildTools;
            env = devEnv;
          };

          # Slides in docs/slides, with the Typst packages and fonts from nixpkgs, so no download is needed
          slidesFonts = pkgs.ibm-plex;
          slidesTypst = pkgs.typst.passthru.wrapper {
            packages = ps: [ ps.touying_0_8_0 ps.fletcher_0_5_8 ];
            fonts = [ slidesFonts ];
          };
          slidesTools = [ slidesTypst pkgs.touying pkgs.coreutils pkgs.gnused pkgs.git ];
          # Writes target/slides/{imbuf.pdf, imbuf.pdfpc, index.html}. The HTML export (touying-exporter)
          # compiles with typst-py, which finds the packages of slidesTypst in $XDG_DATA_HOME/typst/packages
          slidesScript = pkgs.writeShellScript "slides" ''
            set -euo pipefail
            export PATH=${lib.makeBinPath slidesTools}
            cd "$(git rev-parse --show-toplevel)"
            out=target/slides
            mkdir -p "$out"
            typst compile --root . docs/slides/imbuf.typ "$out/imbuf.pdf"
            typst eval --root . --in docs/slides/imbuf.typ "query(<pdfpc-file>).first().value" > "$out/imbuf.pdfpc"
            XDG_DATA_HOME=${slidesTypst}/lib touying compile --root . --format html \
              --font-paths ${slidesFonts} --output "$out/index.html" docs/slides/imbuf.typ
            sed -i 's|<title>Touying</title>|<title>imbuf</title>|' "$out/index.html"
            echo "Slides written to $out"
          '';
          # Presenter console with speaker notes, next slide and timer
          presentScript = pkgs.writeShellScript "present" ''
            set -euo pipefail
            cd "$(${pkgs.git}/bin/git rev-parse --show-toplevel)"
            if [ ! -e target/slides/imbuf.pdf ]; then ${slidesScript}; fi
            exec ${lib.getExe pkgs.pdfpc} target/slides/imbuf.pdf "$@"
          '';

          isolated = inputs.devtools.lib.isolated {
            inherit pkgs inputs;
            name = "imbuf-isolated-dev";
            packages = [ rust ] ++ buildTools ++ [
              pkgs.curl
              pkgs.findutils
              pkgs.diffutils
              pkgs.gnugrep
              pkgs.gnused
              pkgs.gawk
              pkgs.gnutar
              pkgs.gzip
              pkgs.which
              pkgs.less
              pkgs.procps
              pkgs.ripgrep
              pkgs.opencode
              slidesTypst
            ];
            claude.pluginDirs = [
              (inputs.devtools.lib.claudeRustAnalyzer {
                inherit pkgs;
                # The one of the development toolchain
                rust-analyzer = rust;
              })
            ];
            env = devEnv;
            # `nix run .#test`, `.#miri` and `.#coverage` without downloading the toolchains
            extraStorePaths = [ testScript miriScript coverageScript slidesScript ];
            shellHook = greet + setCargoHome;
          };
        in
        {
          devShells.default = pkgs.mkShellNoCC {
            # Combined into one package, as the setup hooks of the packages themselves would export
            # CC, CXX, AR, PKG_CONFIG, ... which differ from `nix run .#isolated` (see devEnv)
            packages = [
              (pkgs.buildEnv {
                name = "imbuf-dev-tools";
                paths = [ rust pkgs.bashInteractive slidesTypst pkgs.tinymist ] ++ buildTools;
                pathsToLink = [ "/bin" ];
              })
            ];
            env = devEnv;
            shellHook = greet + setCargoHome;
          };

          apps.test = {
            type = "app";
            program = toString testScript;
          };

          apps.miri = {
            type = "app";
            program = toString miriScript;
          };

          apps.coverage = {
            type = "app";
            program = toString coverageScript;
          };

          # Builds the slides of docs/slides into target/slides (PDF, pdfpc notes and HTML)
          apps.slides = {
            type = "app";
            program = toString slidesScript;
          };

          # Presents target/slides/imbuf.pdf with pdfpc (builds it first, if missing)
          apps.present = {
            type = "app";
            program = toString presentScript;
          };

          # nix run .#isolated [dir], see isolated.nix of nix-devtools
          apps.isolated = {
            type = "app";
            program = lib.getExe isolated;
          };
        };
    };
}
