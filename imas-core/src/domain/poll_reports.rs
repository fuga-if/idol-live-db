//! お題 (みんなの投票) の Good / Bad (docs/POLL-REPORTS.md)。Bad は通報と同じもの。
//! 自動で隠す判定 (Bad − Good ≥ 3 ＋ ⌊投票した人数 ÷ 20⌋) は API 側 (imas-live-api routes/poll_reports.ts) が持つ。
//!
//! 言葉・詳細の画面で何を出すか (Good / Bad のボタン・隠したお題の帯・運営の「戻す」・運営の件数) を 1 か所で決める。
//! サーバー (imas-live-api routes/poll_reports.ts) は値の検証と数え上げ、OS はここで決めたものを部品に流すだけ。

use crate::domain::display_language::tr;

/// 画面に出す決まった言葉。iOS と Android で同じ言葉にするため 1 か所に置く。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollRatingTexts {
    /// ボタンの言葉 (fuga「good,badのボタンつけて」)。
    pub good_label: String,
    pub bad_label: String,
    /// 読み上げ (付けていない / 付けた)。
    pub good_action_label: String,
    pub good_selected_label: String,
    pub bad_action_label: String,
    pub bad_selected_label: String,
    /// 付け外しに失敗したとき。
    pub rating_failed: String,
    /// 運営が戻すのに失敗したとき。
    pub restore_failed: String,
}

pub fn poll_rating_texts() -> PollRatingTexts {
    PollRatingTexts {
        good_label: "Good".into(),
        bad_label: "Bad".into(),
        good_action_label: tr("このお題に Good").into(),
        good_selected_label: tr("Good を取り消す").into(),
        bad_action_label: tr("このお題に Bad").into(),
        bad_selected_label: tr("Bad を取り消す").into(),
        rating_failed: tr("送れませんでした。時間をおいてもう一度試してください").into(),
        restore_failed: tr("戻せませんでした。時間をおいてもう一度試してください").into(),
    }
}

/// 見ている人の good / bad。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollRating {
    Good,
    Bad,
}

impl PollRating {
    fn from_wire(wire: Option<&str>) -> Option<Self> {
        match wire {
            Some("good") => Some(Self::Good),
            Some("bad") => Some(Self::Bad),
            _ => None,
        }
    }

    pub fn wire(self) -> &'static str {
        match self {
            Self::Good => "good",
            Self::Bad => "bad",
        }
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
    /// 見ている人の good / bad (サーバーの my_rating)。古いサーバーは None で、reported_by_me を bad と読む。
    pub my_rating: Option<String>,
    /// 見ている人が bad (通報) したか (サーバーの reported_by_me)。
    pub reported_by_me: bool,
    /// 運営にだけ返る Good の件数。
    pub good_count: Option<u32>,
    /// 使わない (Bad の件数は運営にも出さない。fuga「Bad数は見れない方がよさそう」2026-12-11)。
    /// FFI の形を変えないために残してある。古いサーバーが返しても画面には出さない。
    pub bad_count: Option<u32>,
}

/// 詳細の頭に出す帯の種類 (OS は種類で記号と色を選ぶ)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollModerationNoticeKind {
    /// bad が集まって隠れている (立てた本人・運営にだけ見える)。
    Hidden,
    /// 自分が bad を付けた。
    Bad,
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
    /// Good / Bad のボタンを出すか (自分のお題・隠した・消したお題には出さない)。
    pub shows_rating: bool,
    /// 今の自分の good / bad。
    pub rating: Option<PollRating>,
    /// 運営にだけ出す件数の一行 (「Good 4」)。数は表に出さない。Bad の件数は運営にも出さない (Discord の通知で分かる)。
    pub admin_tally: Option<String>,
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
    let shows_rating = !input.is_own_poll && !removed && !hidden;
    let rating = PollRating::from_wire(input.my_rating.as_deref())
        .or(input.reported_by_me.then_some(PollRating::Bad));
    let can_restore = hidden && input.is_admin;
    let notice = if hidden {
        Some(PollModerationNotice {
            kind: PollModerationNoticeKind::Hidden,
            title: tr("このお題は隠しています").into(),
            message: if input.is_own_poll {
                tr("Bad が集まったため、一覧に出さず投票も止めています。運営が確認して、問題がなければ戻します。").into()
            } else {
                tr("Bad が集まったため隠しています。立てた人と運営にだけ見えています。").into()
            },
            action_title: can_restore.then(|| tr("戻す").to_string()),
        })
    } else if rating == Some(PollRating::Bad) && shows_rating {
        Some(PollModerationNotice {
            kind: PollModerationNoticeKind::Bad,
            title: tr("Bad を付けました").into(),
            message: tr("このお題はあなたの一覧に出なくなります。Bad が多く集まると自動で隠し、運営が確認します。もう一度押すと取り消せます。")
                .into(),
            action_title: None,
        })
    } else {
        None
    };
    let admin_tally = match (input.is_admin, input.good_count) {
        (true, Some(g)) => Some(format!("Good {g}")),
        _ => None,
    };
    PollModerationView {
        shows_rating,
        rating,
        admin_tally,
        notice,
        can_restore,
        voting_locked: hidden,
    }
}

/// ボタンを押したあとの good / bad。同じほうを押せば外し、違うほうなら付け替える。
pub fn poll_rating_after_tap(current: Option<PollRating>, tapped: PollRating) -> Option<PollRating> {
    (current != Some(tapped)).then_some(tapped)
}

/// `PUT /polls/:id/rating` の本文 (外すときは null)。
pub fn poll_rating_body_json(rating: Option<PollRating>) -> String {
    serde_json::json!({ "rating": rating.map(PollRating::wire) }).to_string()
}

/// 一覧に出すか。自分が bad (通報) したお題は外す (ページの数を変えないよう、サーバーは行に印を付けて返すだけ)。
pub fn poll_list_shows(reported_by_me: bool) -> bool {
    !reported_by_me
}

#[cfg(test)]
mod tests {
    use super::*;

    fn input(status: &str, own: bool, admin: bool, rating: Option<&str>) -> PollModerationInput {
        PollModerationInput {
            status: status.into(),
            is_own_poll: own,
            is_admin: admin,
            my_rating: rating.map(Into::into),
            reported_by_me: rating == Some("bad"),
            good_count: None,
            bad_count: None,
        }
    }

    #[test]
    fn others_rate_and_bad_shows_notice() {
        let v = poll_moderation_view(&input("active", false, false, None));
        assert!(v.shows_rating && v.rating.is_none() && v.notice.is_none() && !v.voting_locked);
        let v = poll_moderation_view(&input("active", false, false, Some("good")));
        assert_eq!(v.rating, Some(PollRating::Good));
        assert!(v.notice.is_none());
        let v = poll_moderation_view(&input("active", false, false, Some("bad")));
        assert_eq!(v.rating, Some(PollRating::Bad));
        assert_eq!(v.notice.unwrap().kind, PollModerationNoticeKind::Bad);
    }

    #[test]
    fn old_server_reported_reads_as_bad() {
        let mut i = input("active", false, false, None);
        i.reported_by_me = true;
        assert_eq!(poll_moderation_view(&i).rating, Some(PollRating::Bad));
    }

    #[test]
    fn own_hidden_and_removed_polls_have_no_buttons() {
        assert!(!poll_moderation_view(&input("active", true, false, None)).shows_rating);
        assert!(!poll_moderation_view(&input("removed", false, false, None)).shows_rating);
        assert!(!poll_moderation_view(&input("hidden", false, true, None)).shows_rating);
    }

    #[test]
    fn hidden_poll_tells_owner_and_lets_admin_restore() {
        let owner = poll_moderation_view(&input("hidden", true, false, None));
        let n = owner.notice.unwrap();
        assert_eq!(n.kind, PollModerationNoticeKind::Hidden);
        assert!(n.action_title.is_none() && !owner.can_restore && owner.voting_locked);
        let admin = poll_moderation_view(&input("hidden", false, true, Some("bad")));
        assert!(admin.can_restore);
        assert_eq!(admin.notice.unwrap().action_title.as_deref(), Some("戻す"));
    }

    #[test]
    fn tally_only_for_admin() {
        let mut i = input("active", false, true, None);
        i.good_count = Some(4);
        i.bad_count = Some(1);
        assert_eq!(poll_moderation_view(&i).admin_tally.as_deref(), Some("Good 4"));
        i.is_admin = false;
        assert!(poll_moderation_view(&i).admin_tally.is_none());
    }

    #[test]
    fn tap_toggles_and_switches() {
        use PollRating::*;
        assert_eq!(poll_rating_after_tap(None, Good), Some(Good));
        assert_eq!(poll_rating_after_tap(Some(Good), Good), None);
        assert_eq!(poll_rating_after_tap(Some(Good), Bad), Some(Bad));
        assert_eq!(poll_rating_body_json(Some(Bad)), r#"{"rating":"bad"}"#);
        assert_eq!(poll_rating_body_json(None), r#"{"rating":null}"#);
        assert!(poll_list_shows(false) && !poll_list_shows(true));
    }
}
