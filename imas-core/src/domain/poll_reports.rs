//! お題 (みんなの投票) そのものの通報 (docs/POLL-REPORTS.md)。
//!
//! 理由・言葉・詳細の画面で何を出すか (通報の印・隠したお題の帯・運営の「戻す」) を 1 か所で決める。
//! サーバー (imas-live-api routes/poll_reports.ts) は値の検証と数え上げ、OS はここで決めたものを部品に流すだけ。

/// この人数の通報で自動で隠す (API の POLL_AUTO_HIDE_REPORTS と同じ)。
pub const POLL_AUTO_HIDE_REPORTS: u32 = 3;

/// 通報の理由。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollReportReason {
    /// API の値 (rivalry / abuse / inappropriate / spoiler / spam / other)。
    pub wire: String,
    pub label: String,
}

pub fn poll_report_reasons() -> Vec<PollReportReason> {
    [
        ("rivalry", "ほかの推し・ファンを下げている"),
        ("abuse", "悪口・個人への攻撃"),
        ("inappropriate", "性的・暴力的など不快な内容"),
        ("spoiler", "ネタバレ・未発表の情報"),
        ("spam", "宣伝・スパム"),
        ("other", "そのほか"),
    ]
    .into_iter()
    .map(|(wire, label)| PollReportReason { wire: wire.into(), label: label.into() })
    .collect()
}

/// 画面に出す決まった言葉。iOS と Android で同じ言葉にするため 1 か所に置く。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollReportTexts {
    /// 通報シートの題。
    pub report_title: String,
    /// 理由の上の一行。
    pub report_lead: String,
    /// 通報シートの言葉のボタン。
    pub report_button: String,
    /// 通報シートの下の一行。
    pub report_rule: String,
    /// ツールバーの印の読み上げ (まだ通報していない / した)。
    pub report_action_label: String,
    pub reported_action_label: String,
    /// 通報に失敗したとき。
    pub report_failed: String,
    /// 運営が戻すのに失敗したとき。
    pub restore_failed: String,
}

pub fn poll_report_texts() -> PollReportTexts {
    PollReportTexts {
        report_title: "お題を通報する".into(),
        report_lead: "どこが問題か選んでください".into(),
        report_button: "通報する".into(),
        report_rule: format!(
            "{POLL_AUTO_HIDE_REPORTS}人から通報されたお題は自動で隠し、運営が確認します。通報した人の名前は、お題を立てた人に伝わりません。"
        ),
        report_action_label: "このお題を通報".into(),
        reported_action_label: "通報済み".into(),
        report_failed: "通報できませんでした。時間をおいてもう一度試してください".into(),
        restore_failed: "戻せませんでした。時間をおいてもう一度試してください".into(),
    }
}

/// 詳細の画面を描くのに要る、お題と見ている人の状態。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollModerationInput {
    /// お題の status (active / hidden / removed)。知らない値は active と同じに扱う。
    pub status: String,
    /// 見ている人が立てたお題か (サーバーの is_own_poll)。
    pub is_own_poll: bool,
    /// 見ている人が運営か。
    pub is_admin: bool,
    /// 見ている人がもう通報したか (サーバーの reported_by_me)。
    pub reported_by_me: bool,
}

/// 詳細の頭に出す帯の種類 (OS は種類で記号と色を選ぶ)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollModerationNoticeKind {
    /// 通報が集まって隠れている (立てた本人・運営にだけ見える)。
    Hidden,
    /// 自分が通報した。
    Reported,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollModerationNotice {
    pub kind: PollModerationNoticeKind,
    pub title: String,
    pub message: String,
    /// 帯のボタン (運営の「戻す」)。無ければ None。
    pub action_title: Option<String>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollModerationView {
    /// ツールバーに通報の印を出すか (自分のお題・消したお題には出さない)。
    pub shows_report: bool,
    /// 印を押せるか (もう通報したら押せない。印は「通報済み」になる)。
    pub can_report: bool,
    /// 詳細の頭に出す帯。
    pub notice: Option<PollModerationNotice>,
    /// 帯のボタンで運営が戻せるか (`PUT /admin/polls/:id {status:"active"}`)。
    pub can_restore: bool,
    /// 投票の帯 (候補を足す・投票) を止めるか。隠れている間はサーバーも断る。
    pub voting_locked: bool,
}

pub fn poll_moderation_view(input: &PollModerationInput) -> PollModerationView {
    let hidden = input.status == "hidden";
    let removed = input.status == "removed";
    let shows_report = !input.is_own_poll && !removed;
    let can_restore = hidden && input.is_admin;
    let notice = if hidden {
        Some(PollModerationNotice {
            kind: PollModerationNoticeKind::Hidden,
            title: "このお題は隠しています".into(),
            message: if input.is_own_poll {
                "通報が集まったため、一覧に出さず投票も止めています。運営が確認して、問題がなければ戻します。".into()
            } else {
                "通報が集まったため隠しています。立てた人と運営にだけ見えています。".into()
            },
            action_title: can_restore.then(|| "戻す".to_string()),
        })
    } else if input.reported_by_me && shows_report {
        Some(PollModerationNotice {
            kind: PollModerationNoticeKind::Reported,
            title: "通報しました".into(),
            message: "このお題は一覧に出なくなります。運営が確認します。".into(),
            action_title: None,
        })
    } else {
        None
    };
    PollModerationView {
        shows_report,
        can_report: shows_report && !input.reported_by_me,
        notice,
        can_restore,
        voting_locked: hidden,
    }
}

/// 一覧に出すか。自分が通報したお題は外す (ページの数を変えないよう、サーバーは行に印を付けて返すだけ)。
pub fn poll_list_shows(reported_by_me: bool) -> bool {
    !reported_by_me
}

/// 通報の本文 (JSON)。
pub fn poll_report_body_json(reason: &str) -> String {
    serde_json::json!({ "reason": reason }).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn input(status: &str, own: bool, admin: bool, reported: bool) -> PollModerationInput {
        PollModerationInput { status: status.into(), is_own_poll: own, is_admin: admin, reported_by_me: reported }
    }

    #[test]
    fn others_can_report_once() {
        let v = poll_moderation_view(&input("active", false, false, false));
        assert!(v.shows_report && v.can_report && v.notice.is_none() && !v.voting_locked);
        let v = poll_moderation_view(&input("active", false, false, true));
        assert!(v.shows_report && !v.can_report);
        assert_eq!(v.notice.unwrap().kind, PollModerationNoticeKind::Reported);
    }

    #[test]
    fn own_and_removed_polls_have_no_report() {
        assert!(!poll_moderation_view(&input("active", true, false, false)).shows_report);
        assert!(!poll_moderation_view(&input("removed", false, false, false)).shows_report);
    }

    #[test]
    fn hidden_poll_tells_owner_and_lets_admin_restore() {
        let owner = poll_moderation_view(&input("hidden", true, false, false));
        let n = owner.notice.unwrap();
        assert_eq!(n.kind, PollModerationNoticeKind::Hidden);
        assert!(n.action_title.is_none() && !owner.can_restore && owner.voting_locked);
        let admin = poll_moderation_view(&input("hidden", false, true, true));
        assert!(admin.can_restore);
        assert_eq!(admin.notice.unwrap().action_title.as_deref(), Some("戻す"));
    }

    #[test]
    fn reasons_and_body() {
        let r = poll_report_reasons();
        assert_eq!(r.len(), 6);
        assert_eq!(r[0].wire, "rivalry");
        assert_eq!(poll_report_body_json("spam"), r#"{"reason":"spam"}"#);
        assert!(poll_report_texts().report_rule.starts_with("3人"));
        assert!(poll_list_shows(false) && !poll_list_shows(true));
    }
}
