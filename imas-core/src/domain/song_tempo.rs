//! 曲のテンポ (`songs.bpm`) の読み方。
//!
//! 列には**曲の頭から並べた JSON の配列**を書く。変わらない曲は 1 件、途中で変わる曲は変わるたびに 1 件。
//!
//! ```json
//! [{"bpm":172}]
//! [{"bpm":120,"sec":0},{"bpm":180,"sec":75}]
//! [{"min":80,"max":120}]
//! ```
//!
//! - `sec` はそのテンポが始まる秒。出どころに書かれているときだけ書く (推定しない)。
//! - `min` / `max` は、出どころが幅 (「80〜120」) しか書いていないとき。変わる順番も回数も分からないので、
//!   2 件に分けず、これ 1 件だけにする。
//!
//! 検索は**どれか 1 件でも範囲に入る曲**を拾う。

use crate::domain::display_language::trf;
use serde::{Deserialize, Serialize};

/// テンポ 1 件。
#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(untagged)]
pub enum TempoStep {
    /// このテンポで始まる (始まる秒は、分かるときだけ)。
    At {
        bpm: f64,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        sec: Option<f64>,
    },
    /// 幅だけが分かる。
    Within { min: f64, max: f64 },
}

impl TempoStep {
    /// 遅い方と速い方。1 つの値なら同じ。
    pub fn range(&self) -> (f64, f64) {
        match *self {
            Self::At { bpm, .. } => (bpm, bpm),
            Self::Within { min, max } => (min, max),
        }
    }
}

/// 列の文字列を読む。空・読めない書き方は空。
pub fn tempo_steps(bpm: Option<&str>) -> Vec<TempoStep> {
    bpm.and_then(|b| serde_json::from_str(b).ok()).unwrap_or_default()
}

/// 曲のテンポのどれか 1 件が `min` 以上 `max` 以下に入るか (端が `None` なら、その側は問わない)。
/// テンポの分からない曲は入らない。
pub fn tempo_overlaps(bpm: Option<&str>, min: Option<u32>, max: Option<u32>) -> bool {
    tempo_steps(bpm).iter().any(|step| {
        let (low, high) = step.range();
        min.is_none_or(|m| high >= f64::from(m)) && max.is_none_or(|m| low <= f64::from(m))
    })
}

/// 曲のページに出す値 (`172` `120〜180`)。変わる曲は、いちばん遅い値と速い値を「〜」でつなぐ。
/// テンポの分からない曲は `None`。
pub fn tempo_label(bpm: Option<&str>) -> Option<String> {
    let steps = tempo_steps(bpm);
    let low = steps.iter().map(|s| s.range().0).reduce(f64::min)?;
    let high = steps.iter().map(|s| s.range().1).reduce(f64::max)?;
    Some(if low == high { low.to_string() } else { trf("{min}〜{max}", &[("min", &low), ("max", &high)]) })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    const CHANGING: Option<&str> = Some(r#"[{"bpm":120,"sec":0},{"bpm":180,"sec":75}]"#);

    #[test]
    fn 並びと秒と幅を読む() {
        assert_eq!(tempo_steps(Some(r#"[{"bpm":172}]"#)), [TempoStep::At { bpm: 172.0, sec: None }]);
        assert_eq!(
            tempo_steps(CHANGING),
            [TempoStep::At { bpm: 120.0, sec: Some(0.0) }, TempoStep::At { bpm: 180.0, sec: Some(75.0) }]
        );
        assert_eq!(tempo_steps(Some(r#"[{"min":80,"max":120}]"#)), [TempoStep::Within { min: 80.0, max: 120.0 }]);
        for bad in [None, Some(""), Some("172"), Some("120〜180"), Some("[{}]")] {
            assert!(tempo_steps(bad).is_empty(), "{bad:?}");
        }
    }

    #[test]
    fn どれか一つが範囲に入れば当たる() {
        assert!(tempo_overlaps(CHANGING, Some(180), None));
        assert!(tempo_overlaps(CHANGING, None, Some(120)));
        assert!(!tempo_overlaps(CHANGING, Some(150), Some(160)), "通らないテンポでは当てない");
        assert!(!tempo_overlaps(CHANGING, Some(181), None));
        let within = Some(r#"[{"min":80,"max":120}]"#);
        assert!(tempo_overlaps(within, Some(120), None));
        assert!(!tempo_overlaps(within, Some(121), None));
        assert!(!tempo_overlaps(None, Some(1), None), "分からない曲は入れない");
    }

    #[test]
    fn 曲のページには遅い値と速い値を出す() {
        let label = |bpm| tempo_label(Some(bpm));
        assert_eq!(label(r#"[{"bpm":172}]"#).as_deref(), Some("172"));
        assert_eq!(label(r#"[{"bpm":127.5}]"#).as_deref(), Some("127.5"));
        assert_eq!(tempo_label(CHANGING).as_deref(), Some("120〜180"));
        assert_eq!(label(r#"[{"bpm":180},{"bpm":90},{"bpm":120}]"#).as_deref(), Some("90〜180"));
        assert_eq!(label(r#"[{"min":80,"max":120}]"#).as_deref(), Some("80〜120"));
        assert_eq!(tempo_label(None), None);
        assert_eq!(label("[]"), None);
    }

    #[test]
    fn 同梱データのテンポはどれも読める() {
        for s in &bundle_snapshot().songs {
            if s.bpm.is_some() {
                assert!(!tempo_steps(s.bpm.as_deref()).is_empty(), "{}: {:?}", s.id, s.bpm);
            }
        }
    }
}
