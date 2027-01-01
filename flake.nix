{
  description = "tezcatl - headless web rendering CLI powered by native macOS WebKit";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    # tezcatl links Foundation / WebKit / AppKit / CoreGraphics, so it is
    # macOS-only. Apple silicon only: nixpkgs-unstable dropped x86_64-darwin.
    flake-utils.lib.eachSystem [ "aarch64-darwin" ] (system:
      let
        pkgs = import nixpkgs { inherit system; };

        # zig links `-lobjc` and `-framework {Foundation,WebKit,AppKit,
        # CoreGraphics}`. In the Nix sandbox it can't run `xcrun` to find the
        # SDK, so we feed it one explicitly. build.zig already exposes the right
        # hook -- a `-Dmacos-sdk=<path>` option that calls addLibraryPath +
        # addFrameworkPath -- but only on its cross-compile path (`!is_native`).
        # So we build as a same-arch "cross" target (`-Dtarget=<arch>-macos`)
        # and point it at the nixpkgs apple-sdk sysroot.
        sdk = pkgs.apple-sdk.sdkroot;
        zigArch = if system == "aarch64-darwin" then "aarch64" else "x86_64";

        tezcatl = pkgs.stdenv.mkDerivation (finalAttrs: {
          pname = "tezcatl";
          version = "0.3.0";

          src = pkgs.fetchFromGitHub {
            owner = "georgemandis";
            repo = "tezcatl";
            tag = "v${finalAttrs.version}";
            hash = "sha256-dEAErCKDoDdqofZMlr+c2zjpXncKBi+mwchO8eOLL7M=";
          };

          # zig 0.16.0 is the nixpkgs default and matches the project's
          # minimum_zig_version. zig.hook wires up the build/install phases and
          # the offline global cache for us.
          nativeBuildInputs = [ pkgs.zig.hook ];

          # build.zig.zon declares no package dependencies, so the build is
          # fully offline -- nothing to vendor or hash.
          zigBuildFlags = [
            "-Doptimize=ReleaseFast"
            "-Dtarget=${zigArch}-macos"
            "-Dmacos-sdk=${sdk}"
          ];

          meta = {
            description = "Headless web rendering CLI powered by native macOS WebKit";
            homepage = "https://github.com/georgemandis/tezcatl";
            license = pkgs.lib.licenses.mit;
            mainProgram = "tezcatl";
            platforms = pkgs.lib.platforms.darwin;
          };
        });
      in
      {
        packages.default = tezcatl;
        packages.tezcatl = tezcatl;

        apps.default = {
          type = "app";
          program = "${tezcatl}/bin/tezcatl";
        };
      });
}
