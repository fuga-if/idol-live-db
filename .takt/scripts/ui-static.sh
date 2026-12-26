#!/usr/bin/env bash
# DesignSystem の使い方 (ds-guard) と Domain 層の import 純粋性 (architecture-guard)。両 OS 共通・Linux で動く。
source "$(dirname "$0")/lib.sh"
bash tools/check_ds_usage.sh
bash tools/check_domain_purity.sh
