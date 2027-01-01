# GitHub リポジトリの ruleset (issue #538)。
#
# bypass は ruleset 単位で効くため、develop は 3 つに分ける。
#   - develop-review: 1 件の承認を必須にする。Write ロールは PR 経由でだけ bypass でき、
#     コラボレーターは自分の PR を承認なしで merge できる (直接 push はできない)。
#   - develop-protected: Code Owners の承認を必須にする。bypass は管理者だけ。
#     CODEOWNERS で管理者のみにしたパス (/.github/ /tools/ /infra/) に触れる PR だけ、管理者の承認が要る。
#   - develop-history: ブランチの削除と force push を禁止する。bypass なし (管理者にも効く)。
# 承認のあとにコミットが足されたら、承認を取り消す (承認した中身と違うものを merge させないため)。
# 管理者は develop に直接 push できる (PR を必須にする 2 つを always で bypass する)。
# main は管理者だけが更新できる。

locals {
  # ruleset の bypass_actors で使う、リポジトリの基本ロールの ID。
  role_write = 4
  role_admin = 5
}

resource "github_repository_ruleset" "develop_review" {
  name        = "develop-review"
  repository  = var.github_repository
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/heads/develop"]
      exclude = []
    }
  }

  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = local.role_write
    bypass_mode = "pull_request"
  }

  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = local.role_admin
    bypass_mode = "always"
  }

  rules {
    pull_request {
      required_approving_review_count = 1
      dismiss_stale_reviews_on_push   = true
    }
  }
}

resource "github_repository_ruleset" "develop_protected" {
  name        = "develop-protected"
  repository  = var.github_repository
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/heads/develop"]
      exclude = []
    }
  }

  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = local.role_admin
    bypass_mode = "always"
  }

  rules {
    pull_request {
      # 承認の数はここでは問わず、Code Owners の承認だけを必須にする。
      # 承認の数 0 で Code Owners の承認が強制されるかは、適用後に確認する (issue #538)。
      required_approving_review_count = 0
      require_code_owner_review       = true
      dismiss_stale_reviews_on_push   = true
    }

    # TODO: CI を必須にする。今の CI はパスで絞ったワークフローの集まりで、
    # 走らない PR では必須のチェックが永遠に揃わない。全 PR で必ず結果を返すジョブを用意してから足す。
  }
}

resource "github_repository_ruleset" "develop_history" {
  name        = "develop-history"
  repository  = var.github_repository
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/heads/develop"]
      exclude = []
    }
  }

  rules {
    deletion         = true
    non_fast_forward = true
  }
}

resource "github_repository_ruleset" "main" {
  name        = "main"
  repository  = var.github_repository
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/heads/main"]
      exclude = []
    }
  }

  # main の更新 (merge を含む) は管理者だけ。main への merge で Terraform が apply されるため。
  bypass_actors {
    actor_type  = "RepositoryRole"
    actor_id    = local.role_admin
    bypass_mode = "always"
  }

  rules {
    update           = true
    deletion         = true
    non_fast_forward = true
  }
}
