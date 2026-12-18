variable "cloudflare_account_id" {
  description = "Cloudflare のアカウント ID"
  type        = string
}

variable "github_owner" {
  description = "リポジトリの所有者"
  type        = string
  default     = "fuga-if"
}

variable "github_repository" {
  description = "管理対象のリポジトリ名"
  type        = string
  default     = "idol-live-db"
}

variable "github_app_id" {
  description = "Terraform 用 GitHub App の App ID"
  type        = string
}

variable "github_app_installation_id" {
  description = "Terraform 用 GitHub App のインストール ID"
  type        = string
}

variable "github_app_pem" {
  description = "Terraform 用 GitHub App の秘密鍵 (.pem の中身)"
  type        = string
  sensitive   = true
}
