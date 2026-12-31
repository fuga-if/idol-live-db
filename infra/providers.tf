# Cloudflare: API トークンは CLOUDFLARE_API_TOKEN 環境変数で渡す。
provider "cloudflare" {}

# GitHub: GitHub App で認証する (issue #538)。
# 値は TF_VAR_github_app_id / TF_VAR_github_app_installation_id / TF_VAR_github_app_pem で渡す。
provider "github" {
  owner = var.github_owner

  app_auth {
    id              = var.github_app_id
    installation_id = var.github_app_installation_id
    pem_file        = var.github_app_pem
  }
}
