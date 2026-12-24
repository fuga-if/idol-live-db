//! 曲のテンポ (`songs.bpm`) の読み方。
//!
//! 列には「172」か、曲の途中で変わる曲なら「120〜180」のように最小と最大を〜でつないで書く。
//! 検索は**どこか一部でも範囲に入る曲**を拾うので、最小と最大に読み替えて比べる。

/// テンポの最小と最大。変わらない曲は同じ値。読めない書き方・空は `None`。
pub fn tempo_range(bpm: Option<&str>) -> Option<(f64, f64)> {
    let text = bpm?.trim();
    let mut parts = text.split(['〜', '～', '~']).map(|p| p.trim().parse::<f64>().ok());
    let first = parts.next()??;
    let last = match parts.next() {
        Some(second) => second?,
        None => first,
    };
    if parts.next().is_some() || !first.is_finite() || !last.is_finite() {
        return None;
    }
    Some((first.min(last), first.max(last)))
}

/// 曲のテンポが `min` 以上 `max` 以下に一部でも入るか (端が `None` なら、その側は問わない)。
/// テンポの分からない曲は入らない。
pub fn tempo_overlaps(bpm: Option<&str>, min: Option<u32>, max: Option<u32>) -> bool {
    tempo_range(bpm).is_some_and(|(low, high)| {
        min.is_none_or(|m| high >= f64::from(m)) && max.is_none_or(|m| low <= f64::from(m))
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    #[test]
    fn 一つの値と_変わる値を読む() {
        assert_eq!(tempo_range(Some("172")), Some((172.0, 172.0)));
        assert_eq!(tempo_range(Some("120〜180")), Some((120.0, 180.0)));
        assert_eq!(tempo_range(Some("87.5")), Some((87.5, 87.5)));
        assert_eq!(tempo_range(None), None);
        for bad in ["", "はやい", "120〜", "120〜180〜200", "80-120"] {
            assert_eq!(tempo_range(Some(bad)), None, "{bad}");
        }
    }

    #[test]
    fn 一部だけ届く曲も範囲に入る() {
        let changing = Some("120〜180");
        assert!(tempo_overlaps(changing, Some(180), None));
        assert!(tempo_overlaps(changing, None, Some(120)));
        assert!(tempo_overlaps(changing, Some(150), Some(160)));
        assert!(!tempo_overlaps(changing, Some(181), None));
        assert!(!tempo_overlaps(None, Some(1), None), "分からない曲は入れない");
    }

    #[test]
    fn 同梱データのテンポはどれも読める() {
        for s in &bundle_snapshot().songs {
            if let Some(bpm) = s.bpm.as_deref() {
                assert!(tempo_range(Some(bpm)).is_some(), "{}: {bpm}", s.id);
            }
        }
    }
}
