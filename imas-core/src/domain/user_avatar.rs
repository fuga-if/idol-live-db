//! 自分のプロフィール画像 (`PUT /me/avatar`・`DELETE /me/avatar`、imas-live-api routes/avatars.ts)。
//!
//! 画像が無いときに出す頭文字・上げる前の切り抜きの計算・縮める大きさ・断られたときの言い方。
//! アプリ (iOS / Android) は写真を選ぶ・指で動かす・通信するだけで、決まりはここ。

use unicode_segmentation::UnicodeSegmentation;

use crate::domain::display_language::tr;

/// 上げる正方形の一辺 (px)。
pub const USER_AVATAR_EDGE: u32 = 512;
/// 縮めた JPEG の品質。
pub const USER_AVATAR_JPEG_QUALITY: f64 = 0.85;
/// 自前で上げた画像の URL の頭 (API の AVATAR_PREFIX と同じ)。
pub const USER_AVATAR_URL_PREFIX: &str = "https://idollivedb.fugaapp.site/notes/avatars/";

/// Google ログインの写真の URL の頭 (API の GOOGLE_PHOTO_PREFIX と同じ)。
pub const USER_AVATAR_GOOGLE_PREFIX: &str = "https://lh3.googleusercontent.com/";

/// 自前で上げた画像の URL か。
pub fn user_avatar_is_uploaded(url: &str) -> bool {
    url.strip_prefix(USER_AVATAR_URL_PREFIX).is_some_and(|f| {
        let (name, ext) = f.split_once('.').unwrap_or(("", ""));
        name.len() == 16 && name.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit()) && matches!(ext, "jpg" | "png" | "webp")
    })
}

/// 出してよいプロフィール画像の URL か。自前で上げたものと Google ログインの写真だけ (ほかの外部の URL は出さない)。
pub fn user_avatar_accepts_url(url: &str) -> bool {
    user_avatar_is_uploaded(url)
        || (url.starts_with(USER_AVATAR_GOOGLE_PREFIX) && !url.chars().any(|c| c.is_whitespace() || matches!(c, '"' | '\'' | '<' | '>')))
}

/// 「画像を外す」の確かめの文。いま出ているものが上げた画像か Google の写真かで、外したあとが違う。
pub fn user_avatar_remove_confirm(current_url: &str) -> String {
    if user_avatar_is_uploaded(current_url) {
        tr("上げた画像を外しますか？（Google でログインしている人は Google の写真に戻ります）").into()
    } else {
        tr("Google の写真を外して、頭文字の表示にしますか？").into()
    }
}

/// 切り抜きで拡大できる上限 (枠いっぱいに収めた大きさを 1 とする)。
pub const USER_AVATAR_MAX_ZOOM: f64 = 4.0;

/// 画像が無いときの判子に書く 1 字。表示名の最初の 1 字 (絵文字の組み合わせも 1 字)。
/// 空白と記号 (@ など) は飛ばし、英字は大文字にする。読めなければ「P」(プロデューサー)。
pub fn user_avatar_monogram(display_name: &str) -> String {
    for g in display_name.graphemes(true) {
        let Some(c) = g.chars().next() else { continue };
        if c.is_whitespace() || (c.is_ascii_punctuation()) || matches!(c, '・' | '　' | '＠' | '「' | '」' | '（' | '）') {
            continue;
        }
        return if g.is_ascii() { g.to_ascii_uppercase() } else { g.to_string() };
    }
    "P".into()
}

/// 表示名がメールアドレスの形か (Apple の非公開リレーなど)。表示名としては出さない。
pub fn user_display_name_is_email(name: &str) -> bool {
    let n = name.trim();
    match n.split_once('@') {
        Some((local, domain)) => !local.is_empty() && domain.contains('.') && !domain.starts_with('.') && !n.contains(' '),
        None => false,
    }
}

/// 自分の頭に出す名前。表示名が空・メールの形なら「@ID」、ID も無ければ「プロデューサー」。
pub fn user_display_name_shown(name: Option<&str>, handle: Option<&str>) -> String {
    match name.map(str::trim) {
        Some(n) if !n.is_empty() && !user_display_name_is_email(n) => n.to_string(),
        _ => match handle.map(str::trim) {
            Some(h) if !h.is_empty() => format!("@{h}"),
            _ => tr("プロデューサー").into(),
        },
    }
}

/// 指で動かした状態 (枠に収めた拡大率と、真ん中からのずれ。ずれは枠の座標 = pt / dp)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq)]
pub struct UserAvatarPan {
    pub zoom: f64,
    pub offset_x: f64,
    pub offset_y: f64,
}

/// 元の画像の中で切り抜く正方形 (px)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq)]
pub struct UserAvatarCropRect {
    pub x: f64,
    pub y: f64,
    pub side: f64,
}

/// 枠いっぱいに覆う (短い辺を枠に合わせる) ときの、画像 1px あたりの枠の長さ。
fn fill_scale(image_w: f64, image_h: f64, viewport: f64) -> f64 {
    let short = image_w.min(image_h);
    if short <= 0.0 || viewport <= 0.0 { 1.0 } else { viewport / short }
}

/// 拡大率を 1〜上限に、ずれを「画像が枠からはみ出さない」範囲に収める (枠に空きを作らない)。
pub fn user_avatar_clamp_pan(image_w: f64, image_h: f64, viewport: f64, pan: UserAvatarPan) -> UserAvatarPan {
    let zoom = if pan.zoom.is_finite() { pan.zoom.clamp(1.0, USER_AVATAR_MAX_ZOOM) } else { 1.0 };
    let s = fill_scale(image_w, image_h, viewport) * zoom;
    let max_x = ((image_w * s - viewport) / 2.0).max(0.0);
    let max_y = ((image_h * s - viewport) / 2.0).max(0.0);
    let fin = |v: f64| if v.is_finite() { v } else { 0.0 };
    UserAvatarPan {
        zoom,
        offset_x: fin(pan.offset_x).clamp(-max_x, max_x),
        offset_y: fin(pan.offset_y).clamp(-max_y, max_y),
    }
}

/// 枠に見えている正方形を、元の画像の px に直す (ずれと拡大率は先に収める)。
pub fn user_avatar_crop_rect(image_w: f64, image_h: f64, viewport: f64, pan: UserAvatarPan) -> UserAvatarCropRect {
    let p = user_avatar_clamp_pan(image_w, image_h, viewport, pan);
    let s = fill_scale(image_w, image_h, viewport) * p.zoom;
    let side = (viewport / s).min(image_w.min(image_h));
    let cx = image_w / 2.0 - p.offset_x / s;
    let cy = image_h / 2.0 - p.offset_y / s;
    UserAvatarCropRect {
        x: (cx - side / 2.0).clamp(0.0, (image_w - side).max(0.0)),
        y: (cy - side / 2.0).clamp(0.0, (image_h - side).max(0.0)),
        side,
    }
}

/// プロフィール画像の画面で使う決まった言葉。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct UserAvatarTexts {
    /// 切り抜く画面の題。
    pub crop_title: String,
    /// 切り抜く画面の案内。
    pub crop_hint: String,
    /// 画像を選ぶ。
    pub choose: String,
    /// 画像を消す。
    pub remove: String,
    /// 消す前の確かめ。
    pub remove_confirm: String,
    /// 上げている間の一行。
    pub uploading: String,
    /// 失敗したときの見出し。
    pub failed_title: String,
    /// 上げる画像の決まり (画像の下に小さく)。
    pub guideline: String,
}

pub fn user_avatar_texts() -> UserAvatarTexts {
    UserAvatarTexts {
        crop_title: tr("画像を切り抜く").into(),
        crop_hint: tr("動かして丸の中に収めてください。2 本の指で大きさを変えられます。").into(),
        choose: tr("画像を選ぶ").into(),
        remove: tr("画像を外す").into(),
        remove_confirm: tr("プロフィール画像を外しますか？").into(),
        uploading: tr("画像を上げています").into(),
        failed_title: tr("画像を変えられませんでした").into(),
        guideline: tr("ブログの書き手の欄などに、ほかの人にも見えます。権利者のガイドラインや利用規約に従った画像にしてください。").into(),
    }
}

/// プロフィール画像の変更・削除が断られたときの 1 行 (`status` 0 は届かなかった)。
pub fn user_avatar_rejection_message(status: u16, _response_json: &str) -> String {
    match status {
        0 => tr("通信できませんでした。電波のよいところでもう一度試してください。").into(),
        401 => tr("プロフィール画像を変えるにはサインインが要ります。").into(),
        403 => tr("このアカウントではプロフィール画像を変えられません。").into(),
        413 => tr("画像が大きすぎます（1 MB まで）。").into(),
        415 => tr("使える画像は JPEG・PNG・WebP だけです。").into(),
        429 => tr("今日はこれ以上プロフィール画像を変えられません。明日また試してください。").into(),
        400 => tr("画像を読めませんでした。別の画像で試してください。").into(),
        503 => tr("いまはプロフィール画像を変えられません。時間をおいて試してください。").into(),
        _ => tr("プロフィール画像を変えられませんでした。もう一度試してください。").into(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn monogram_takes_the_first_readable_character() {
        assert_eq!(user_avatar_monogram("しおりP"), "し");
        assert_eq!(user_avatar_monogram("  @fuga"), "F");
        assert_eq!(user_avatar_monogram("👨‍👩‍👧 家族"), "👨‍👩‍👧");
        assert_eq!(user_avatar_monogram("・天海"), "天");
        assert_eq!(user_avatar_monogram(""), "P");
        assert_eq!(user_avatar_monogram("   "), "P");
    }

    #[test]
    fn pan_is_clamped_so_the_frame_stays_covered() {
        // 横長 2000×1000、枠 300 → 覆う倍率 0.3、表示 600×300。横は ±150 まで、縦は動かない。
        let p = user_avatar_clamp_pan(2000.0, 1000.0, 300.0, UserAvatarPan { zoom: 1.0, offset_x: 999.0, offset_y: -50.0 });
        assert_eq!(p, UserAvatarPan { zoom: 1.0, offset_x: 150.0, offset_y: 0.0 });
        let z = user_avatar_clamp_pan(2000.0, 1000.0, 300.0, UserAvatarPan { zoom: 10.0, offset_x: 0.0, offset_y: f64::NAN });
        assert_eq!(z.zoom, USER_AVATAR_MAX_ZOOM);
        assert_eq!(z.offset_y, 0.0);
        assert_eq!(user_avatar_clamp_pan(100.0, 100.0, 300.0, UserAvatarPan { zoom: 0.2, offset_x: 5.0, offset_y: 5.0 }).zoom, 1.0);
    }

    #[test]
    fn crop_rect_maps_the_frame_back_to_image_pixels() {
        // 真ん中・等倍: 短い辺いっぱいの正方形が真ん中。
        let r = user_avatar_crop_rect(2000.0, 1000.0, 300.0, UserAvatarPan { zoom: 1.0, offset_x: 0.0, offset_y: 0.0 });
        assert_eq!(r, UserAvatarCropRect { x: 500.0, y: 0.0, side: 1000.0 });
        // 右いっぱいへ動かす (画像を右へずらす = 左端が見える)。
        let left = user_avatar_crop_rect(2000.0, 1000.0, 300.0, UserAvatarPan { zoom: 1.0, offset_x: 150.0, offset_y: 0.0 });
        assert_eq!(left, UserAvatarCropRect { x: 0.0, y: 0.0, side: 1000.0 });
        // 2 倍: 一辺が半分になり、真ん中のまま。
        let z = user_avatar_crop_rect(2000.0, 1000.0, 300.0, UserAvatarPan { zoom: 2.0, offset_x: 0.0, offset_y: 0.0 });
        assert_eq!(z, UserAvatarCropRect { x: 750.0, y: 250.0, side: 500.0 });
    }

    #[test]
    fn only_own_avatar_urls_are_shown() {
        assert!(user_avatar_accepts_url("https://idollivedb.fugaapp.site/notes/avatars/abcdefgh23456789.jpg"));
        assert!(user_avatar_accepts_url("https://lh3.googleusercontent.com/a/xyz=s96-c"));
        assert!(!user_avatar_accepts_url("https://example.com/a.png"));
        assert!(user_avatar_remove_confirm("https://lh3.googleusercontent.com/a/x").contains("頭文字"));
        assert!(user_avatar_remove_confirm("https://idollivedb.fugaapp.site/notes/avatars/abcdefgh23456789.jpg").contains("Google の写真に戻"));
        assert!(!user_avatar_accepts_url("https://idollivedb.fugaapp.site/notes/avatars/../x.jpg"));
        assert!(!user_avatar_accepts_url("https://idollivedb.fugaapp.site/notes/avatars/abcdefgh23456789.gif"));
    }

    #[test]
    fn email_shaped_names_are_not_shown() {
        assert!(user_display_name_is_email("289kzpqhqc@privaterelay.appleid.com"));
        assert!(!user_display_name_is_email("しおりP"));
        assert!(!user_display_name_is_email("@fuga"));
        assert_eq!(user_display_name_shown(Some("a@b.com"), Some("fuga")), "@fuga");
        assert_eq!(user_display_name_shown(Some(" "), None), "プロデューサー");
        assert_eq!(user_display_name_shown(Some("しおりP"), Some("x")), "しおりP");
    }

    #[test]
    fn rejections() {
        assert!(user_avatar_rejection_message(413, "").contains("1 MB"));
        assert!(user_avatar_rejection_message(415, "").contains("JPEG"));
        assert!(user_avatar_rejection_message(429, "").contains("明日"));
    }
}
