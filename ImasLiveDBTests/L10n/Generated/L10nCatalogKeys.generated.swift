// 生成物: i18n/catalog/*.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation
@testable import ImasLiveDB

/// カタログの 1 キー × 見本引数 1 組と、生成器が計算した言語ごとの期待値。
/// L10nCatalogTests が実行時の解決結果と比べる (書式・エスケープ・桁区切り・表の置き場所)。
struct L10nCatalogSample {
    /// 完全キー (<名前空間>.<相対キー>)
    let key: String
    /// String Catalog の表の名前
    let table: String
    /// 表が入るバンドル ("app" / "widget")
    let bundles: [String]
    /// 値を持つ言語 (基準言語と、訳のある言語)
    let languagesWithValue: [String]
    /// 見本の引数 (失敗メッセージ用)
    let args: String
    /// 見本の引数で作った文言
    let make: () -> LocalizedStringResource
    /// 言語 → 期待値 (訳の無い言語は基準言語へのフォールバック)
    let expected: [String: String]

    var sample: LocalizedStringResource { make() }
}

/// Info.plist の表 (InfoPlist.xcstrings) の 1 キー。key は Info.plist のキー名。
struct L10nInfoPlistSample {
    let catalogKey: String
    /// "app" / "widget"
    let target: String
    let key: String
    /// 言語 → 値 (値のある言語だけ)
    let values: [String: String]
}

enum L10nCatalogKeys {
    /// このカタログの言語 (基準言語が先頭)
    static let languages: [String] = ["ja", "ko"]

    /// 全キー × 見本
    static var all: [L10nCatalogSample] {
        var all: [L10nCatalogSample] = []
        all += samplesArticles()
        all += samplesCalendar()
        all += samplesCommon()
        all += samplesEvents()
        all += samplesI18n()
        all += samplesIdols()
        all += samplesNav()
        all += samplesPolls()
        all += samplesSearch()
        all += samplesUnits()
        return all
    }

    /// Info.plist の表のキー
    static var infoPlist: [L10nInfoPlistSample] { [] }

    private static func samplesArticles() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "articles.body.action.edit", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.bodyActionEdit }, expected: ["ja": "記事を編集", "ko": "글 편집"]))
        s.append(L10nCatalogSample(key: "articles.body.action.history", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.bodyActionHistory }, expected: ["ja": "編集履歴", "ko": "편집 기록"]))
        s.append(L10nCatalogSample(key: "articles.body.credit", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "revisions=2026, editors=2026", make: { L10n.Articles.bodyCredit(revisions: 2026, editors: 2026) }, expected: ["ja": "2026 版・2026 人が書いています。他のサイトからの写しは載せません。", "ko": "2026개 판 · 2026명이 썼어요. 다른 사이트의 글을 베껴 싣지 않아요."]))
        s.append(L10nCatalogSample(key: "articles.empty.action", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyAction }, expected: ["ja": "最初に書く", "ko": "첫 글 쓰기"]))
        s.append(L10nCatalogSample(key: "articles.empty.message", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyMessage }, expected: ["ja": "最初の一文を書いてみませんか。", "ko": "첫 문장을 써 볼까요?"]))
        s.append(L10nCatalogSample(key: "articles.empty.sign_up_note", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptySignUpNote }, expected: ["ja": "書くにはユーザー登録が要ります。", "ko": "글을 쓰려면 사용자 등록이 필요해요."]))
        s.append(L10nCatalogSample(key: "articles.empty.title.event", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyTitleEvent }, expected: ["ja": "このライブの記事はまだありません", "ko": "이 라이브의 글이 아직 없어요"]))
        s.append(L10nCatalogSample(key: "articles.empty.title.idol", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyTitleIdol }, expected: ["ja": "このアイドルの記事はまだありません", "ko": "이 아이돌의 글이 아직 없어요"]))
        s.append(L10nCatalogSample(key: "articles.empty.title.song", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyTitleSong }, expected: ["ja": "この曲の記事はまだありません", "ko": "이 곡의 글이 아직 없어요"]))
        s.append(L10nCatalogSample(key: "articles.empty.title.tag", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyTitleTag }, expected: ["ja": "このタグの記事はまだありません", "ko": "이 태그의 글이 아직 없어요"]))
        s.append(L10nCatalogSample(key: "articles.empty.title.term", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyTitleTerm }, expected: ["ja": "この言葉の記事はまだありません", "ko": "이 말의 글이 아직 없어요"]))
        s.append(L10nCatalogSample(key: "articles.empty.title.unit", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.emptyTitleUnit }, expected: ["ja": "このユニットの記事はまだありません", "ko": "이 유닛의 글이 아직 없어요"]))
        s.append(L10nCatalogSample(key: "articles.links.linked_from", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.linksLinkedFrom }, expected: ["ja": "ここにリンクしている記事", "ko": "여기로 연결된 글"]))
        s.append(L10nCatalogSample(key: "articles.links.related", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.linksRelated }, expected: ["ja": "同じ言葉につながる記事", "ko": "같은 말로 이어진 글"]))
        s.append(L10nCatalogSample(key: "articles.load_error.action", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.loadErrorAction }, expected: ["ja": "もう一度", "ko": "다시 시도"]))
        s.append(L10nCatalogSample(key: "articles.load_error.title", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.loadErrorTitle }, expected: ["ja": "記事を読み込めませんでした", "ko": "글을 불러오지 못했어요"]))
        s.append(L10nCatalogSample(key: "articles.reading.header", table: "Articles", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Articles.readingHeader }, expected: ["ja": "読みもの", "ko": "읽을거리"]))
        return s
    }

    private static func samplesCalendar() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "calendar.all_day", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.allDay }, expected: ["ja": "終日", "ko": "하루 종일"]))
        s.append(L10nCatalogSample(key: "calendar.calendar_label", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.calendarLabel }, expected: ["ja": "カレンダー", "ko": "캘린더"]))
        s.append(L10nCatalogSample(key: "calendar.count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Calendar.count(count: 1) }, expected: ["ja": "1件", "ko": "1건"]))
        s.append(L10nCatalogSample(key: "calendar.count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Calendar.count(count: 3) }, expected: ["ja": "3件", "ko": "3건"]))
        s.append(L10nCatalogSample(key: "calendar.count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Calendar.count(count: 1234) }, expected: ["ja": "1,234件", "ko": "1,234건"]))
        s.append(L10nCatalogSample(key: "calendar.daily_pick.hint", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.dailyPickHint }, expected: ["ja": "各ブランドの日替わりピックにタグを付けて投票します", "ko": "브랜드별 오늘의 픽에 태그를 달아 투표해요"]))
        s.append(L10nCatalogSample(key: "calendar.day.action.setlist", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.dayActionSetlist }, expected: ["ja": "セトリ", "ko": "세트리스트"]))
        s.append(L10nCatalogSample(key: "calendar.day.anniversary_first", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "label=かな カナ1", make: { L10n.Calendar.dayAnniversaryFirst(label: "かな カナ1") }, expected: ["ja": "かな カナ1 (初日)", "ko": "かな カナ1 (첫날)"]))
        s.append(L10nCatalogSample(key: "calendar.day.anniversary_origin", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "year=かな カナ1", make: { L10n.Calendar.dayAnniversaryOrigin(year: "かな カナ1") }, expected: ["ja": "かな カナ1 起点", "ko": "かな カナ1년 시작"]))
        s.append(L10nCatalogSample(key: "calendar.day.anniversary_years", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "years=2026, label=かな カナ2", make: { L10n.Calendar.dayAnniversaryYears(years: 2026, label: "かな カナ2") }, expected: ["ja": "2026周年 ・ かな カナ2", "ko": "2026주년 ・ かな カナ2"]))
        s.append(L10nCatalogSample(key: "calendar.day.birthday", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Calendar.dayBirthday(name: "かな カナ1") }, expected: ["ja": "かな カナ1 誕生日", "ko": "かな カナ1 생일"]))
        s.append(L10nCatalogSample(key: "calendar.day.empty.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.dayEmptyMessage }, expected: ["ja": "この日はライブ・リリース・誕生日の記録がありません", "ko": "이날은 라이브·발매·생일 기록이 없어요"]))
        s.append(L10nCatalogSample(key: "calendar.day.empty.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.dayEmptyTitle }, expected: ["ja": "イベントなし", "ko": "이벤트 없음"]))
        s.append(L10nCatalogSample(key: "calendar.day.event_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Calendar.dayEventCount(count: 1) }, expected: ["ja": "1件のイベント", "ko": "이벤트 1건"]))
        s.append(L10nCatalogSample(key: "calendar.day.event_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Calendar.dayEventCount(count: 3) }, expected: ["ja": "3件のイベント", "ko": "이벤트 3건"]))
        s.append(L10nCatalogSample(key: "calendar.day.event_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Calendar.dayEventCount(count: 1234) }, expected: ["ja": "1,234件のイベント", "ko": "이벤트 1,234건"]))
        s.append(L10nCatalogSample(key: "calendar.day.release_kind", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.dayReleaseKind }, expected: ["ja": "CDリリース", "ko": "CD 발매"]))
        s.append(L10nCatalogSample(key: "calendar.day.release_many", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1, title=かな カナ2", make: { L10n.Calendar.dayReleaseMany(count: 1, title: "かな カナ2") }, expected: ["ja": "1曲リリース: かな カナ2 他", "ko": "1곡 발매: かな カナ2 외"]))
        s.append(L10nCatalogSample(key: "calendar.day.release_many", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3, title=かな カナ2", make: { L10n.Calendar.dayReleaseMany(count: 3, title: "かな カナ2") }, expected: ["ja": "3曲リリース: かな カナ2 他", "ko": "3곡 발매: かな カナ2 외"]))
        s.append(L10nCatalogSample(key: "calendar.day.release_many", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234, title=かな カナ2", make: { L10n.Calendar.dayReleaseMany(count: 1234, title: "かな カナ2") }, expected: ["ja": "1,234曲リリース: かな カナ2 他", "ko": "1,234곡 발매: かな カナ2 외"]))
        s.append(L10nCatalogSample(key: "calendar.day.ticket_deadline", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Calendar.dayTicketDeadline(name: "かな カナ1") }, expected: ["ja": "かな カナ1 ・ 申込締切", "ko": "かな カナ1 ・ 신청 마감"]))
        s.append(L10nCatalogSample(key: "calendar.day.ticket_lottery", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Calendar.dayTicketLottery(name: "かな カナ1") }, expected: ["ja": "かな カナ1 ・ 当落発表", "ko": "かな カナ1 ・ 추첨 결과 발표"]))
        s.append(L10nCatalogSample(key: "calendar.export.action.add", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Calendar.exportActionAdd(name: "かな カナ1") }, expected: ["ja": "「かな カナ1」を追加する", "ko": "‘かな カナ1’ 추가"]))
        s.append(L10nCatalogSample(key: "calendar.export.action.add_again", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.exportActionAddAgain }, expected: ["ja": "もう一度追加", "ko": "다시 추가"]))
        s.append(L10nCatalogSample(key: "calendar.export.added.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Calendar.exportAddedMessage(name: "かな カナ1") }, expected: ["ja": "「かな カナ1」をカレンダーに追加しました。", "ko": "‘かな カナ1’을(를) 캘린더에 추가했어요."]))
        s.append(L10nCatalogSample(key: "calendar.export.added.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.exportAddedTitle }, expected: ["ja": "追加しました", "ko": "추가했어요"]))
        s.append(L10nCatalogSample(key: "calendar.export.already.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Calendar.exportAlreadyMessage(name: "かな カナ1") }, expected: ["ja": "「かな カナ1」はすでにカレンダーに追加されています。", "ko": "‘かな カナ1’은(는) 이미 캘린더에 추가되어 있어요."]))
        s.append(L10nCatalogSample(key: "calendar.export.already.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.exportAlreadyTitle }, expected: ["ja": "追加済み", "ko": "이미 추가됨"]))
        s.append(L10nCatalogSample(key: "calendar.export.denied.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.exportDeniedMessage }, expected: ["ja": "ライブの予定をカレンダーに追加するには、設定アプリでカレンダーへのアクセスを許可してください。", "ko": "라이브 일정을 캘린더에 추가하려면 설정 앱에서 캘린더 접근을 허용해 주세요."]))
        s.append(L10nCatalogSample(key: "calendar.export.denied.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.exportDeniedTitle }, expected: ["ja": "カレンダーへのアクセスが拒否されています", "ko": "캘린더 접근이 거부되어 있어요"]))
        s.append(L10nCatalogSample(key: "calendar.export.load_failed", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.exportLoadFailed }, expected: ["ja": "イベント情報の取得に失敗しました。", "ko": "이벤트 정보를 불러오지 못했어요."]))
        s.append(L10nCatalogSample(key: "calendar.export.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Calendar.exportMessage(name: "かな カナ1") }, expected: ["ja": "「かな カナ1」をデバイスのカレンダーに追加します。", "ko": "‘かな カナ1’을(를) 기기 캘린더에 추가해요."]))
        s.append(L10nCatalogSample(key: "calendar.export.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.exportTitle }, expected: ["ja": "カレンダーに追加", "ko": "캘린더에 추가"]))
        s.append(L10nCatalogSample(key: "calendar.filter.anniversary", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterAnniversary }, expected: ["ja": "記念日", "ko": "기념일"]))
        s.append(L10nCatalogSample(key: "calendar.filter.birthday", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterBirthday }, expected: ["ja": "誕生日", "ko": "생일"]))
        s.append(L10nCatalogSample(key: "calendar.filter.off.a11y", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterOffA11y }, expected: ["ja": "非表示", "ko": "숨김"]))
        s.append(L10nCatalogSample(key: "calendar.filter.on.a11y", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterOnA11y }, expected: ["ja": "表示", "ko": "표시"]))
        s.append(L10nCatalogSample(key: "calendar.filter.personal", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterPersonal }, expected: ["ja": "マイ予定", "ko": "내 일정"]))
        s.append(L10nCatalogSample(key: "calendar.filter.release", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterRelease }, expected: ["ja": "リリース", "ko": "발매"]))
        s.append(L10nCatalogSample(key: "calendar.filter.show", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterShow }, expected: ["ja": "公演", "ko": "공연"]))
        s.append(L10nCatalogSample(key: "calendar.filter.staff", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.filterStaff }, expected: ["ja": "事務員", "ko": "사무원"]))
        s.append(L10nCatalogSample(key: "calendar.full_date", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "year=かな カナ1, month=2026, day=2026", make: { L10n.Calendar.fullDate(year: "かな カナ1", month: 2026, day: 2026) }, expected: ["ja": "かな カナ1年2026月2026日", "ko": "かな カナ1년 2026월 2026일"]))
        s.append(L10nCatalogSample(key: "calendar.mode.month", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.modeMonth }, expected: ["ja": "月", "ko": "월"]))
        s.append(L10nCatalogSample(key: "calendar.mode.week", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.modeWeek }, expected: ["ja": "週", "ko": "주"]))
        s.append(L10nCatalogSample(key: "calendar.month_title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "year=かな カナ1, month=2026", make: { L10n.Calendar.monthTitle(year: "かな カナ1", month: 2026) }, expected: ["ja": "かな カナ1年 2026月", "ko": "かな カナ1년 2026월"]))
        s.append(L10nCatalogSample(key: "calendar.next_day", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.nextDay }, expected: ["ja": "次の日", "ko": "다음 날"]))
        s.append(L10nCatalogSample(key: "calendar.next_month", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.nextMonth }, expected: ["ja": "次の月", "ko": "다음 달"]))
        s.append(L10nCatalogSample(key: "calendar.next_week", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.nextWeek }, expected: ["ja": "次の週", "ko": "다음 주"]))
        s.append(L10nCatalogSample(key: "calendar.on_this_day.action", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.onThisDayAction }, expected: ["ja": "何の日？", "ko": "무슨 날?"]))
        s.append(L10nCatalogSample(key: "calendar.on_this_day.empty.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.onThisDayEmptyMessage }, expected: ["ja": "この日にあった記念日・ライブ・リリースはまだ記録がありません", "ko": "이날의 기념일·라이브·발매 기록이 아직 없어요"]))
        s.append(L10nCatalogSample(key: "calendar.on_this_day.empty.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.onThisDayEmptyTitle }, expected: ["ja": "記録なし", "ko": "기록 없음"]))
        s.append(L10nCatalogSample(key: "calendar.on_this_day.share.a11y", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.onThisDayShareA11y }, expected: ["ja": "この日をシェア", "ko": "이날 공유하기"]))
        s.append(L10nCatalogSample(key: "calendar.on_this_day.share_with_image", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.onThisDayShareWithImage }, expected: ["ja": "画像を付けてシェア", "ko": "이미지와 함께 공유"]))
        s.append(L10nCatalogSample(key: "calendar.on_this_day.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.onThisDayTitle }, expected: ["ja": "何の日", "ko": "무슨 날"]))
        s.append(L10nCatalogSample(key: "calendar.people_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Calendar.peopleCount(count: 1) }, expected: ["ja": "1人", "ko": "1명"]))
        s.append(L10nCatalogSample(key: "calendar.people_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Calendar.peopleCount(count: 3) }, expected: ["ja": "3人", "ko": "3명"]))
        s.append(L10nCatalogSample(key: "calendar.people_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Calendar.peopleCount(count: 1234) }, expected: ["ja": "1,234人", "ko": "1,234명"]))
        s.append(L10nCatalogSample(key: "calendar.personal.all_day", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "date=かな カナ1", make: { L10n.Calendar.personalAllDay(date: "かな カナ1") }, expected: ["ja": "かな カナ1 終日", "ko": "かな カナ1 하루 종일"]))
        s.append(L10nCatalogSample(key: "calendar.personal.all_day_range", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "from=かな カナ1, to=かな カナ2", make: { L10n.Calendar.personalAllDayRange(from: "かな カナ1", to: "かな カナ2") }, expected: ["ja": "かな カナ1 〜 かな カナ2 終日", "ko": "かな カナ1 ~ かな カナ2 하루 종일"]))
        s.append(L10nCatalogSample(key: "calendar.personal.date", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.personalDate }, expected: ["ja": "日時", "ko": "일시"]))
        s.append(L10nCatalogSample(key: "calendar.personal.denied.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.personalDeniedMessage }, expected: ["ja": "マイ予定を重ねて表示するには、設定アプリでカレンダーへの「フルアクセス」を許可してください。", "ko": "내 일정을 함께 보려면 설정 앱에서 캘린더 ‘전체 접근’을 허용해 주세요."]))
        s.append(L10nCatalogSample(key: "calendar.personal.denied.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.personalDeniedTitle }, expected: ["ja": "カレンダーへのアクセスが必要です", "ko": "캘린더 접근 권한이 필요해요"]))
        s.append(L10nCatalogSample(key: "calendar.personal.load_failed", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.personalLoadFailed }, expected: ["ja": "マイ予定を読み込めませんでした", "ko": "내 일정을 불러오지 못했어요"]))
        s.append(L10nCatalogSample(key: "calendar.personal.place", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.personalPlace }, expected: ["ja": "場所", "ko": "장소"]))
        s.append(L10nCatalogSample(key: "calendar.previous_day", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.previousDay }, expected: ["ja": "前の日", "ko": "이전 날"]))
        s.append(L10nCatalogSample(key: "calendar.previous_month", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.previousMonth }, expected: ["ja": "前の月", "ko": "이전 달"]))
        s.append(L10nCatalogSample(key: "calendar.previous_week", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.previousWeek }, expected: ["ja": "前の週", "ko": "이전 주"]))
        s.append(L10nCatalogSample(key: "calendar.selected.empty.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.selectedEmptyTitle }, expected: ["ja": "予定なし", "ko": "일정 없음"]))
        s.append(L10nCatalogSample(key: "calendar.song_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Calendar.songCount(count: 1) }, expected: ["ja": "1曲", "ko": "1곡"]))
        s.append(L10nCatalogSample(key: "calendar.song_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Calendar.songCount(count: 3) }, expected: ["ja": "3曲", "ko": "3곡"]))
        s.append(L10nCatalogSample(key: "calendar.song_count", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Calendar.songCount(count: 1234) }, expected: ["ja": "1,234曲", "ko": "1,234곡"]))
        s.append(L10nCatalogSample(key: "calendar.ticket.archives", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.ticketArchives }, expected: ["ja": "見られるアーカイブ", "ko": "볼 수 있는 아카이브"]))
        s.append(L10nCatalogSample(key: "calendar.ticket.awaiting", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.ticketAwaiting }, expected: ["ja": "結果待ち", "ko": "결과 대기"]))
        s.append(L10nCatalogSample(key: "calendar.ticket.empty.message", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.ticketEmptyMessage }, expected: ["ja": "受付中・これから受付・結果待ち・見られるアーカイブのいずれもありません", "ko": "접수 중·접수 예정·결과 대기·볼 수 있는 아카이브가 모두 없어요"]))
        s.append(L10nCatalogSample(key: "calendar.ticket.empty.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.ticketEmptyTitle }, expected: ["ja": "チケットなし", "ko": "티켓 없음"]))
        s.append(L10nCatalogSample(key: "calendar.ticket.open", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.ticketOpen }, expected: ["ja": "受付中", "ko": "접수 중"]))
        s.append(L10nCatalogSample(key: "calendar.ticket.title", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.ticketTitle }, expected: ["ja": "チケット", "ko": "티켓"]))
        s.append(L10nCatalogSample(key: "calendar.ticket.upcoming", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.ticketUpcoming }, expected: ["ja": "これから受付", "ko": "접수 예정"]))
        s.append(L10nCatalogSample(key: "calendar.today_suffix", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Calendar.todaySuffix }, expected: ["ja": " ・ 今日", "ko": " ・ 오늘"]))
        s.append(L10nCatalogSample(key: "calendar.year_report.a11y", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "year=かな カナ1", make: { L10n.Calendar.yearReportA11y(year: "かな カナ1") }, expected: ["ja": "かな カナ1 年の P 活動報告", "ko": "かな カナ1년 P 활동 보고"]))
        s.append(L10nCatalogSample(key: "calendar.years_ago", table: "Calendar", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "year=かな カナ1, years=2026", make: { L10n.Calendar.yearsAgo(year: "かな カナ1", years: 2026) }, expected: ["ja": "かな カナ1年 ・ 2026年前", "ko": "かな カナ1년 ・ 2026년 전"]))
        return s
    }

    private static func samplesCommon() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "common.action.cancel", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.actionCancel }, expected: ["ja": "キャンセル", "ko": "취소"]))
        s.append(L10nCatalogSample(key: "common.action.close", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.actionClose }, expected: ["ja": "閉じる", "ko": "닫기"]))
        s.append(L10nCatalogSample(key: "common.action.login", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.actionLogin }, expected: ["ja": "ログイン", "ko": "로그인"]))
        s.append(L10nCatalogSample(key: "common.action.open_settings", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.actionOpenSettings }, expected: ["ja": "設定を開く", "ko": "설정 열기"]))
        s.append(L10nCatalogSample(key: "common.action.retry", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.actionRetry }, expected: ["ja": "再試行", "ko": "다시 시도"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.first_person.a11y", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "from=かな カナ1, value=かな カナ2", make: { L10n.Common.callMatrixFirstPersonA11y(from: "かな カナ1", value: "かな カナ2") }, expected: ["ja": "かな カナ1の一人称 かな カナ2", "ko": "かな カナ1의 1인칭 かな カナ2"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.legend.first_person", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.callMatrixLegendFirstPerson }, expected: ["ja": "一人称", "ko": "1인칭"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.legend.selected", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.callMatrixLegendSelected }, expected: ["ja": "選んだ組", "ko": "선택한 두 사람"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.producer.a11y", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.callMatrixProducerA11y }, expected: ["ja": "プロデューサー", "ko": "프로듀서"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.row.a11y", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Common.callMatrixRowA11y(name: "かな カナ1") }, expected: ["ja": "かな カナ1の行", "ko": "かな カナ1 행"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.to_member.a11y", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "from=かな カナ1, to=かな カナ2, value=かな カナ3", make: { L10n.Common.callMatrixToMemberA11y(from: "かな カナ1", to: "かな カナ2", value: "かな カナ3") }, expected: ["ja": "かな カナ1からかな カナ2へ かな カナ3", "ko": "かな カナ1, かな カナ2에게 かな カナ3"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.to_producer.a11y", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "from=かな カナ1, value=かな カナ2", make: { L10n.Common.callMatrixToProducerA11y(from: "かな カナ1", value: "かな カナ2") }, expected: ["ja": "かな カナ1からプロデューサーへ かな カナ2", "ko": "かな カナ1, 프로듀서에게 かな カナ2"]))
        s.append(L10nCatalogSample(key: "common.call_matrix.unregistered.a11y", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.callMatrixUnregisteredA11y }, expected: ["ja": "未登録", "ko": "미등록"]))
        s.append(L10nCatalogSample(key: "common.error.title", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.errorTitle }, expected: ["ja": "エラー", "ko": "오류"]))
        s.append(L10nCatalogSample(key: "common.sign_in_prompt.message", table: "Common", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Common.signInPromptMessage }, expected: ["ja": "投稿・投票にはログインが必要です", "ko": "글을 올리거나 투표하려면 로그인해야 해요"]))
        return s
    }

    private static func samplesEvents() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "events.attendance.all_live", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.attendanceAllLive }, expected: ["ja": "全公演に現地参加", "ko": "모든 공연 현장 참가"]))
        s.append(L10nCatalogSample(key: "events.attendance.footer", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.attendanceFooter }, expected: ["ja": "公演ごとに参加形態を選べます。現地と配信のように複数付けられます（配信・ライブビューイングは開催があった公演のみ）。回収率には現地参加だけが数えられます。", "ko": "공연마다 참가 형태를 고를 수 있어요. 현장과 스트리밍처럼 여러 개를 고를 수도 있어요(스트리밍·라이브 뷰잉은 진행된 공연만). 회수율에는 현장 참가만 집계돼요."]))
        s.append(L10nCatalogSample(key: "events.attendance.per_show", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.attendancePerShow }, expected: ["ja": "公演ごとに選ぶ", "ko": "공연마다 고르기"]))
        s.append(L10nCatalogSample(key: "events.attendance.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.attendanceTitle }, expected: ["ja": "参加した公演", "ko": "참가한 공연"]))
        s.append(L10nCatalogSample(key: "events.cast.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Events.castCount(count: 1) }, expected: ["ja": "1名", "ko": "1명"]))
        s.append(L10nCatalogSample(key: "events.cast.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Events.castCount(count: 3) }, expected: ["ja": "3名", "ko": "3명"]))
        s.append(L10nCatalogSample(key: "events.cast.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Events.castCount(count: 1234) }, expected: ["ja": "1,234名", "ko": "1,234명"]))
        s.append(L10nCatalogSample(key: "events.cast.full", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.castFull }, expected: ["ja": "全員集合！", "ko": "전원 집합!"]))
        s.append(L10nCatalogSample(key: "events.cast.guest", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.castGuest }, expected: ["ja": "ゲスト", "ko": "게스트"]))
        s.append(L10nCatalogSample(key: "events.cast.lead", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.castLead }, expected: ["ja": "主演", "ko": "주연"]))
        s.append(L10nCatalogSample(key: "events.cast.ratio", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "present=2026, all=2026", make: { L10n.Events.castRatio(present: 2026, all: 2026) }, expected: ["ja": "2026/2026 名", "ko": "2026/2026명"]))
        s.append(L10nCatalogSample(key: "events.cast.ratio_total", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "present=2026, all=2026", make: { L10n.Events.castRatioTotal(present: 2026, all: 2026) }, expected: ["ja": "全 2026/2026 名", "ko": "전체 2026/2026명"]))
        s.append(L10nCatalogSample(key: "events.cast.units", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.castUnits }, expected: ["ja": "披露ユニット", "ko": "공연한 유닛"]))
        s.append(L10nCatalogSample(key: "events.costume.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Events.costumeCount(count: 1) }, expected: ["ja": "1 着", "ko": "1벌"]))
        s.append(L10nCatalogSample(key: "events.costume.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Events.costumeCount(count: 3) }, expected: ["ja": "3 着", "ko": "3벌"]))
        s.append(L10nCatalogSample(key: "events.costume.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Events.costumeCount(count: 1234) }, expected: ["ja": "1,234 着", "ko": "1,234벌"]))
        s.append(L10nCatalogSample(key: "events.costume.header", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.costumeHeader }, expected: ["ja": "衣装", "ko": "의상"]))
        s.append(L10nCatalogSample(key: "events.costume.individual", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.costumeIndividual }, expected: ["ja": "個別衣装", "ko": "개별 의상"]))
        s.append(L10nCatalogSample(key: "events.costume.show_count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Events.costumeShowCount(count: 1) }, expected: ["ja": "1 公演で着用", "ko": "1회 공연에서 착용"]))
        s.append(L10nCatalogSample(key: "events.costume.show_count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Events.costumeShowCount(count: 3) }, expected: ["ja": "3 公演で着用", "ko": "3회 공연에서 착용"]))
        s.append(L10nCatalogSample(key: "events.costume.show_count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Events.costumeShowCount(count: 1234) }, expected: ["ja": "1,234 公演で着用", "ko": "1,234회 공연에서 착용"]))
        s.append(L10nCatalogSample(key: "events.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Events.count(count: 1) }, expected: ["ja": "1件", "ko": "1건"]))
        s.append(L10nCatalogSample(key: "events.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Events.count(count: 3) }, expected: ["ja": "3件", "ko": "3건"]))
        s.append(L10nCatalogSample(key: "events.count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Events.count(count: 1234) }, expected: ["ja": "1,234件", "ko": "1,234건"]))
        s.append(L10nCatalogSample(key: "events.credit.footer", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.creditFooter }, expected: ["ja": "名前は、入れた人がマイページで「公演ページに名前を載せる」を選んだときだけ出ます。", "ko": "입력한 사람이 마이페이지에서 ‘공연 페이지에 이름 표시’를 골랐을 때만 이름이 나와요."]))
        s.append(L10nCatalogSample(key: "events.credit.names_and", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "names=かな カナ1, count=1", make: { L10n.Events.creditNamesAnd(names: "かな カナ1", count: 1) }, expected: ["ja": "かな カナ1 ほか 1 人", "ko": "かな カナ1 외 1명"]))
        s.append(L10nCatalogSample(key: "events.credit.names_and", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "names=かな カナ1, count=3", make: { L10n.Events.creditNamesAnd(names: "かな カナ1", count: 3) }, expected: ["ja": "かな カナ1 ほか 3 人", "ko": "かな カナ1 외 3명"]))
        s.append(L10nCatalogSample(key: "events.credit.names_and", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "names=かな カナ1, count=1234", make: { L10n.Events.creditNamesAnd(names: "かな カナ1", count: 1234) }, expected: ["ja": "かな カナ1 ほか 1,234 人", "ko": "かな カナ1 외 1,234명"]))
        s.append(L10nCatalogSample(key: "events.credit.role_lyrics", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.creditRoleLyrics }, expected: ["ja": "歌詞入力", "ko": "가사 입력"]))
        s.append(L10nCatalogSample(key: "events.credit.role_performers", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.creditRolePerformers }, expected: ["ja": "歌唱者", "ko": "가창자"]))
        s.append(L10nCatalogSample(key: "events.credit.role_setlist", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.creditRoleSetlist }, expected: ["ja": "セトリ入力", "ko": "세트리스트 입력"]))
        s.append(L10nCatalogSample(key: "events.credit.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.creditTitle }, expected: ["ja": "このセトリを入れた人", "ko": "이 세트리스트를 입력한 사람"]))
        s.append(L10nCatalogSample(key: "events.credit.unnamed", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Events.creditUnnamed(count: 1) }, expected: ["ja": "1 人", "ko": "1명"]))
        s.append(L10nCatalogSample(key: "events.credit.unnamed", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Events.creditUnnamed(count: 3) }, expected: ["ja": "3 人", "ko": "3명"]))
        s.append(L10nCatalogSample(key: "events.credit.unnamed", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Events.creditUnnamed(count: 1234) }, expected: ["ja": "1,234 人", "ko": "1,234명"]))
        s.append(L10nCatalogSample(key: "events.filter.attended", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.filterAttended }, expected: ["ja": "参加済み", "ko": "참가함"]))
        s.append(L10nCatalogSample(key: "events.filter.clear", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.filterClear }, expected: ["ja": "フィルタを解除", "ko": "필터 해제"]))
        s.append(L10nCatalogSample(key: "events.filter.excluded", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "kind=かな カナ1", make: { L10n.Events.filterExcluded(kind: "かな カナ1") }, expected: ["ja": "除外: かな カナ1", "ko": "제외: かな カナ1"]))
        s.append(L10nCatalogSample(key: "events.filter.favorite", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.filterFavorite }, expected: ["ja": "お気に入り", "ko": "즐겨찾기"]))
        s.append(L10nCatalogSample(key: "events.filter.has_note", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.filterHasNote }, expected: ["ja": "メモあり", "ko": "메모 있음"]))
        s.append(L10nCatalogSample(key: "events.filter.not_attended", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.filterNotAttended }, expected: ["ja": "未参加", "ko": "미참가"]))
        s.append(L10nCatalogSample(key: "events.info.brand", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoBrand }, expected: ["ja": "ブランド", "ko": "브랜드"]))
        s.append(L10nCatalogSample(key: "events.info.capacity", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoCapacity }, expected: ["ja": "キャパ", "ko": "수용 인원"]))
        s.append(L10nCatalogSample(key: "events.info.capacity_value", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=かな カナ1", make: { L10n.Events.infoCapacityValue(count: "かな カナ1") }, expected: ["ja": "かな カナ1人", "ko": "かな カナ1명"]))
        s.append(L10nCatalogSample(key: "events.info.cast", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoCast }, expected: ["ja": "キャスト", "ko": "출연자"]))
        s.append(L10nCatalogSample(key: "events.info.date", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoDate }, expected: ["ja": "日付", "ko": "날짜"]))
        s.append(L10nCatalogSample(key: "events.info.lottery_result", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "date=かな カナ1", make: { L10n.Events.infoLotteryResult(date: "かな カナ1") }, expected: ["ja": "当落発表 かな カナ1", "ko": "추첨 결과 발표 かな カナ1"]))
        s.append(L10nCatalogSample(key: "events.info.open_official_ticket", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoOpenOfficialTicket }, expected: ["ja": "公式チケットページを開く", "ko": "공식 티켓 페이지 열기"]))
        s.append(L10nCatalogSample(key: "events.info.open_sale", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoOpenSale }, expected: ["ja": "申込ページを開く", "ko": "신청 페이지 열기"]))
        s.append(L10nCatalogSample(key: "events.info.owns_disc", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoOwnsDisc }, expected: ["ja": "このライブの円盤を持っている", "ko": "이 라이브의 영상 디스크가 있어요"]))
        s.append(L10nCatalogSample(key: "events.info.price_estimated", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoPriceEstimated }, expected: ["ja": "推定含む", "ko": "추정 포함"]))
        s.append(L10nCatalogSample(key: "events.info.record_add", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoRecordAdd }, expected: ["ja": "申込を記録", "ko": "신청 기록하기"]))
        s.append(L10nCatalogSample(key: "events.info.record_change", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoRecordChange }, expected: ["ja": "記録を変える", "ko": "기록 바꾸기"]))
        s.append(L10nCatalogSample(key: "events.info.record_remove", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoRecordRemove }, expected: ["ja": "記録を外す", "ko": "기록 지우기"]))
        s.append(L10nCatalogSample(key: "events.info.sale_target", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "shows=かな カナ1", make: { L10n.Events.infoSaleTarget(shows: "かな カナ1") }, expected: ["ja": "対象: かな カナ1", "ko": "대상: かな カナ1"]))
        s.append(L10nCatalogSample(key: "events.info.sales", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoSales }, expected: ["ja": "チケット受付", "ko": "티켓 접수"]))
        s.append(L10nCatalogSample(key: "events.info.sales_add", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoSalesAdd }, expected: ["ja": "受付を追加", "ko": "접수 추가"]))
        s.append(L10nCatalogSample(key: "events.info.sales_empty", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoSalesEmpty }, expected: ["ja": "チケット受付は未登録です", "ko": "등록된 티켓 접수가 없어요"]))
        s.append(L10nCatalogSample(key: "events.info.stream", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoStream }, expected: ["ja": "配信", "ko": "스트리밍"]))
        s.append(L10nCatalogSample(key: "events.info.ticket_estimated", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1", make: { L10n.Events.infoTicketEstimated(name: "かな カナ1") }, expected: ["ja": "かな カナ1 (推定)", "ko": "かな カナ1 (추정)"]))
        s.append(L10nCatalogSample(key: "events.info.total_songs", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoTotalSongs }, expected: ["ja": "曲（延べ）", "ko": "곡(누적)"]))
        s.append(L10nCatalogSample(key: "events.info.unique_songs", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoUniqueSongs }, expected: ["ja": "ユニーク曲", "ko": "곡 종류"]))
        s.append(L10nCatalogSample(key: "events.info.venue", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoVenue }, expected: ["ja": "会場", "ko": "공연장"]))
        s.append(L10nCatalogSample(key: "events.info.year", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.infoYear }, expected: ["ja": "年度", "ko": "연도"]))
        s.append(L10nCatalogSample(key: "events.info.year_value", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "year=かな カナ1", make: { L10n.Events.infoYearValue(year: "かな カナ1") }, expected: ["ja": "かな カナ1年", "ko": "かな カナ1년"]))
        s.append(L10nCatalogSample(key: "events.list.add", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listAdd }, expected: ["ja": "イベントを追加", "ko": "이벤트 추가"]))
        s.append(L10nCatalogSample(key: "events.list.collapse", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listCollapse }, expected: ["ja": "畳む", "ko": "접기"]))
        s.append(L10nCatalogSample(key: "events.list.filter_empty.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listFilterEmptyMessage }, expected: ["ja": "フィルタ条件に合うライブが見つかりませんでした。", "ko": "필터 조건에 맞는 라이브를 찾지 못했어요."]))
        s.append(L10nCatalogSample(key: "events.list.more_archives", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listMoreArchives }, expected: ["ja": "ほかのアーカイブ", "ko": "다른 아카이브"]))
        s.append(L10nCatalogSample(key: "events.list.more_sales", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listMoreSales }, expected: ["ja": "ほかの受付", "ko": "다른 접수"]))
        s.append(L10nCatalogSample(key: "events.list.open_sales", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listOpenSales }, expected: ["ja": "受付中のチケット", "ko": "접수 중인 티켓"]))
        s.append(L10nCatalogSample(key: "events.list.past", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listPast }, expected: ["ja": "開催済み", "ko": "지난 라이브"]))
        s.append(L10nCatalogSample(key: "events.list.past_empty.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listPastEmptyMessage }, expected: ["ja": "開催済みのライブはまだ登録されていません。", "ko": "지난 라이브가 아직 등록되지 않았어요."]))
        s.append(L10nCatalogSample(key: "events.list.past_empty.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listPastEmptyTitle }, expected: ["ja": "開催済みのライブがありません", "ko": "지난 라이브가 없어요"]))
        s.append(L10nCatalogSample(key: "events.list.search_empty.action", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listSearchEmptyAction }, expected: ["ja": "絞り込みを解除", "ko": "필터 해제"]))
        s.append(L10nCatalogSample(key: "events.list.search_empty.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "query=かな カナ1", make: { L10n.Events.listSearchEmptyMessage(query: "かな カナ1") }, expected: ["ja": "「かな カナ1」に一致するライブがありません", "ko": "“かな カナ1”에 해당하는 라이브가 없어요"]))
        s.append(L10nCatalogSample(key: "events.list.search_empty.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listSearchEmptyTitle }, expected: ["ja": "絞り込み結果がありません", "ko": "필터 결과가 없어요"]))
        s.append(L10nCatalogSample(key: "events.list.search_prompt", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listSearchPrompt }, expected: ["ja": "ライブ名・会場", "ko": "라이브 이름·공연장"]))
        s.append(L10nCatalogSample(key: "events.list.upcoming", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listUpcoming }, expected: ["ja": "今後の予定", "ko": "예정"]))
        s.append(L10nCatalogSample(key: "events.list.upcoming_empty.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listUpcomingEmptyMessage }, expected: ["ja": "現在、登録されている今後のライブはありません。「開催済み」タブもご確認ください。", "ko": "지금 등록된 예정 라이브가 없어요. ‘지난 라이브’ 탭도 확인해 주세요."]))
        s.append(L10nCatalogSample(key: "events.list.upcoming_empty.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.listUpcomingEmptyTitle }, expected: ["ja": "今後の予定はありません", "ko": "예정된 라이브가 없어요"]))
        s.append(L10nCatalogSample(key: "events.menu.add_show", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuAddShow }, expected: ["ja": "公演を追加", "ko": "공연 추가"]))
        s.append(L10nCatalogSample(key: "events.menu.apple_music", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuAppleMusic }, expected: ["ja": "Apple Musicプレイリストに追加", "ko": "Apple Music 플레이리스트에 추가"]))
        s.append(L10nCatalogSample(key: "events.menu.copy_name", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuCopyName }, expected: ["ja": "ライブ名をコピー", "ko": "라이브 이름 복사"]))
        s.append(L10nCatalogSample(key: "events.menu.display", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuDisplay }, expected: ["ja": "表示", "ko": "표시"]))
        s.append(L10nCatalogSample(key: "events.menu.edit_event", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuEditEvent }, expected: ["ja": "ライブを編集", "ko": "라이브 편집"]))
        s.append(L10nCatalogSample(key: "events.menu.edit_setlist", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuEditSetlist }, expected: ["ja": "セトリを編集", "ko": "세트리스트 편집"]))
        s.append(L10nCatalogSample(key: "events.menu.edit_show", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuEditShow }, expected: ["ja": "公演を編集", "ko": "공연 편집"]))
        s.append(L10nCatalogSample(key: "events.menu.event_history", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuEventHistory }, expected: ["ja": "ライブの編集履歴", "ko": "라이브 편집 기록"]))
        s.append(L10nCatalogSample(key: "events.menu.make_poll", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuMakePoll }, expected: ["ja": "この公演の披露で投票を作る", "ko": "이 공연의 무대로 투표 만들기"]))
        s.append(L10nCatalogSample(key: "events.menu.open_official", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuOpenOfficial }, expected: ["ja": "公式ページを開く", "ko": "공식 페이지 열기"]))
        s.append(L10nCatalogSample(key: "events.menu.play_previews", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuPlayPreviews }, expected: ["ja": "全曲プレビュー再生", "ko": "모든 곡 미리 듣기"]))
        s.append(L10nCatalogSample(key: "events.menu.setlist_history", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuSetlistHistory }, expected: ["ja": "セトリの編集履歴", "ko": "세트리스트 편집 기록"]))
        s.append(L10nCatalogSample(key: "events.menu.setlist_image", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuSetlistImage }, expected: ["ja": "セトリ画像", "ko": "세트리스트 이미지"]))
        s.append(L10nCatalogSample(key: "events.menu.share_link", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuShareLink }, expected: ["ja": "リンクをシェア", "ko": "링크 공유하기"]))
        s.append(L10nCatalogSample(key: "events.menu.share_show", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuShareShow }, expected: ["ja": "この公演をシェア", "ko": "이 공연 공유하기"]))
        s.append(L10nCatalogSample(key: "events.menu.spotify", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuSpotify }, expected: ["ja": "Spotifyプレイリストに追加", "ko": "Spotify 플레이리스트에 추가"]))
        s.append(L10nCatalogSample(key: "events.menu.stop", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.menuStop }, expected: ["ja": "再生停止", "ko": "재생 중지"]))
        s.append(L10nCatalogSample(key: "events.page.add_setlist", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageAddSetlist }, expected: ["ja": "セトリを追加", "ko": "세트리스트 추가"]))
        s.append(L10nCatalogSample(key: "events.page.before_show.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageBeforeShowMessage }, expected: ["ja": "セトリは公演後に登録されます", "ko": "세트리스트는 공연 후에 등록돼요"]))
        s.append(L10nCatalogSample(key: "events.page.before_show.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageBeforeShowTitle }, expected: ["ja": "公演前です", "ko": "공연 전이에요"]))
        s.append(L10nCatalogSample(key: "events.page.no_cast.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageNoCastMessage }, expected: ["ja": "セトリ・出演者が登録されると表示されます", "ko": "세트리스트나 출연자가 등록되면 표시돼요"]))
        s.append(L10nCatalogSample(key: "events.page.no_cast.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageNoCastTitle }, expected: ["ja": "出演情報がありません", "ko": "출연 정보가 없어요"]))
        s.append(L10nCatalogSample(key: "events.page.no_setlist.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageNoSetlistMessage }, expected: ["ja": "このライブのセトリはまだ登録されていません。ログインして編集に参加できます", "ko": "이 라이브의 세트리스트가 아직 등록되지 않았어요. 로그인하면 함께 편집할 수 있어요"]))
        s.append(L10nCatalogSample(key: "events.page.no_setlist.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageNoSetlistTitle }, expected: ["ja": "セトリ未登録", "ko": "세트리스트 미등록"]))
        s.append(L10nCatalogSample(key: "events.page.no_show.message", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageNoShowMessage }, expected: ["ja": "「追加」から公演を登録できます", "ko": "‘추가’에서 공연을 등록할 수 있어요"]))
        s.append(L10nCatalogSample(key: "events.page.no_show.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.pageNoShowTitle }, expected: ["ja": "公演がまだありません", "ko": "아직 공연이 없어요"]))
        s.append(L10nCatalogSample(key: "events.playlist.created", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1, count=1", make: { L10n.Events.playlistCreated(name: "かな カナ1", count: 1) }, expected: ["ja": "「かな カナ1」プレイリストを作成しました（1曲）", "ko": "‘かな カナ1’ 플레이리스트를 만들었어요(1곡)"]))
        s.append(L10nCatalogSample(key: "events.playlist.created", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1, count=3", make: { L10n.Events.playlistCreated(name: "かな カナ1", count: 3) }, expected: ["ja": "「かな カナ1」プレイリストを作成しました（3曲）", "ko": "‘かな カナ1’ 플레이리스트를 만들었어요(3곡)"]))
        s.append(L10nCatalogSample(key: "events.playlist.created", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "name=かな カナ1, count=1234", make: { L10n.Events.playlistCreated(name: "かな カナ1", count: 1234) }, expected: ["ja": "「かな カナ1」プレイリストを作成しました（1,234曲）", "ko": "‘かな カナ1’ 플레이리스트를 만들었어요(1,234곡)"]))
        s.append(L10nCatalogSample(key: "events.playlist.creating", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.playlistCreating }, expected: ["ja": "プレイリスト作成中…", "ko": "플레이리스트 만드는 중…"]))
        s.append(L10nCatalogSample(key: "events.playlist.description", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.playlistDescription }, expected: ["ja": "アイドルライブDB から作成", "ko": "아이돌 라이브 DB에서 만듦"]))
        s.append(L10nCatalogSample(key: "events.playlist.failed", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "reason=かな カナ1", make: { L10n.Events.playlistFailed(reason: "かな カナ1") }, expected: ["ja": "プレイリスト作成に失敗しました: かな カナ1", "ko": "플레이리스트를 만들지 못했어요: かな カナ1"]))
        s.append(L10nCatalogSample(key: "events.playlist.need_subscription", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.playlistNeedSubscription }, expected: ["ja": "Apple Musicのサブスクリプションが必要です", "ko": "Apple Music 구독이 필요해요"]))
        s.append(L10nCatalogSample(key: "events.playlist.no_songs", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.playlistNoSongs }, expected: ["ja": "Apple Music IDが登録されている曲がありません", "ko": "Apple Music ID가 등록된 곡이 없어요"]))
        s.append(L10nCatalogSample(key: "events.playlist.progress", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "done=2026, all=2026", make: { L10n.Events.playlistProgress(done: 2026, all: 2026) }, expected: ["ja": "プレイリスト作成中… 2026/2026", "ko": "플레이리스트 만드는 중… 2026/2026"]))
        s.append(L10nCatalogSample(key: "events.playlist.title", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.playlistTitle }, expected: ["ja": "プレイリスト", "ko": "플레이리스트"]))
        s.append(L10nCatalogSample(key: "events.releases.add.a11y", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "title=かな カナ1", make: { L10n.Events.releasesAddA11y(title: "かな カナ1") }, expected: ["ja": "かな カナ1 を所有に追加", "ko": "かな カナ1 소장에 추가"]))
        s.append(L10nCatalogSample(key: "events.releases.buy", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.releasesBuy }, expected: ["ja": "購入ページ", "ko": "구매 페이지"]))
        s.append(L10nCatalogSample(key: "events.releases.footer", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.releasesFooter }, expected: ["ja": "持っている円盤に印を付けられます。", "ko": "가지고 있는 디스크를 표시할 수 있어요."]))
        s.append(L10nCatalogSample(key: "events.releases.header", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.releasesHeader }, expected: ["ja": "映像円盤", "ko": "영상 디스크"]))
        s.append(L10nCatalogSample(key: "events.releases.not_owned", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.releasesNotOwned }, expected: ["ja": "未所有", "ko": "미소장"]))
        s.append(L10nCatalogSample(key: "events.releases.owned", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.releasesOwned }, expected: ["ja": "所有", "ko": "소장"]))
        s.append(L10nCatalogSample(key: "events.releases.owned_ratio", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "owned=2026, all=2026", make: { L10n.Events.releasesOwnedRatio(owned: 2026, all: 2026) }, expected: ["ja": "2026/2026 所有", "ko": "2026/2026 소장"]))
        s.append(L10nCatalogSample(key: "events.releases.remove.a11y", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "title=かな カナ1", make: { L10n.Events.releasesRemoveA11y(title: "かな カナ1") }, expected: ["ja": "かな カナ1 を所有から外す", "ko": "かな カナ1 소장 해제"]))
        s.append(L10nCatalogSample(key: "events.report.edit", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.reportEdit }, expected: ["ja": "直す", "ko": "수정"]))
        s.append(L10nCatalogSample(key: "events.report.mine", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.reportMine }, expected: ["ja": "自分の参戦レポ", "ko": "내 참전 후기"]))
        s.append(L10nCatalogSample(key: "events.report.open_failed", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.reportOpenFailed }, expected: ["ja": "開けませんでした", "ko": "열지 못했어요"]))
        s.append(L10nCatalogSample(key: "events.report.others", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.reportOthers }, expected: ["ja": "みんなの参戦レポ", "ko": "모두의 참전 후기"]))
        s.append(L10nCatalogSample(key: "events.report.show_all", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.reportShowAll }, expected: ["ja": "すべて見る", "ko": "모두 보기"]))
        s.append(L10nCatalogSample(key: "events.report.write", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.reportWrite }, expected: ["ja": "参戦レポを書く", "ko": "참전 후기 쓰기"]))
        s.append(L10nCatalogSample(key: "events.setlist.all_cast", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.setlistAllCast }, expected: ["ja": "全員", "ko": "전원"]))
        s.append(L10nCatalogSample(key: "events.setlist.glowsticks", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.setlistGlowsticks }, expected: ["ja": "折ったサイリウムの本数", "ko": "꺾은 사이리움 개수"]))
        s.append(L10nCatalogSample(key: "events.setlist.main_section", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.setlistMainSection }, expected: ["ja": "本編", "ko": "본편"]))
        s.append(L10nCatalogSample(key: "events.setlist.make_card", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.setlistMakeCard }, expected: ["ja": "感想カードを作る", "ko": "감상 카드 만들기"]))
        s.append(L10nCatalogSample(key: "events.setlist.view_list", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.setlistViewList }, expected: ["ja": "一覧", "ko": "목록"]))
        s.append(L10nCatalogSample(key: "events.setlist.view_matrix", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.setlistViewMatrix }, expected: ["ja": "歌唱表", "ko": "가창표"]))
        s.append(L10nCatalogSample(key: "events.show_count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Events.showCount(count: 1) }, expected: ["ja": "1公演", "ko": "공연 1회"]))
        s.append(L10nCatalogSample(key: "events.show_count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Events.showCount(count: 3) }, expected: ["ja": "3公演", "ko": "공연 3회"]))
        s.append(L10nCatalogSample(key: "events.show_count", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Events.showCount(count: 1234) }, expected: ["ja": "1,234公演", "ko": "공연 1,234회"]))
        s.append(L10nCatalogSample(key: "events.write.attendance", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.writeAttendance }, expected: ["ja": "参加の記録", "ko": "참가 기록"]))
        s.append(L10nCatalogSample(key: "events.write.favorite", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.writeFavorite }, expected: ["ja": "お気に入りの記録", "ko": "즐겨찾기 기록"]))
        s.append(L10nCatalogSample(key: "events.write.owned", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.writeOwned }, expected: ["ja": "所有の記録", "ko": "소장 기록"]))
        s.append(L10nCatalogSample(key: "events.write.owned_disc", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.writeOwnedDisc }, expected: ["ja": "円盤の記録", "ko": "영상 디스크 기록"]))
        s.append(L10nCatalogSample(key: "events.write.seat", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.writeSeat }, expected: ["ja": "座席の記録", "ko": "좌석 기록"]))
        s.append(L10nCatalogSample(key: "events.write.seen", table: "Events", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Events.writeSeen }, expected: ["ja": "見た記録", "ko": "관람 기록"]))
        return s
    }

    private static func samplesI18n() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "i18n.language_tag", table: "I18n", bundles: ["app", "widget"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.I18n.languageTag }, expected: ["ja": "ja", "ko": "ko"]))
        return s
    }

    private static func samplesIdols() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "idols.gallery.action.add", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.galleryActionAdd }, expected: ["ja": "追加", "ko": "추가"]))
        s.append(L10nCatalogSample(key: "idols.gallery.action.delete", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.galleryActionDelete }, expected: ["ja": "削除", "ko": "삭제"]))
        s.append(L10nCatalogSample(key: "idols.gallery.action.set_primary_label", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "label=かな カナ1", make: { L10n.Idols.galleryActionSetPrimaryLabel(label: "かな カナ1") }, expected: ["ja": "かな カナ1にする", "ko": "かな カナ1 설정"]))
        s.append(L10nCatalogSample(key: "idols.gallery.empty_hint_label", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "label=かな カナ1", make: { L10n.Idols.galleryEmptyHintLabel(label: "かな カナ1") }, expected: ["ja": "画像を追加すると、先頭の1枚がかな カナ1になります。", "ko": "이미지를 추가하면 첫 번째 이미지를 かな カナ1에 사용해요."]))
        s.append(L10nCatalogSample(key: "idols.gallery.empty_hint_widget_label", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "label=かな カナ1", make: { L10n.Idols.galleryEmptyHintWidgetLabel(label: "かな カナ1") }, expected: ["ja": "画像を追加すると、先頭の1枚がかな カナ1になります。ホーム画面ウィジェットにも使えます。", "ko": "이미지를 추가하면 첫 번째 이미지를 かな カナ1에 사용해요. 홈 화면 위젯에도 쓸 수 있어요."]))
        s.append(L10nCatalogSample(key: "idols.gallery.header", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.galleryHeader }, expected: ["ja": "ギャラリー", "ko": "갤러리"]))
        s.append(L10nCatalogSample(key: "idols.gallery.long_press_hint_label", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "label=かな カナ1", make: { L10n.Idols.galleryLongPressHintLabel(label: "かな カナ1") }, expected: ["ja": "長押しでかな カナ1に設定・削除できます。", "ko": "길게 눌러 かな カナ1 설정·삭제를 할 수 있어요."]))
        s.append(L10nCatalogSample(key: "idols.gallery.long_press_hint_widget_label", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "label=かな カナ1", make: { L10n.Idols.galleryLongPressHintWidgetLabel(label: "かな カナ1") }, expected: ["ja": "長押しでかな カナ1設定・ウィジェットのスライドショー対象を切り替えられます。", "ko": "길게 눌러 かな カナ1 설정·위젯 슬라이드쇼 대상을 바꿀 수 있어요."]))
        s.append(L10nCatalogSample(key: "idols.gallery.primary_badge", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.galleryPrimaryBadge }, expected: ["ja": "アイコン", "ko": "아이콘"]))
        s.append(L10nCatalogSample(key: "idols.gallery.slideshow.add", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.gallerySlideshowAdd }, expected: ["ja": "スライドショーに入れる", "ko": "슬라이드쇼에 넣기"]))
        s.append(L10nCatalogSample(key: "idols.gallery.slideshow.excluded.a11y", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.gallerySlideshowExcludedA11y }, expected: ["ja": "スライドショー対象外", "ko": "슬라이드쇼 제외됨"]))
        s.append(L10nCatalogSample(key: "idols.gallery.slideshow.remove", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.gallerySlideshowRemove }, expected: ["ja": "スライドショーから外す", "ko": "슬라이드쇼에서 빼기"]))
        s.append(L10nCatalogSample(key: "idols.list.tab.idols", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.listTabIdols }, expected: ["ja": "アイドル", "ko": "아이돌"]))
        s.append(L10nCatalogSample(key: "idols.list.tab.units", table: "Idols", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Idols.listTabUnits }, expected: ["ja": "ユニット", "ko": "유닛"]))
        return s
    }

    private static func samplesNav() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "nav.destination.call_guide", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationCallGuide }, expected: ["ja": "コールガイド", "ko": "콜 가이드"]))
        s.append(L10nCatalogSample(key: "nav.destination.chat", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationChat }, expected: ["ja": "チャット", "ko": "채팅"]))
        s.append(L10nCatalogSample(key: "nav.destination.community_activity", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationCommunityActivity }, expected: ["ja": "みんなの動き", "ko": "모두의 활동"]))
        s.append(L10nCatalogSample(key: "nav.destination.events", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationEvents }, expected: ["ja": "ライブ", "ko": "라이브"]))
        s.append(L10nCatalogSample(key: "nav.destination.games", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationGames }, expected: ["ja": "クイズ・ゲーム", "ko": "퀴즈·게임"]))
        s.append(L10nCatalogSample(key: "nav.destination.idols", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationIdols }, expected: ["ja": "アイドル", "ko": "아이돌"]))
        s.append(L10nCatalogSample(key: "nav.destination.polls", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationPolls }, expected: ["ja": "みんなの投票", "ko": "모두의 투표"]))
        s.append(L10nCatalogSample(key: "nav.destination.produce", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationProduce }, expected: ["ja": "Pデスク", "ko": "P 데스크"]))
        s.append(L10nCatalogSample(key: "nav.destination.schedule", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationSchedule }, expected: ["ja": "スケジュール", "ko": "스케줄"]))
        s.append(L10nCatalogSample(key: "nav.destination.songs", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationSongs }, expected: ["ja": "楽曲", "ko": "곡"]))
        s.append(L10nCatalogSample(key: "nav.destination.stats", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationStats }, expected: ["ja": "調べる", "ko": "찾아보기"]))
        s.append(L10nCatalogSample(key: "nav.destination.tag_activity", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationTagActivity }, expected: ["ja": "タグの動き", "ko": "태그 동향"]))
        s.append(L10nCatalogSample(key: "nav.destination.timeline", table: "Nav", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Nav.destinationTimeline }, expected: ["ja": "年表", "ko": "연표"]))
        return s
    }

    private static func samplesPolls() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "polls.subject.action.create", table: "Polls", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Polls.subjectActionCreate }, expected: ["ja": "お題", "ko": "주제"]))
        s.append(L10nCatalogSample(key: "polls.subject.count", table: "Polls", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Polls.subjectCount(count: 1) }, expected: ["ja": "1件", "ko": "1건"]))
        s.append(L10nCatalogSample(key: "polls.subject.count", table: "Polls", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Polls.subjectCount(count: 3) }, expected: ["ja": "3件", "ko": "3건"]))
        s.append(L10nCatalogSample(key: "polls.subject.count", table: "Polls", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Polls.subjectCount(count: 1234) }, expected: ["ja": "1,234件", "ko": "1,234건"]))
        s.append(L10nCatalogSample(key: "polls.subject.empty.message", table: "Polls", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Polls.subjectEmptyMessage }, expected: ["ja": "「＋ お題」から最初のお題を作れます。", "ko": "“+ 주제”에서 첫 주제를 만들 수 있어요."]))
        s.append(L10nCatalogSample(key: "polls.subject.empty.title", table: "Polls", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Polls.subjectEmptyTitle }, expected: ["ja": "まだお題がありません", "ko": "아직 주제가 없어요"]))
        s.append(L10nCatalogSample(key: "polls.subject.title", table: "Polls", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Polls.subjectTitle }, expected: ["ja": "このお題", "ko": "관련 주제"]))
        return s
    }

    private static func samplesSearch() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "search.cross_tab.count", table: "Search", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "tab=かな カナ1, count=2026", make: { L10n.Search.crossTabCount(tab: "かな カナ1", count: 2026) }, expected: ["ja": "かな カナ1に 2026", "ko": "かな カナ1 2026"]))
        return s
    }

    private static func samplesUnits() -> [L10nCatalogSample] {
        var s: [L10nCatalogSample] = []
        s.append(L10nCatalogSample(key: "units.detail.calls.direction", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailCallsDirection }, expected: ["ja": "行の人 → 列の人", "ko": "왼쪽 사람 → 위쪽 사람"]))
        s.append(L10nCatalogSample(key: "units.detail.calls.header", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailCallsHeader }, expected: ["ja": "誰が誰をどう呼ぶか", "ko": "누가 누구를 어떻게 부르는지"]))
        s.append(L10nCatalogSample(key: "units.detail.calls.source", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailCallsSource }, expected: ["ja": "呼び方はニコニコ大百科の呼称表・im@sparql (MIT License) などから。", "ko": "호칭 출처: 니코니코 대백과의 호칭표, im@sparql (MIT License) 등"]))
        s.append(L10nCatalogSample(key: "units.detail.community.login_prompt", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailCommunityLoginPrompt }, expected: ["ja": "タグ付け・投票にはログインが必要です", "ko": "태그를 달거나 투표하려면 로그인해야 해요"]))
        s.append(L10nCatalogSample(key: "units.detail.copy.name", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailCopyName }, expected: ["ja": "ユニット名をコピー", "ko": "유닛 이름 복사"]))
        s.append(L10nCatalogSample(key: "units.detail.copy.name_alt", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailCopyNameAlt }, expected: ["ja": "別名をコピー", "ko": "다른 이름 복사"]))
        s.append(L10nCatalogSample(key: "units.detail.load_error.message", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailLoadErrorMessage }, expected: ["ja": "読み込みに失敗しました。通信状況を確認してもう一度お試しください。", "ko": "불러오지 못했어요. 통신 상태를 확인하고 다시 시도해 주세요."]))
        s.append(L10nCatalogSample(key: "units.detail.load_error.title", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailLoadErrorTitle }, expected: ["ja": "読み込みに失敗しました", "ko": "불러오지 못했어요"]))
        s.append(L10nCatalogSample(key: "units.detail.members.empty.message", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailMembersEmptyMessage }, expected: ["ja": "メンバー情報はまだ登録されていません。", "ko": "멤버 정보가 아직 등록되지 않았어요."]))
        s.append(L10nCatalogSample(key: "units.detail.members.empty.title", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailMembersEmptyTitle }, expected: ["ja": "メンバーがいません", "ko": "멤버가 없어요"]))
        s.append(L10nCatalogSample(key: "units.detail.members.header", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailMembersHeader }, expected: ["ja": "メンバー", "ko": "멤버"]))
        s.append(L10nCatalogSample(key: "units.detail.personal_tags.action.remove", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailPersonalTagsActionRemove }, expected: ["ja": "マイタグを削除", "ko": "마이 태그 삭제"]))
        s.append(L10nCatalogSample(key: "units.detail.personal_tags.add.a11y", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailPersonalTagsAddA11y }, expected: ["ja": "マイタグを追加", "ko": "마이 태그 추가"]))
        s.append(L10nCatalogSample(key: "units.detail.personal_tags.caption", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailPersonalTagsCaption }, expected: ["ja": "自分だけに表示されます (コミュニティには公開されません)", "ko": "나에게만 보여요 (커뮤니티에는 공개되지 않아요)"]))
        s.append(L10nCatalogSample(key: "units.detail.personal_tags.header", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailPersonalTagsHeader }, expected: ["ja": "マイタグ", "ko": "마이 태그"]))
        s.append(L10nCatalogSample(key: "units.detail.personal_tags.placeholder", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailPersonalTagsPlaceholder }, expected: ["ja": "マイタグを追加 (例: 聞いた)", "ko": "마이 태그 추가 (예: 들었음)"]))
        s.append(L10nCatalogSample(key: "units.detail.similar.caption", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailSimilarCaption }, expected: ["ja": "つけられたタグが似ているユニット", "ko": "달린 태그가 비슷한 유닛"]))
        s.append(L10nCatalogSample(key: "units.detail.similar.header", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailSimilarHeader }, expected: ["ja": "タグが似ているユニット", "ko": "태그가 비슷한 유닛"]))
        s.append(L10nCatalogSample(key: "units.detail.similar.shared_tags", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Units.detailSimilarSharedTags(count: 1) }, expected: ["ja": "タグ1個一致", "ko": "태그 1개 일치"]))
        s.append(L10nCatalogSample(key: "units.detail.similar.shared_tags", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Units.detailSimilarSharedTags(count: 3) }, expected: ["ja": "タグ3個一致", "ko": "태그 3개 일치"]))
        s.append(L10nCatalogSample(key: "units.detail.similar.shared_tags", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Units.detailSimilarSharedTags(count: 1234) }, expected: ["ja": "タグ1,234個一致", "ko": "태그 1,234개 일치"]))
        s.append(L10nCatalogSample(key: "units.detail.songs.collected", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailSongsCollected }, expected: ["ja": "回収済", "ko": "회수함"]))
        s.append(L10nCatalogSample(key: "units.detail.songs.empty.message", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailSongsEmptyMessage }, expected: ["ja": "このユニットの楽曲情報はまだ登録されていません。", "ko": "이 유닛의 곡 정보가 아직 등록되지 않았어요."]))
        s.append(L10nCatalogSample(key: "units.detail.songs.empty.title", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailSongsEmptyTitle }, expected: ["ja": "楽曲がありません", "ko": "곡이 없어요"]))
        s.append(L10nCatalogSample(key: "units.detail.songs.header", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailSongsHeader }, expected: ["ja": "楽曲", "ko": "곡"]))
        s.append(L10nCatalogSample(key: "units.detail.tab.calls", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTabCalls }, expected: ["ja": "呼称表", "ko": "호칭표"]))
        s.append(L10nCatalogSample(key: "units.detail.tab.community", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTabCommunity }, expected: ["ja": "コミュニティ", "ko": "커뮤니티"]))
        s.append(L10nCatalogSample(key: "units.detail.tab.members", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTabMembers }, expected: ["ja": "メンバー", "ko": "멤버"]))
        s.append(L10nCatalogSample(key: "units.detail.tab.songs", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTabSongs }, expected: ["ja": "楽曲", "ko": "곡"]))
        s.append(L10nCatalogSample(key: "units.detail.tags.action.add", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTagsActionAdd }, expected: ["ja": "タグを追加", "ko": "태그 추가"]))
        s.append(L10nCatalogSample(key: "units.detail.tags.action.remove", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTagsActionRemove }, expected: ["ja": "タグを外す", "ko": "태그 해제"]))
        s.append(L10nCatalogSample(key: "units.detail.tags.action.show_detail", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTagsActionShowDetail }, expected: ["ja": "タグ詳細を見る", "ko": "태그 상세 보기"]))
        s.append(L10nCatalogSample(key: "units.detail.tags.add_button", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTagsAddButton }, expected: ["ja": "タグ", "ko": "태그"]))
        s.append(L10nCatalogSample(key: "units.detail.tags.empty.message", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTagsEmptyMessage }, expected: ["ja": "このユニットを一言で表すタグを付けてみませんか？", "ko": "이 유닛을 한마디로 표현하는 태그를 달아 볼까요?"]))
        s.append(L10nCatalogSample(key: "units.detail.tags.empty.title", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTagsEmptyTitle }, expected: ["ja": "タグはまだありません", "ko": "아직 태그가 없어요"]))
        s.append(L10nCatalogSample(key: "units.detail.tags.header", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.detailTagsHeader }, expected: ["ja": "タグ", "ko": "태그"]))
        s.append(L10nCatalogSample(key: "units.list.brand_count", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1", make: { L10n.Units.listBrandCount(count: 1) }, expected: ["ja": "1組", "ko": "1팀"]))
        s.append(L10nCatalogSample(key: "units.list.brand_count", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=3", make: { L10n.Units.listBrandCount(count: 3) }, expected: ["ja": "3組", "ko": "3팀"]))
        s.append(L10nCatalogSample(key: "units.list.brand_count", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "count=1234", make: { L10n.Units.listBrandCount(count: 1234) }, expected: ["ja": "1,234組", "ko": "1,234팀"]))
        s.append(L10nCatalogSample(key: "units.list.empty.message", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listEmptyMessage }, expected: ["ja": "登録されているユニットがまだありません。", "ko": "등록된 유닛이 아직 없어요."]))
        s.append(L10nCatalogSample(key: "units.list.empty.title", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listEmptyTitle }, expected: ["ja": "ユニットがありません", "ko": "유닛이 없어요"]))
        s.append(L10nCatalogSample(key: "units.list.filter_empty.action.clear", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listFilterEmptyActionClear }, expected: ["ja": "絞り込みを解除", "ko": "찾기 해제"]))
        s.append(L10nCatalogSample(key: "units.list.filter_empty.message", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "query=かな カナ1", make: { L10n.Units.listFilterEmptyMessage(query: "かな カナ1") }, expected: ["ja": "「かな カナ1」に一致するユニットがありません", "ko": "“かな カナ1”에 해당하는 유닛이 없어요"]))
        s.append(L10nCatalogSample(key: "units.list.filter_empty.title", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listFilterEmptyTitle }, expected: ["ja": "絞り込み結果がありません", "ko": "찾기 결과가 없어요"]))
        s.append(L10nCatalogSample(key: "units.list.search_field.prompt", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listSearchFieldPrompt }, expected: ["ja": "ユニット名", "ko": "유닛 이름"]))
        s.append(L10nCatalogSample(key: "units.list.title", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listTitle }, expected: ["ja": "ユニット", "ko": "유닛"]))
        s.append(L10nCatalogSample(key: "units.list.view_mode.grid.a11y", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listViewModeGridA11y }, expected: ["ja": "グリッド表示", "ko": "그리드로 보기"]))
        s.append(L10nCatalogSample(key: "units.list.view_mode.list.a11y", table: "Units", bundles: ["app"], languagesWithValue: ["ja", "ko"], args: "", make: { L10n.Units.listViewModeListA11y }, expected: ["ja": "リスト表示", "ko": "목록으로 보기"]))
        return s
    }
}
