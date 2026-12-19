{
  description = "ImasLiveDB development environment";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    systems.url = "github:nix-systems/default";
    swift-overlay.url = "github:Comamoca/swift-overlay";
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
          };

          # Rust (imas-core と、web/・imas-live-api/ の wasm)。CI と同じく最新の stable に揃える。
          # wasm32-unknown-unknown は web の imas-*-wasm と imas-live-api の imas-article-wasm が使う。
          rustToolchain = pkgs.rust-bin.stable.latest.default.override {
            extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
            targets = [ "wasm32-unknown-unknown" ];
          };
          rustPkgs = [
            rustToolchain
          ] ++ (with pkgs; [
            wasm-pack       # web の `npm run wasm` (imas-fold-wasm / imas-query-wasm / imas-sync-wasm)
            wasm-bindgen-cli
            binaryen        # wasm-opt (wasm-pack の --release が使う)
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
            nixd
            typescript-language-server
          ];
        in
        {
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
              echo "   Rust     : $(rustc --version 2>/dev/null || echo 'N/A')"
              echo "   Swift    : $(swift --version 2>/dev/null | head -1 || echo 'N/A')"
              ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
                echo "   XcodeGen : $(xcodegen --version 2>/dev/null || echo 'N/A')"
              ''}
            '';
          };
        };
    };
}
