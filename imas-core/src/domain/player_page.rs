//! 再生画面の真ん中に何を出すか (歌詞・ジャケット・次の曲)。

/// 再生画面の真ん中。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PlayerPage {
    Lyrics,
    Jacket,
    Queue,
}

/// 画面を開いたとき・曲が替わったとき・歌詞が届いたときに出すもの。
///
/// 歌詞がある曲は歌詞、無い曲と試聴はジャケット。次の曲を開いている間はそのまま。
/// 利用者がジャケットに切り替えていたら、歌詞がある曲でもジャケットのままにする。
pub fn page_for_song(
    has_lyrics: bool,
    is_preview: bool,
    current: Option<PlayerPage>,
    chose_jacket: bool,
) -> PlayerPage {
    if current == Some(PlayerPage::Queue) && !is_preview {
        PlayerPage::Queue
    } else if has_lyrics && !is_preview && !chose_jacket {
        PlayerPage::Lyrics
    } else {
        PlayerPage::Jacket
    }
}

/// 切り替えを押したとき。選んでいるものをもう一度押したら、ジャケットに戻る。
pub fn page_after_tap(current: PlayerPage, tapped: PlayerPage) -> PlayerPage {
    if current == tapped {
        PlayerPage::Jacket
    } else {
        tapped
    }
}

#[cfg(test)]
mod tests {
    use super::PlayerPage::*;
    use super::*;

    #[test]
    fn 歌詞がある曲は歌詞_無い曲と試聴はジャケット() {
        assert_eq!(page_for_song(true, false, None, false), Lyrics);
        assert_eq!(page_for_song(false, false, None, false), Jacket);
        assert_eq!(page_for_song(true, true, None, false), Jacket);
        // 歌詞の無い曲から、ある曲へ替わったら歌詞に戻る。
        assert_eq!(page_for_song(true, false, Some(Jacket), false), Lyrics);
    }

    #[test]
    fn 次の曲を開いている間と_自分でジャケットにした間は_変えない() {
        assert_eq!(page_for_song(true, false, Some(Queue), false), Queue);
        assert_eq!(page_for_song(false, false, Some(Queue), true), Queue);
        assert_eq!(page_for_song(true, true, Some(Queue), false), Jacket);
        assert_eq!(page_for_song(true, false, Some(Jacket), true), Jacket);
    }

    #[test]
    fn 同じ切り替えをもう一度押すとジャケットに戻る() {
        assert_eq!(page_after_tap(Lyrics, Lyrics), Jacket);
        assert_eq!(page_after_tap(Queue, Queue), Jacket);
        assert_eq!(page_after_tap(Lyrics, Queue), Queue);
        assert_eq!(page_after_tap(Jacket, Lyrics), Lyrics);
    }
}
