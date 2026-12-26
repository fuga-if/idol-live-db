import UIKit
import XCTest
@testable import ImasLiveDB

/// 歌詞カードの読み取りを、文字を描いた画像で通しで確かめる (Vision の枠の向きの変換 + コアの並べ直し)。
final class LyricsCardOCRTests: XCTestCase {

    /// 白地に黒で、横書きの行を上から描く。`nil` の行は空けるだけ (まとまりの切れ目)。
    private func card(_ lines: [String?]) -> UIImage {
        let size = CGSize(width: 1200, height: 160 * lines.count + 120)
        return UIGraphicsImageRenderer(size: size, format: {
            let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f
        }()).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 64, weight: .medium), .foregroundColor: UIColor.black,
            ]
            for (i, line) in lines.enumerated() {
                guard let line else { continue }
                (line as NSString).draw(at: CGPoint(x: 80, y: 60 + i * 110), withAttributes: attrs)
            }
        }
    }

    func testHorizontalCardIsReadTopToBottomWithParagraphBreak() async {
        let text = await LyricsCardOCR.read([card(["きらめくステージ", "走り出そう", nil, nil, "夢のその先へ"])]).text
        XCTAssertEqual(text, "きらめくステージ\n走り出そう\n\n夢のその先へ")
    }

    // 見本の字は、字の形だけでは読みが決まらないものを避ける。どちらに読むかは端末で変わり
    // (CI のシミュレータでは通るが実機で落ちる)、ここで確かめたいアプリの処理と関係が無い。
    // - 英字の後ろに 1 字だけ置いた「へ」は波線と同じ形で、実機の Vision は「～」と読んだ。
    // - システムフォントの「I」の後ろに「l」が続くと「H」と見分けがつかず、「I love」を「Hove」と読んだ
    //   (「Hove」は辞書にある語なので英語で読み直しても戻らない)。
    // 2026-12-20 に iPhone 15 Pro で、拡大の倍率を変えても読みがばらばらに入れ替わるのを確かめた。

    func testEnglishWordsAreReadAsWords() async {
        let reading = await LyricsCardOCR.read([card(["We love you", "Shining stage"])])
        XCTAssertEqual(reading.text, "We love you\nShining stage")
        XCTAssertEqual(reading.doubtfulLines, [])
    }

    /// 英単語の混じる行を英語だけで読み直すと日本語が落ちる。混じる行は読み直さない。
    func testMixedLineKeepsJapanese() async {
        let reading = await LyricsCardOCR.read([card(["きらめく Stage で歌う"])])
        XCTAssertTrue(reading.text.contains("きらめく"), reading.text)
        XCTAssertTrue(reading.text.contains("歌う"), reading.text)
    }

    func testBlankImageReadsNothing() async {
        let text = await LyricsCardOCR.read([card([nil, nil])]).text
        XCTAssertEqual(text, "")
    }
}
