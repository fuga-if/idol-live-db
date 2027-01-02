import SwiftUI
import XCTest
@testable import ImasLiveDB

/// お題の結果のシェア画像を実際に描く。画像はテストの結果に添える (目で見比べるため)。
/// 絵は色の四角で代える (アイドルの画像・ジャケットはリポジトリに置かない)。
@MainActor
final class PollSharePosterTests: XCTestCase {
    private struct Entry {
        let id: String
        let votes: UInt32
        var brand = "ml"
        var color = "#274079"
        var hasImage = true
        var pair: [String] = []
    }

    private func type() throws -> DailyPollTypesetter {
        try XCTUnwrap(PollSharePoster.bundledType(), "書体 (LINE Seed JP) がアプリに入っていない")
    }

    private func picture(_ hex: String) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 200, height: 260)).image { context in
            UIColor(Color(hexString: hex)).setFill()
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 260))
            UIColor.white.withAlphaComponent(0.55).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 50, y: 30, width: 100, height: 100))
            context.cgContext.fillEllipse(in: CGRect(x: 25, y: 140, width: 150, height: 180))
        }
    }

    private func items(_ entries: [Entry]) -> [String: PollResultShareItem] {
        Dictionary(entries.map { entry in
            var item = PollResultShareItem(name: entry.id, seed: entry.color,
                                           image: entry.hasImage && entry.pair.isEmpty ? picture(entry.color) : nil)
            let pairBrands = entry.brand.components(separatedBy: "|")
            item.partners = entry.pair.enumerated().map {
                PollResultShareItem(name: $0.element, seed: entry.color, image: entry.hasImage ? picture(entry.color) : nil,
                                    brandId: pairBrands.count > 1 ? pairBrands[$0.offset] : entry.brand)
            }
            return (entry.id, item)
        }, uniquingKeysWith: { a, _ in a })
    }

    private func set(_ entries: [Entry], title: String, target: PollCardTarget, comments: PollShareComments? = nil) -> PollShareSet {
        pollShareSet(input: PollShareSetInput(
            card: PollResultCardInput(title: title, target: target, isActive: false, endsAtEpochMs: 1_798_729_200_000,
                                      nowEpochMs: 1_798_729_200_000, tzOffsetSeconds: 32_400, totalVotes: nil,
                                      entries: entries.map { PollCardEntryInput(entityId: $0.id, voteCount: $0.votes) }),
            entryBrands: entries.map { PollEntryBrand(entityId: $0.id, brandIds: $0.brand.components(separatedBy: "|")) },
            brandOrder: brands.map(\.brandId), brandNames: brands, scopeBrandIds: [], comments: comments))
    }

    private let brands = [("765as", "765AS"), ("876", "876"), ("cg", "シンデレラ"), ("ml", "ミリオン"), ("sidem", "SideM"),
                          ("sc", "シャイニーカラーズ"), ("gakuen", "学マス")]
        .map { BrandShortName(brandId: $0.0, shortName: $0.1) }

    private let people: [Entry] = [
        Entry(id: "桜守歌織", votes: 11), Entry(id: "高垣楓", votes: 9, brand: "cg", color: "#47D7AC"),
        Entry(id: "水嶋咲", votes: 8, brand: "sidem", color: "#FA7EB4"),
        Entry(id: "音無小鳥", votes: 7, brand: "765as", color: "#FFF98E", hasImage: false),
        Entry(id: "秋月涼", votes: 6, brand: "sidem", color: "#B2D468"), Entry(id: "倉本千奈", votes: 6, brand: "gakuen", color: "#F8AC5E"),
        Entry(id: "馬場このみ", votes: 4, color: "#F1BECB"), Entry(id: "桑山千雪", votes: 4, brand: "sc", color: "#FBFAFA"),
        Entry(id: "北村想楽", votes: 4, brand: "sidem", color: "#3F7735"), Entry(id: "安部菜々", votes: 3, brand: "cg", color: "#EF4A81"),
        Entry(id: "灯里愛夏", votes: 3, brand: "876", color: "#E85786"),
    ]

    private func subject(_ name: String) -> PollShareSubject {
        PollShareSubject(imprint: "", item: PollResultShareItem(name: name, seed: nil, image: picture("#3A806E")))
    }

    /// 組の画像を全部描いて、幅と高さ・地が塗れていることを見る。
    @discardableResult
    private func draw(_ name: String, _ set: PollShareSet, _ entries: [Entry], subject: PollShareSubject? = nil,
                      keys: Set<String>? = nil, items given: [String: PollResultShareItem]? = nil) throws -> [String: UIImage] {
        let type = try self.type()
        let items = given ?? self.items(entries)
        var out: [String: UIImage] = [:]
        for image in set.images where keys?.contains(image.key) ?? true {
            let poster = PollSharePoster(image: image, items: items, subject: subject,
                                         winner: set.images.first?.card.podium.first?.entityId, type: type)
            let drawn = poster.render()
            XCTAssertEqual(drawn.size.width, PollSharePoster.width, name)
            XCTAssertTrue(PollSharePoster.heights.contains(drawn.size.height), "\(name) \(image.key): \(drawn.size.height)")
            let attachment = XCTAttachment(image: drawn)
            attachment.name = "シェア_\(name)_\(image.label)"
            attachment.lifetime = .keepAlways
            add(attachment)
            out[image.key] = drawn
        }
        return out
    }

    private func comments(_ bodies: [(String, String)], total: UInt32 = 12) -> PollShareComments {
        PollShareComments(items: bodies.enumerated().map {
            PollCardComment(body: $0.element.0, authorName: "見本の名前\($0.offset + 1)", entityId: $0.element.1)
        }, total: total)
    }

    func testDrawsEveryImageOfAnIdolPoll() throws {
        let set = self.set(people, title: "カバーして欲しいアイドル", target: .idol, comments: comments([
            ("落ちサビの息づかいで泣きました。次のツアーでも聴きたいです", "桜守歌織"), ("大人っぽい声で聴いてみたい", "高垣楓"),
            ("この曲の振り付けが似合うのは咲ちゃんだと思うので、いつか一緒のステージで見られたらうれしいです", "水嶋咲"),
        ]))
        XCTAssertEqual(set.images.prefix(4).map(\.key), ["all", "brand_tops", "brands", "comments"])
        try draw("アイドル", set, people, subject: subject("メタモルフォーゼ"))
        // 主役の無いお題・コメント 1 件・票の同じ 1 位。
        var tied = people
        tied[9] = Entry(id: "安部菜々", votes: 9, brand: "cg", color: "#EF4A81")
        tied.sort { $0.votes > $1.votes }
        try draw("主役なし", self.set(tied, title: "見た目がカッコいいと思うアイドル", target: .idol,
                                  comments: comments([("いちばん好きな曲を歌ってほしい", "桜守歌織")], total: 1)),
                 tied, keys: ["all", "brand_tops", "comments"])
    }

    func testDrawsPairsSideBySide() throws {
        let names = [("桜守歌織", "馬場このみ", "ml"), ("高垣楓", "安部菜々", "cg"), ("水嶋咲", "秋月涼", "sidem"), ("花海咲季", "倉本千奈", "gakuen"),
                     ("桑山千雪", "大崎甘奈", "sc"), ("天海春香", "如月千早", "765as"), ("エミリー スチュアート", "ロコ", "ml"),
                     ("アナスタシア", "新田美波", "cg"), ("葛城リーリヤ", "紫雲清夏", "gakuen"), ("天道輝", "桜庭薫", "sidem")]
        let pairs = names.enumerated().map { index, pair in
            Entry(id: "\(pair.0) × \(pair.1)", votes: UInt32(12 - index), brand: pair.2,
                  color: people[index].color, hasImage: index != 3, pair: [pair.0, pair.1])
        }
        try draw("ペア", set(pairs, title: "見てみたい2人", target: .pair, comments: comments([
            ("並んだ時の声の重なりを一度聴いてみたいです", pairs[0].id), ("衣装の話で盛り上がりそう", pairs[1].id),
        ])), pairs, keys: ["all", "brand_tops", "brands", "comments", "ml"])
        try draw("ペア3組", set(Array(pairs.prefix(3)), title: "見てみたい2人", target: .pair), pairs, keys: ["all", "brand_tops"])
    }

    /// ユニットは全員の顔を並べる。2 人から 52 人まで混ざっても、決まった高さに収まる。
    func testDrawsEveryMemberOfAUnit() throws {
        let units: [(name: String, count: Int, brand: String)] = [
            ("アンティーカ", 5, "sc"), ("放課後クライマックスガールズ", 5, "sc"), ("竜宮小町", 3, "765as"), ("765MillionStars", 52, "ml"),
            ("LiPPS", 5, "cg"), ("シーズ", 2, "sc"), ("THE IDOLM@STER BRILLIANT STARS", 18, "sc"), ("Starlight Melody", 13, "ml"),
            ("DRAMATIC STARS", 3, "sidem"), ("Re;IRIS", 3, "gakuen"),
        ]
        let entries = units.enumerated().map { index, unit in
            Entry(id: unit.name, votes: UInt32(24 - index * 2), brand: unit.brand, color: people[index].color)
        }
        let faces = people.map { picture($0.color) }
        var items: [String: PollResultShareItem] = [:]
        for (index, unit) in units.enumerated() {
            var item = PollResultShareItem(name: unit.name, seed: entries[index].color)
            item.members = (0..<unit.count).map { i in
                let person = i % people.count
                // 写真のある人と無い人が混ざる。
                return PollResultShareItem(name: people[person].id, seed: people[person].color, image: i % 4 == 3 ? nil : faces[person])
            }
            items[unit.name] = item
        }
        let comments = self.comments([("全員の声が重なる所が好きです", units[0].name), ("この人数でそろうのがすごい", units[3].name)])
        let subject = PollShareSubject(imprint: "", item: try XCTUnwrap(items["アンティーカ"]))
        try draw("ユニット", set(entries, title: "ライブで見たいユニット", target: .unit, comments: comments), entries, subject: subject, items: items)
        try draw("ユニット3組", set(Array(entries.prefix(3)), title: "ライブで見たいユニット", target: .unit), entries, items: items)
        // 同じブランドの 1 位が 2 組。
        let tied = entries.enumerated().map { index, entry in
            index == 1 ? Entry(id: entry.id, votes: entries[0].votes, brand: entry.brand, color: entry.color) : entry
        }
        try draw("ユニット同票", set(tied, title: "ライブで見たいユニット", target: .unit), tied, keys: ["brand_tops"], items: items)
        try draw("ユニット3組同票", set(Array(tied.prefix(3)), title: "ライブで見たいユニット", target: .unit), tied, keys: ["brand_tops"], items: items)
    }

    /// ブランドをまたぐペアが両方のブランドに出ても、決まった高さに収まる (「なんか似てる2人」の上位と同じ並び)。
    func testDrawsCrossBrandPairs() throws {
        let names = [("氷渡香名江", "樋口円香", "gakuen|sc", "#00E0B8"), ("幽谷霧子", "浅倉透", "sc|sc", "#5AB9F5"),
                     ("芹沢あさひ", "牙崎漣", "sc|sidem", "#F30100"), ("如月千早", "月村手毬", "765as|gakuen", "#2743D2"),
                     ("木村夏樹", "ジュリア", "cg|ml", "#767676"), ("倉本千奈", "ピエール", "gakuen|sidem", "#F68B1F"),
                     ("久川凪", "真壁瑞希", "cg|ml", "#F06292"), ("レトラ", "ジュリア", "876|ml", "#D5F02A"),
                     ("梅木音葉", "都築圭", "cg|sidem", "#62C6B0"), ("灯里愛夏", "松田亜利沙", "876|ml", "#E85786")]
        let pairs = names.enumerated().map { index, pair in
            Entry(id: "\(pair.0) × \(pair.1)", votes: UInt32(12 - index), brand: pair.2, color: pair.3, pair: [pair.0, pair.1])
        }
        let set = self.set(pairs, title: "なんか似てる2人", target: .pair)
        XCTAssertEqual(set.images.map(\.key), ["all", "brand_tops", "brands", "765as", "876", "cg", "ml", "sidem", "sc", "gakuen"])
        try draw("またぐペア", set, pairs)
    }

    /// 長い名前・書体に無い字・少ない件数・全員同票でも、決まった高さに収まる。
    func testFitsLongNamesAndExtremeCounts() throws {
        let songs = ["お願い！シンデレラ", "仮装狂騒曲 (原口沙輔 Remix)", "Spread the Wings!!", "M@STERPIECE", "虹になれ", "初", "Brand New Theater!",
                     "いつだって僕らは", "グッドサイン (馬場このみ Ver.)", "-LEGNE- 仇なす剣 光の旋律"]
            .enumerated().map { Entry(id: $0.element, votes: UInt32(31 - $0.offset), color: people[$0.offset].color) }
        try draw("曲", set(songs, title: "ライブの最後に聴きたい曲", target: .song), songs)

        let lives = ["学園アイドルマスター LIVE TOUR -標- Kアリーナ横浜公演 FINAL", "THE IDOLM@STER CINDERELLA GIRLS 10th ANNIVERSARY M@GICAL WONDERLAND TOUR!!!",
                     "ミリシタ 10th ANNIVERSARY LIVE DAY2", "아이돌마스터 밀리언 라이브! in 韓国 ★♥︎😀", "MOTTO ANISONG FESTIVAL 2018 世纪剧场"]
            .enumerated().map { Entry(id: $0.element, votes: UInt32(1_200 - $0.offset), hasImage: false) }
        try draw("ライブ", set(lives, title: "今年いちばんのライブ", target: .event), lives)

        let long = String(repeating: "とても長いお題の題名", count: 8)
        try draw("長い題", set(people, title: long, target: .idol, comments: comments((0..<5).map { _ in
            (String(repeating: "長いコメントです。", count: 11), "桜守歌織")
        })), people, subject: subject("THE IDOLM@STER CINDERELLA GIRLS 10th ANNIVERSARY M@GICAL WONDERLAND TOUR!!!"))

        let same = people.map { Entry(id: $0.id, votes: 1, brand: $0.brand, color: $0.color) }
        try draw("全員同票", set(same, title: "カバーして欲しいアイドル", target: .idol), same, subject: subject("メタモルフォーゼ"))
        try draw("1人", set(Array(people.prefix(1)), title: "カバーして欲しいアイドル", target: .idol), people)
    }
}
