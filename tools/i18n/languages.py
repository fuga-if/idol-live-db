"""言語ごとの性質。新しい言語を足すときに、コードの条件分けの代わりにここへ 1 件足す。

- `given_first`: 人の名前を 名・姓 の順で書く (Haruka Amami)。
- `joined_names`: 人の名前を分かち書きしない (天海春香)。表には姓と名の間に空白を入れて書き
  (`天海 春香`)、アプリでは詰めて出す。空白は、アイコンに入れる短い名前 (名だけ) を切り出すのに使う。
- `month_names`: 日付の月を数でなく名前で書く (Dec 31)。
- `cjk_punctuation`: 読点と全角の括弧をそのまま使う。
- `leftover`: 訳にこれが残っていたら訳し忘れ。漢字を使う言語では仮名だけを見る。
- `person_rule` / `song_rule` / `label_rule` / `call_rule`: まとめて訳すときの、名前の書き方の決まり (translate.py が渡す)。
"""

from __future__ import annotations

import re
from collections import namedtuple

Language = namedtuple("Language", "given_first joined_names month_names cjk_punctuation leftover person_rule song_rule label_rule call_rule")

_JA = re.compile("[ぁ-ゖァ-ヺー一-鿿々]")
_KANA = re.compile("[ぁ-ゖァ-ヺー]")

LANGUAGES = {
    "ko": Language(
        False, False, False, False, _JA,
        "読みを韓国語の外来語表記で写し、姓と名の間に空白を 1 つ入れる (月岡恋鐘 → 츠키오카 코가네)。",
        "意味のある日本語は J-POP の訳題のような自然な韓国語にする。固有名詞・造語・掛け声は音を写す。",
        "ユニット名は音を写す。会場は外来語 + 地名 (幕張メッセ → 마쿠하리 멧세)。",
        "ちゃん → 쨩、さん → 씨、くん → 군、様・さま → 님、先輩 → 선배、姉さん → 누나/언니 は呼ぶ人で変わるので 누님・언니 のうち自然な方。"
        "名前は読みを写す (恋鐘 → 코가네)。一人称は音を写す (私 → 와타시、僕 → 보쿠、俺 → 오레)。訳すとどの子も 저 になり、違いが消えるため。",
    ),
    "en": Language(
        True, False, True, False, _JA,
        "ヘボン式ローマ字で 名・姓 の順に書く (天海春香 → Haruka Amami)。長音は付けない (Yukiho、Ryo)。"
        "公式の英語表記があると確信できるものはそれに合わせる。外国の名前は元の綴りに戻す。",
        "公式の英語名があると確かめられた題は、その表記のまま使う (ツキノカメ → Moon Turtle)。無い題はローマ字にし、"
        "意味の訳は付けない (お願い！シンデレラ → Onegai! Cinderella)。カタカナの英語は英語の綴りに戻す。",
        "ユニット名は公式のローマ字か英語の綴り。会場は施設の英語名 (日本武道館 → Nippon Budokan)、"
        "昼の部 → Matinee、夜の部 → Evening Show、1日目 → Day 1。",
        "敬称は残す (ちゃん → -chan、さん → -san、くん → -kun、様 → -sama、先輩 → -senpai)。名前はローマ字 (恋鐘ちゃん → Kogane-chan)。"
        "一人称はローマ字 (私 → watashi、俺 → ore)。普通の言葉 (あなた、お姉ちゃん など) は onee-chan のように呼びかけとして残すか、you のように訳す。",
    ),
    "zh-Hans": Language(
        False, True, False, True, _KANA,
        "漢字の名前は簡体字に直し、姓と名の間に空白を 1 つ入れる (天海春香 → 天海 春香)。"
        "仮名の名前は、中国語圏のファンの間で定着している漢字の書き方にする。確信が無いものは状態を draft、メモに「要確認」。",
        "漢字の題は簡体字に直す。意味のある日本語は短い中国語にし、英字はそのまま。",
        "ユニット名と会場は、定着した中国語の書き方か、簡体字への置き換え。昼の部 → 日场、夜の部 → 夜场、1日目 → 第1天。",
        "ちゃん → 酱、さん → 桑、くん → 君、様 → 大人、先輩 → 前辈。名前は人の名前の表と同じ漢字 (恋鐘ちゃん → 恋钟酱)。"
        "一人称は 我・本小姐・吾 など近い語にする (ふつうは 我)。",
    ),
}


def get(lang):
    if lang not in LANGUAGES:
        raise SystemExit("✗ 言語 %s の性質が tools/i18n/languages.py に無い" % lang)
    return LANGUAGES[lang]
