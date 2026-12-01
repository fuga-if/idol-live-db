//! アプリの版の比べ方と、古い版を締め出す下限 (最低バージョン)。
//!
//! # 何のためにあるか
//!
//! 下限より古い版は**アプリを開けなくなり**、ストアへの導線だけが出る。
//! 古い版のまま動かすとデータを壊す (共有の編集・同期の契約が変わった) ときの最後の手段。
//! 不具合を「直した版が出ています」と知らせるだけなら、閉じられる案内
//! (iOS `UpdateCheckService` / Android `UpdateAvailableAlert`) で足りる。
//!
//! # 値の在り処
//!
//! API (imas-live-api) の `GET /minimum-version` が `{"ios": "2.11.0", "android": "2.11.0"}`
//! を返す。値は wrangler.jsonc の vars (`MINIMUM_VERSION_IOS` / `MINIMUM_VERSION_ANDROID`)。
//! OS ごとに分けるのは、両 OS の版の数え方が揃っている保証が無いため。
//!
//! # 読めない値では締め出さない
//!
//! `latest` / `v2.12` / 全角 / 空は「下限なし」と同じ。設定の綴り違いで全員が
//! 開けなくなる事故を、全体停止にしないための既定。

/// どの OS のアプリか (下限は OS ごと)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum ClientPlatform {
    Ios,
    Android,
}

/// 下限を返す API のパス。**変えない** — 配信済みの版がこのパスを読む。
pub const MINIMUM_VERSION_PATH: &str = "/minimum-version";

/// 下限を取り直す間隔 (秒)。起動のたびにも取りに行くので、開き直せば即座に効く。
/// 前面に居続ける端末へ締め出しが届くまでの許容として 30 分。
pub const MINIMUM_VERSION_REFRESH_SECONDS: u32 = 30 * 60;

/// 応答 JSON の OS ごとの鍵。
fn platform_key(platform: ClientPlatform) -> &'static str {
    match platform {
        ClientPlatform::Ios => "ios",
        ClientPlatform::Android => "android",
    }
}

/// `"2.11.0"` → `[2, 11, 0]`。数字とドットだけ、1〜4 成分。それ以外は `None`。
///
/// 前後の空白だけは許す (設定に紛れ込みやすく、意味を変えない)。
pub fn version_numbers(raw: &str) -> Option<Vec<u64>> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return None;
    }
    let parts: Vec<&str> = trimmed.split('.').collect();
    if parts.len() > 4 {
        return None;
    }
    parts
        .into_iter()
        .map(|p| {
            if p.is_empty() || !p.bytes().all(|b| b.is_ascii_digit()) {
                None
            } else {
                p.parse::<u64>().ok()
            }
        })
        .collect()
}

/// `a` と `b` の前後。どちらかが読めなければ `None`。足りない桁は 0 とみなす
/// (`2.11` と `2.11.0` は同じ)。**文字列比較ではない** — `2.9` は `2.10` より古い。
pub fn compare_versions(a: &str, b: &str) -> Option<std::cmp::Ordering> {
    let pa = version_numbers(a)?;
    let pb = version_numbers(b)?;
    let len = pa.len().max(pb.len());
    for i in 0..len {
        let x = pa.get(i).copied().unwrap_or(0);
        let y = pb.get(i).copied().unwrap_or(0);
        if x != y {
            return Some(x.cmp(&y));
        }
    }
    Some(std::cmp::Ordering::Equal)
}

/// `candidate` が `installed` より新しいか。読めなければ false (知らせない)。
pub fn version_is_newer(candidate: &str, installed: &str) -> bool {
    compare_versions(candidate, installed) == Some(std::cmp::Ordering::Greater)
}

/// 更新を強いるか。いまの版が下限より**古い**ときだけ true。
/// 下限と同じ版は通す。どちらかが読めなければ通す。
pub fn requires_update(current: &str, minimum: &str) -> bool {
    compare_versions(current, minimum) == Some(std::cmp::Ordering::Less)
}

/// API の応答からこの OS の下限を取り出す。
///
/// - JSON として読めない・オブジェクトでない → `None` (覚えている値を捨てない)
/// - この OS の鍵が無い・文字列でない → `Some("")` (下限なし)
pub fn minimum_version_from_json(json: &str, platform: ClientPlatform) -> Option<String> {
    let root: serde_json::Value = serde_json::from_str(json).ok()?;
    let obj = root.as_object()?;
    Some(
        obj.get(platform_key(platform))
            .and_then(|v| v.as_str())
            .map(|s| s.trim().to_string())
            .unwrap_or_default(),
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    /// **読めない値では締め出さない。** 全角や接頭辞を数として読むと、
    /// 設定の綴り違いで全員が締め出される。
    #[test]
    fn unreadable_minimums_lock_nobody_out() {
        for raw in ["", "   ", "latest", "v2.12", "2.x", "２.１２", "2..1", "2.-1", "2.12.", "1.2.3.4.5"] {
            assert_eq!(version_numbers(raw), None, "{raw}");
            assert!(!requires_update("1.0.0", raw), "{raw}");
        }
    }

    /// **文字列比較との違いがここ。** `"2.9" > "2.10"` は誤り。
    #[test]
    fn ten_is_newer_than_nine() {
        assert!(requires_update("2.9.0", "2.10.0"));
        assert!(!requires_update("2.10.0", "2.9.0"));
        assert!(version_is_newer("1.7.10", "1.7.2"));
    }

    #[test]
    fn missing_digits_count_as_zero_and_equal_passes() {
        assert!(!requires_update("2.11", "2.11.0"));
        assert!(!requires_update("2.11.0", "2.11.0"));
        assert!(requires_update("2.11.0", "2.11.1"));
        assert!(!version_is_newer("2.11.0", "2.11"));
    }

    #[test]
    fn surrounding_spaces_are_tolerated() {
        assert!(requires_update("2.0.0", " 2.1.0 "));
    }

    #[test]
    fn an_unreadable_installed_version_is_not_locked_out() {
        assert!(!requires_update("", "9.0.0"));
        assert!(!requires_update("2.11.0 (59)", "9.0.0"));
    }

    #[test]
    fn picks_the_platforms_own_minimum() {
        let json = r#"{"ios":"2.11.0","android":"2.9.1"}"#;
        assert_eq!(minimum_version_from_json(json, ClientPlatform::Ios).as_deref(), Some("2.11.0"));
        assert_eq!(minimum_version_from_json(json, ClientPlatform::Android).as_deref(), Some("2.9.1"));
    }

    /// 鍵が無い・文字列でないのは「下限なし」。読めない応答は覚えている値を残す (None)。
    #[test]
    fn missing_key_means_no_minimum_but_broken_json_keeps_the_cache() {
        assert_eq!(minimum_version_from_json(r#"{"ios":"2.0"}"#, ClientPlatform::Android).as_deref(), Some(""));
        assert_eq!(minimum_version_from_json(r#"{"ios":2}"#, ClientPlatform::Ios).as_deref(), Some(""));
        assert_eq!(minimum_version_from_json("<html>", ClientPlatform::Ios), None);
        assert_eq!(minimum_version_from_json("[]", ClientPlatform::Ios), None);
    }

    /// **綴りを固定する。** 変わると配信済みの版が下限を読めなくなる。
    #[test]
    fn path_and_keys_are_frozen() {
        assert_eq!(MINIMUM_VERSION_PATH, "/minimum-version");
        assert_eq!(platform_key(ClientPlatform::Ios), "ios");
        assert_eq!(platform_key(ClientPlatform::Android), "android");
    }

    /// API (imas-live-api) の口と応答の鍵が、ここの綴りと揃っていることを見張る。
    #[test]
    fn api_route_uses_the_same_path_and_keys() {
        let src = include_str!("../../../imas-live-api/src/routes/minimum_version.ts");
        assert!(src.contains(&format!("\"{MINIMUM_VERSION_PATH}\"")));
        assert!(src.contains("ios:") && src.contains("android:"));
    }
}
