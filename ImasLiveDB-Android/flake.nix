{
  description = "ImasLiveDB Android devShell";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixpkgs-unstable";
    systems.url = "github:nix-systems/default";
    flake-parts.url = "github:hercules-ci/flake-parts";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, ... }@inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      perSystem =
        { system, ... }:
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [ inputs.rust-overlay.overlays.default ];
          };

          # 共有コア (imas-core) の .so と Kotlin バインディング (uniffi) を作る Rust。
          # どちらも git 管理外なので、fresh clone では一度 imas-core/build.sh --android-only が要る。
          # CI (android-guard) は rustup の stable なので、ここも stable に揃える。
          rustToolchain = pkgs.rust-bin.stable.latest.default.override {
            targets = [
              "aarch64-linux-android"
              "x86_64-linux-android"
            ];
          };

          # app/build.gradle.kts の ndkVersion と揃える。共有コア (imas-core) の .so を作るのに要る
          ndkVersion = "27.2.12479018";

          # Android SDK composition (SDK 36, build-tools 35.0.0, NDK, + emulator + system image)
          androidSdk = (pkgs.androidenv.override { licenseAccepted = true; }).composeAndroidPackages {
            platformVersions = [ "36" ];                  # gradle/libs.versions.toml の compileSdk / targetSdk と揃える
            buildToolsVersions = [ "35.0.0" ];
            includeEmulator = true;
            includeSystemImages = true;
            abiVersions = [ "x86_64" ];
            includeNDK = true;
            ndkVersions = [ ndkVersion ];
          };
        in
        {
          devShells.default = pkgs.mkShell {
            packages = [
              pkgs.jdk21                                         # gradle/gradle-daemon-jvm.properties と CI (setup-java) に揃える
              androidSdk.androidsdk
              pkgs.kotlin-language-server
              pkgs.sqlite                                        # generateSeedDb (app/build.gradle.kts) が sqlite3 コマンドを呼ぶ
              # imas-core/build.sh --android-only が使う
              rustToolchain
              pkgs.cargo-ndk
            ];

            CLOUDKIT_API_TOKEN = "";

            shellHook = ''
              export ANDROID_HOME=${androidSdk.androidsdk}/libexec/android-sdk
              export ANDROID_SDK_ROOT=${androidSdk.androidsdk}/libexec/android-sdk
              export ANDROID_NDK_HOME=$ANDROID_HOME/ndk/${ndkVersion}
              export JAVA_HOME=${pkgs.jdk21}
              export GRADLE_USER_HOME=$(pwd)/.gradle
              echo "🍀 Android devShell activated"
              echo "   ANDROID_HOME=$ANDROID_HOME"
              echo "   ANDROID_NDK_HOME=$ANDROID_NDK_HOME"
              echo "   JAVA_HOME=$JAVA_HOME"
            '';
          };
        };
    };
}
