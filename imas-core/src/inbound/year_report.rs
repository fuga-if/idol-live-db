//! 今年の P 活動報告の FFI 面。集計は [`crate::domain::year_report`]。

use super::snapshot_store::{SnapshotError, SnapshotStore};
use crate::domain::event_list_queries::AttendanceMarkRecord;
use crate::domain::year_report::{self as domain, YearReport, YearReportInput};
use crate::domain::year_report_image::{
    self as image, YearCollectedLayout, YearOverviewLayout, YearOverviewSections,
};

#[uniffi::export]
impl SnapshotStore {
    /// 1 年分の報告 (めくるページ・SNS に貼る画像・「ぜんぶ」の画面の中身)。
    pub fn year_report(&self, input: YearReportInput) -> Result<YearReport, SnapshotError> {
        let snap = self.current()?;
        Ok(domain::year_report(&snap, &input))
    }

    /// 参加した公演のある年 (新しい順、今日より先は入れない)。
    pub fn year_report_years(
        &self,
        show_marks: Vec<AttendanceMarkRecord>,
        event_marks: Vec<AttendanceMarkRecord>,
        today: String,
    ) -> Result<Vec<u16>, SnapshotError> {
        let snap = self.current()?;
        Ok(domain::year_report_years(
            &snap,
            &show_marks,
            &event_marks,
            &today,
        ))
    }
}

/// P名刺の画面とスケジュールに報告の入口を出す年 (12 月は今年・1 月は去年、ほかは無し)。
#[uniffi::export]
pub fn year_report_offer_year(today: String) -> Option<u16> {
    domain::year_report_offer_year(&today)
}

/// 画像「〈年〉 年のぜんぶ」の曲の節の割り付け。曲名の幅は端末が測って渡す
/// (初披露は `layout.song_font` の太字、回収した曲は 13 の太字)。
#[uniffi::export]
pub fn year_overview_sections(
    layout: YearOverviewLayout,
    debut_widths: Vec<f64>,
    debut_order: Vec<u32>,
    comebacks: u32,
    collected_widths: Vec<f64>,
) -> YearOverviewSections {
    image::year_overview_sections(&layout, &debut_widths, &debut_order, comebacks, &collected_widths)
}

/// 画像「はじめて回収した曲」の割り付け。`unit_widths` は曲名の幅を文字の大きさで割った値。
#[uniffi::export]
pub fn year_collected_layout(song_counts: Vec<u32>, unit_widths: Vec<f64>) -> YearCollectedLayout {
    image::year_collected_layout(&song_counts, &unit_widths)
}
