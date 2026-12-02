//! アプリの版の比べ方と最低バージョンの FFI 面。ロジックは domain::app_version_gate。

use crate::domain::app_version_gate::ClientPlatform;
use crate::domain::app_version_gate as gate;

/// 下限を返す API のパス (`/minimum-version`)。
#[uniffi::export]
pub fn app_minimum_version_path() -> String {
    gate::MINIMUM_VERSION_PATH.to_string()
}

/// 下限を取り直す間隔 (秒)。
#[uniffi::export]
pub fn app_minimum_version_refresh_seconds() -> u32 {
    gate::MINIMUM_VERSION_REFRESH_SECONDS
}

/// API の応答からこの OS の下限を取り出す。読めない応答は nil (覚えている値を残す)。
#[uniffi::export]
pub fn app_minimum_version_from_json(json: String, platform: ClientPlatform) -> Option<String> {
    gate::minimum_version_from_json(&json, platform)
}

/// いまの版が下限より古ければ true。読めない値では締め出さない。
#[uniffi::export]
pub fn app_requires_update(current: String, minimum: String) -> bool {
    gate::requires_update(&current, &minimum)
}

/// `candidate` が `installed` より新しいか (ストアに新版が出たかの案内用)。
#[uniffi::export]
pub fn app_version_is_newer(candidate: String, installed: String) -> bool {
    gate::version_is_newer(&candidate, &installed)
}
