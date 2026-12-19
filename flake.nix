{
  description = "ImasLiveDB development environment";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    systems.url = "github:nix-systems/default";
    swift-overlay.url = "github:Comamoca/swift-overlay";
    crane.url = "github:ipetkov/crane";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, ... }@inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      # swift-overlay の対応システムに合わせる (x86_64-darwin は overlay が廃止)
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      perSystem =
        { system, ... }:
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            overlays = [ inputs.rust-overlay.overlays.default ];
            # Terraform (infra/) は BSL ライセンスで nixpkgs では unfree 扱い。terraform だけを許可する。
            config.allowUnfreePredicate = pkg: builtins.elem (inputs.nixpkgs.lib.getName pkg) [ "terraform" ];
          };

          # imas-core / imas-text-fold / web/wasm/* 用の Rust。CI (core-guard / android-guard /
          # web-deploy) は rustup の stable を使うので、ここも stable に揃える。
          # targets は CI が `rustup target add` しているものと同じ:
          #   wasm32 … web/wasm/*、Android … build.sh --android-only (cargo-ndk)、iOS … build.sh (macOS のみ)
          rustToolchain = pkgs.rust-bin.stable.latest.default.override {
            extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
            targets = [
              "wasm32-unknown-unknown"
              "aarch64-linux-android"
              "x86_64-linux-android"
            ] ++ pkgs.lib.optionals pkgs.stdenv.isDarwin [
              "aarch64-apple-ios"
              "aarch64-apple-ios-sim"
            ];
          };

          # ---- crane: imas-core の Nix ビルド ----
          # 依存クレートだけを先に buildDepsOnly で 1 つの derivation にしておき (cargoArtifacts)、
          # imas-core 本体のビルドはそれを再利用する。Cargo.lock が変わらない限り依存は再ビルドされない。
          craneLib = (inputs.crane.mkLib pkgs).overrideToolchain (_: rustToolchain);

          # imas-core はリポジトリ内の別ディレクトリも読むので、必要なものだけをソースに入れる:
          #   imas-text-fold / imas-article … path 依存
          #   data/personas  … src/domain/personas.rs の include_str!
          #   imas-live-api・tools・imas-data-api の 1 ファイルずつ … テストの include_str!
          #     (checks の clippy は --all-targets でテストもコンパイルするので要る)
          # ここに無いファイルを触っても imas-core は再ビルドされない。
          coreSrc = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [
              ./imas-core/Cargo.toml
              ./imas-core/Cargo.lock
              ./imas-core/facets.json
              ./imas-core/src
              ./imas-core/tests
              ./imas-core/examples
              ./imas-text-fold/Cargo.toml
              ./imas-text-fold/src
              ./imas-article/Cargo.toml
              ./imas-article/src
              ./data/personas
              ./imas-live-api/src/routes/desk.ts
              ./imas-live-api/src/routes/minimum_version.ts
              ./tools/apply_data.py
              ./imas-data-api/schema.sql
            ];
          };

          coreCommonArgs = {
            pname = "imas-core";
            version = "0.1.0";
            src = coreSrc;
            # Cargo.toml はルートではなく imas-core/ にある
            cargoToml = ./imas-core/Cargo.toml;
            cargoLock = ./imas-core/Cargo.lock;
            postUnpack = ''
              cd $sourceRoot/imas-core
              sourceRoot=.
            '';
            strictDeps = true;
            # テストは db/master.sql や Android/iOS 側のファイルを読むので Nix の sandbox では回さない
            # (devShell で `cargo test` する)。
            doCheck = false;
          };

          # 依存クレートのビルド結果 (キャッシュ本体)。feature `agent` は依存を増やさないので共有できる。
          coreDeps = craneLib.buildDepsOnly coreCommonArgs;

          # ライブラリ本体 (lib/libimas_core.so と .a)。bin は required-features で外れるので --lib だけ。
          imas-core = craneLib.buildPackage (coreCommonArgs // {
            cargoArtifacts = coreDeps;
            cargoExtraArgs = "--locked --lib";
          });

          imas-mcp = craneLib.buildPackage (coreCommonArgs // {
            pname = "imas-mcp";
            cargoArtifacts = coreDeps;
            cargoExtraArgs = "--locked --features agent --bin imas-mcp";
            meta.mainProgram = "imas-mcp";
          });

          rustPkgs = [
            rustToolchain
          ] ++ (with pkgs; [
            cargo-ndk       # build.sh の Android ビルド
            wasm-pack       # imas-data-api・web の `npm run wasm`
            # wasm-pack が呼ぶ道具。無ければ wasm-pack が版の合うものをダウンロードするが、
            # 手元で直接呼ぶとき (wasm-bindgen の生成物を確かめる・wasm-opt で縮める) のために入れておく。
            wasm-bindgen-cli
            binaryen        # wasm-opt
          ]);

          # Cross-platform Swift ツール (Linux / macOS 両方で使える)
          # swift.bin.latest は swift-overlay が提供 (Swift 6.3.3)
          # swiftpm / sourcekit-lsp / swift-format は Swift 6.3.3 配布物に同梱されているため、
          # nixpkgs 版を入れると Swift 5.x のビルドがトリガーされるので使わない。
          swiftPkgs = [
            inputs.swift-overlay.packages.${system}.default   # Swift 6.3.3 (swift, swift-format, sourcekit-lsp, swift-package 等同梱)
          ] ++ (with pkgs; [
            swiftlint                                         # 静的解析 (pre-built binary, Swift 5 をビルドしない)
          ]);

          # macOS 専用ツール (Xcode 依存)
          macOnlyPkgs = with pkgs; [
            xcodegen        # Xcode プロジェクト生成 (project.yml → .xcodeproj)
          ];

          # 全プラットフォーム向け共通ツール
          commonPkgs = with pkgs; [
            nodejs
            bun                                                # imas-live-api のテスト (vitest) 実行に使う
            python3
            uv              # tools/ の Python 依存 (pyproject.toml / uv.lock) を管理。`uv run python ...` で実行
            sqlite
            jdk21           # takt の /verify (quint verify・Alloy) 用。Android の Gradle daemon・CI (temurin 21) と揃える
            nixd
            typescript-language-server
            wrangler        # Cloudflare Workers / D1 (imas-live-api, imas-data-api, web)。プロジェクト内では npx wrangler で package.json の版を使う
            terraform       # infra/ (Cloudflare・GitHub の IaC)
          ];
        in
        {
          packages = {
            inherit imas-core imas-mcp;
            imas-core-deps = coreDeps;
            default = imas-mcp;
          };

          checks = {
            inherit imas-mcp;
            imas-core-clippy = craneLib.cargoClippy (coreCommonArgs // {
              cargoArtifacts = coreDeps;
              cargoClippyExtraArgs = "--features agent --all-targets";
            });
          };

          devShells.default = pkgs.mkShell {
            packages = commonPkgs
              ++ rustPkgs
              ++ swiftPkgs
              ++ pkgs.lib.optionals pkgs.stdenv.isDarwin macOnlyPkgs;

            shellHook = ''
              echo "🍀 ImasLiveDB devShell activated"
              echo "   Platform : ${pkgs.stdenv.system}"
              echo "   Node.js  : $(node --version 2>/dev/null || echo 'N/A')"
              echo "   Bun      : $(bun --version 2>/dev/null || echo 'N/A')"
              echo "   Python   : $(python3 --version 2>/dev/null || echo 'N/A')"
              echo "   uv       : $(uv --version 2>/dev/null || echo 'N/A')"
              echo "   SQLite   : $(sqlite3 --version 2>/dev/null || echo 'N/A')"
              echo "   Java     : $(java -version 2>&1 | head -1 || echo 'N/A')"
              echo "   Rust     : $(rustc --version 2>/dev/null || echo 'N/A')"
              echo "   Wrangler : $(wrangler --version 2>/dev/null | tail -1 || echo 'N/A')"
              echo "   Swift    : $(swift --version 2>/dev/null | head -1 || echo 'N/A')"
              ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
                echo "   XcodeGen : $(xcodegen --version 2>/dev/null || echo 'N/A')"
              ''}
            '';
          };
        };
    };
}
