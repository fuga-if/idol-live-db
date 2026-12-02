//! 画面の崩れを、描いた面の位置から機械的に見つける。
//!
//! iOS / Android のデザインシステムの部品 (カード・行のまとまり・数の格子など) は、自分の面の
//! 位置と大きさを報告する。ページはそれを集めてここに渡し、崩れの一覧を受け取る
//! (デバッグ版で赤枠を描き、UI テストで画面を巡回して 0 件であることを確かめる)。
//!
//! 見るのは「面どうしの関係」だけ。色や文言は見ない。今の規則:
//!
//! - **面がくっつく** — 縦に並んだ 2 枚の面の間が `min_gap` より狭い (間を取り忘れた区画)。
//! - **面が重なる** — 2 枚の面が食い込み合う (片方がもう片方を丸ごと含むのは入れ子なので除く)。
//! - **ページからはみ出す** — 面が本文の幅の外へ出る。
//! - **格子の取り残し** — 格子の最後の段が列の半分に満たない (9 枚を 4 列で 1 枚だけ余るなど)。
//! - **格子の段の高さが揃わない** — 同じ段のマスの背丈が違う (縮んだ数だけ背が低い、など)。
//!   OS の格子は低いマスを段の中で上下中央に置くので、記号・数・名前がその 1 枚だけずれて見える。

/// 報告される箱の種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq, uniffi::Enum)]
pub enum LayoutBoxKind {
    /// 角丸の面 1 枚 (カード・行のまとまり・格子の外枠)。
    Surface,
    /// 格子の 1 マス。`grid_id` で格子に属する。
    GridCell,
}

/// 部品が報告する箱 1 つ。座標はページの本文の左上を原点にした pt (Android は dp)。
#[derive(Debug, Clone, PartialEq, uniffi::Record)]
pub struct LayoutBox {
    /// 崩れを指し示すための名前 (部品名と見出しなど)。同じ画面で重ならなくてよい。
    pub id: String,
    pub kind: LayoutBoxKind,
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
    /// マスが属する格子 (`LayoutGrid::id`)。面では `None`。
    pub grid_id: Option<String>,
}

/// 格子 1 つの形。
#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct LayoutGrid {
    pub id: String,
    pub columns: u32,
    pub item_count: u32,
}

#[derive(Debug, Clone, PartialEq, uniffi::Record)]
pub struct LayoutAuditInput {
    /// 本文の幅 (左右の余白の内側)。
    pub page_width: f64,
    /// 縦に並んだ面の間に最低限要る間 (DS の `gapTight` 程度)。
    pub min_gap: f64,
    pub boxes: Vec<LayoutBox>,
    pub grids: Vec<LayoutGrid>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, uniffi::Enum)]
pub enum LayoutViolationKind {
    SurfacesTouching,
    SurfacesOverlap,
    OverflowsPage,
    GridOrphan,
    GridRowUneven,
}

#[derive(Debug, Clone, PartialEq, uniffi::Record)]
pub struct LayoutViolation {
    pub kind: LayoutViolationKind,
    /// 関わる箱 (格子の規則では格子の id)。赤枠を描く手がかり。
    pub ids: Vec<String>,
    /// 人が読む説明 (ログと UI テストの失敗文)。
    pub message: String,
}

/// 座標の揺れ (端数の丸め) を崩れと見ないための許し。
const EPS: f64 = 0.5;

pub fn audit_layout(input: &LayoutAuditInput) -> Vec<LayoutViolation> {
    let mut out = Vec::new();
    let surfaces: Vec<&LayoutBox> = input
        .boxes
        .iter()
        .filter(|b| b.kind == LayoutBoxKind::Surface && b.width > EPS && b.height > EPS)
        .collect();

    for s in &surfaces {
        if s.x < -EPS || s.x + s.width > input.page_width + EPS {
            out.push(LayoutViolation {
                kind: LayoutViolationKind::OverflowsPage,
                ids: vec![s.id.clone()],
                message: format!(
                    "{} が本文の幅 ({:.0}) の外へ出ている (x {:.1}〜{:.1})",
                    s.id,
                    input.page_width,
                    s.x,
                    s.x + s.width
                ),
            });
        }
    }

    for (i, a) in surfaces.iter().enumerate() {
        for b in surfaces.iter().skip(i + 1) {
            if contains(a, b) || contains(b, a) {
                continue;
            }
            let h_overlap = overlap(a.x, a.x + a.width, b.x, b.x + b.width);
            if h_overlap <= 1.0 {
                continue;
            }
            let (upper, lower) = if a.y <= b.y { (a, b) } else { (b, a) };
            let gap = lower.y - (upper.y + upper.height);
            if gap < -EPS {
                out.push(LayoutViolation {
                    kind: LayoutViolationKind::SurfacesOverlap,
                    ids: vec![upper.id.clone(), lower.id.clone()],
                    message: format!("{} と {} が {:.1} 重なっている", upper.id, lower.id, -gap),
                });
            } else if gap < input.min_gap - EPS {
                out.push(LayoutViolation {
                    kind: LayoutViolationKind::SurfacesTouching,
                    ids: vec![upper.id.clone(), lower.id.clone()],
                    message: format!(
                        "{} と {} の間が {:.1} しかない ({:.0} 以上空ける)",
                        upper.id, lower.id, gap.max(0.0), input.min_gap
                    ),
                });
            }
        }
    }

    for g in &input.grids {
        if let Some(v) = grid_orphan(g) {
            out.push(v);
        }
        out.extend(uneven_rows(g, &input.boxes));
    }
    out
}

/// 最後の段が列の半分に満たない格子。1 段に収まらない格子と、1 段目から空きの多い格子の両方。
fn grid_orphan(g: &LayoutGrid) -> Option<LayoutViolation> {
    if g.columns < 2 || g.item_count == 0 {
        return None;
    }
    let last = match g.item_count % g.columns {
        0 => return None,
        r => r,
    };
    if last * 2 >= g.columns {
        return None;
    }
    Some(LayoutViolation {
        kind: LayoutViolationKind::GridOrphan,
        ids: vec![g.id.clone()],
        message: format!(
            "{} は {} 枚を {} 列で並べていて、最後の段が {} 枚だけになる",
            g.id, g.item_count, g.columns, last
        ),
    })
}

/// 同じ段 (上端が揃うマス) で背丈が 1 以上違う格子。
fn uneven_rows(g: &LayoutGrid, boxes: &[LayoutBox]) -> Vec<LayoutViolation> {
    let mut cells: Vec<&LayoutBox> = boxes
        .iter()
        .filter(|b| b.kind == LayoutBoxKind::GridCell && b.grid_id.as_deref() == Some(g.id.as_str()))
        .collect();
    cells.sort_by(|a, b| a.y.partial_cmp(&b.y).unwrap_or(std::cmp::Ordering::Equal));
    // 段の切れ目: 上下中央に置かれたマスは上端がずれるので、縦に重なるマスを同じ段とみなす。
    let mut rows: Vec<Vec<&LayoutBox>> = Vec::new();
    for c in cells {
        match rows.last_mut() {
            Some(row) if row.iter().any(|r| overlap(r.y, r.y + r.height, c.y, c.y + c.height) > EPS) => {
                row.push(c)
            }
            _ => rows.push(vec![c]),
        }
    }
    rows.into_iter()
        .filter_map(|row| {
            let max = row.iter().map(|c| c.height).fold(f64::MIN, f64::max);
            let min = row.iter().map(|c| c.height).fold(f64::MAX, f64::min);
            if row.len() < 2 || max - min < 1.0 {
                return None;
            }
            let short: Vec<String> = row
                .iter()
                .filter(|c| max - c.height >= 1.0)
                .map(|c| c.id.clone())
                .collect();
            Some(LayoutViolation {
                kind: LayoutViolationKind::GridRowUneven,
                message: format!(
                    "{} の同じ段で背丈が揃わない ({} が {:.1} 低い)",
                    g.id,
                    short.join("・"),
                    max - min
                ),
                ids: short,
            })
        })
        .collect()
}

fn overlap(a0: f64, a1: f64, b0: f64, b1: f64) -> f64 {
    (a1.min(b1) - a0.max(b0)).max(0.0)
}

fn contains(outer: &LayoutBox, inner: &LayoutBox) -> bool {
    inner.x >= outer.x - EPS
        && inner.y >= outer.y - EPS
        && inner.x + inner.width <= outer.x + outer.width + EPS
        && inner.y + inner.height <= outer.y + outer.height + EPS
}

#[cfg(test)]
mod tests {
    use super::*;

    fn surface(id: &str, x: f64, y: f64, w: f64, h: f64) -> LayoutBox {
        LayoutBox { id: id.into(), kind: LayoutBoxKind::Surface, x, y, width: w, height: h, grid_id: None }
    }

    fn cell(grid: &str, id: &str, x: f64, y: f64, h: f64) -> LayoutBox {
        LayoutBox {
            id: id.into(),
            kind: LayoutBoxKind::GridCell,
            x,
            y,
            width: 90.0,
            height: h,
            grid_id: Some(grid.into()),
        }
    }

    fn input(boxes: Vec<LayoutBox>, grids: Vec<LayoutGrid>) -> LayoutAuditInput {
        LayoutAuditInput { page_width: 370.0, min_gap: 4.0, boxes, grids }
    }

    fn kinds(v: &[LayoutViolation]) -> Vec<LayoutViolationKind> {
        v.iter().map(|v| v.kind).collect()
    }

    #[test]
    fn stacked_surfaces_with_gap_pass() {
        let v = audit_layout(&input(
            vec![surface("a", 0.0, 0.0, 370.0, 100.0), surface("b", 0.0, 108.0, 370.0, 60.0)],
            vec![],
        ));
        assert!(v.is_empty(), "{v:?}");
    }

    #[test]
    fn surfaces_without_gap_are_touching() {
        // 2026-12-02 のプロデュース画面: 格子・カード・プレイリストが間 0 で積まれていた。
        let v = audit_layout(&input(
            vec![surface("grid", 0.0, 0.0, 370.0, 300.0), surface("card", 0.0, 300.0, 370.0, 80.0)],
            vec![],
        ));
        assert_eq!(kinds(&v), vec![LayoutViolationKind::SurfacesTouching]);
        assert_eq!(v[0].ids, vec!["grid".to_string(), "card".to_string()]);
    }

    #[test]
    fn side_by_side_surfaces_are_not_touching() {
        let v = audit_layout(&input(
            vec![surface("l", 0.0, 0.0, 180.0, 80.0), surface("r", 190.0, 0.0, 180.0, 80.0)],
            vec![],
        ));
        assert!(v.is_empty(), "{v:?}");
    }

    #[test]
    fn overlapping_surfaces_are_reported_but_nesting_is_not() {
        let v = audit_layout(&input(
            vec![surface("a", 0.0, 0.0, 370.0, 100.0), surface("b", 0.0, 90.0, 370.0, 60.0)],
            vec![],
        ));
        assert_eq!(kinds(&v), vec![LayoutViolationKind::SurfacesOverlap]);

        let nested = audit_layout(&input(
            vec![surface("outer", 0.0, 0.0, 370.0, 200.0), surface("inner", 16.0, 16.0, 338.0, 60.0)],
            vec![],
        ));
        assert!(nested.is_empty(), "{nested:?}");
    }

    #[test]
    fn surface_outside_page_width_overflows() {
        let v = audit_layout(&input(vec![surface("wide", 0.0, 0.0, 400.0, 50.0)], vec![]));
        assert_eq!(kinds(&v), vec![LayoutViolationKind::OverflowsPage]);
    }

    #[test]
    fn grid_with_single_leftover_is_orphan() {
        // 9 枚を 4 列 → 最後の段に名刺入れが 1 枚だけ。
        let grid = |n, c| LayoutGrid { id: "記録".into(), columns: c, item_count: n };
        assert_eq!(kinds(&audit_layout(&input(vec![], vec![grid(9, 4)]))), vec![LayoutViolationKind::GridOrphan]);
        assert!(audit_layout(&input(vec![], vec![grid(9, 3)])).is_empty());
        assert!(audit_layout(&input(vec![], vec![grid(8, 4)])).is_empty());
        // 最後の段が半分以上埋まっていれば取り残しとは見ない。
        assert!(audit_layout(&input(vec![], vec![grid(8, 3)])).is_empty());
        assert!(audit_layout(&input(vec![], vec![grid(7, 4)])).is_empty());
        // 1 段目から空きが多いのも同じ。
        assert_eq!(kinds(&audit_layout(&input(vec![], vec![grid(1, 3)]))), vec![LayoutViolationKind::GridOrphan]);
        assert!(audit_layout(&input(vec![], vec![grid(1, 1)])).is_empty());
    }

    #[test]
    fn shorter_cell_in_row_is_uneven() {
        // 縮んだ金額のマスだけ背が低く、段の中で上下中央に置かれる。
        let g = LayoutGrid { id: "記録".into(), columns: 3, item_count: 3 };
        let v = audit_layout(&input(
            vec![
                cell("記録", "習熟度", 0.0, 0.0, 100.0),
                cell("記録", "収支", 90.0, 4.0, 92.0),
                cell("記録", "名刺入れ", 180.0, 0.0, 100.0),
            ],
            vec![g.clone()],
        ));
        assert_eq!(kinds(&v), vec![LayoutViolationKind::GridRowUneven]);
        assert_eq!(v[0].ids, vec!["収支".to_string()]);

        let even = audit_layout(&input(
            vec![
                cell("記録", "a", 0.0, 0.0, 100.0),
                cell("記録", "b", 90.0, 0.0, 100.3),
                cell("記録", "c", 0.0, 100.0, 100.0),
            ],
            vec![g],
        ));
        assert!(even.is_empty(), "{even:?}");
    }

    #[test]
    fn cells_of_other_grid_are_ignored() {
        let g = LayoutGrid { id: "A".into(), columns: 2, item_count: 2 };
        let v = audit_layout(&input(
            vec![cell("A", "a1", 0.0, 0.0, 100.0), cell("A", "a2", 90.0, 0.0, 100.0), cell("B", "b1", 0.0, 0.0, 50.0)],
            vec![g],
        ));
        assert!(v.is_empty(), "{v:?}");
    }
}
