# state は Cloudflare R2 に置く (issue #538)。
# R2 は S3 互換 API を持つので S3 backend を使う。
#
# エンドポイントにはアカウント ID が入るため、ここには書かず init 時に渡す:
#   terraform init -backend-config=backend.hcl
# (backend.hcl.example を参照。CI では環境変数から組み立てる)
#
# 認証は R2 の API トークン (S3 互換のアクセスキー) を
# AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY で渡す。
terraform {
  backend "s3" {
    bucket = "idol-live-db-tfstate"
    key    = "terraform.tfstate"
    region = "auto"

    # R2 は AWS ではないので、AWS 固有の検証をすべて止める。
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true

    # 条件付き書き込みによるロック。R2 で動くかは初回の init / plan で確認する (issue #538)。
    use_lockfile = true
  }
}
