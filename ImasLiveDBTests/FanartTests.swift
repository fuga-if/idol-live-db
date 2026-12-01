import UIKit
import XCTest
@testable import ImasLiveDB

/// ファンアートの応答の読み方と、投稿する絵の描き直し (規則そのもののテストはコアの `domain::fanart`)。
final class FanartTests: XCTestCase {
    private func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }

    func testListResponseDecodesFromServerShape() throws {
        let json = #"""
        {"fanarts":[{"id":"f1","title":null,"caption":"ひとこと","source_url":"https://x.com/a/status/1",
          "width":1600,"height":2048,"thumb_width":500,"thumb_height":640,
          "thumb_url":"https://api.example/fanart/f1/image?size=thumb","image_url":"https://api.example/fanart/f1/image?size=full",
          "artist":{"id":"a1","name":"はるかぜ"},"idol_ids":["765as_天海春香"],"song_ids":[],"show_ids":["sh_1"],
          "like_count":3,"published_at":"2026-11-30 12:00:00","created_at":"2026-11-30 11:59:00"}],
         "total":1,"next":null}
        """#
        let page = try decoder().decode(FanartPage.self, from: Data(json.utf8))
        let f = try XCTUnwrap(page.fanarts.first)
        XCTAssertEqual(page.total, 1)
        XCTAssertNil(page.next)
        XCTAssertEqual(f.sourceUrl, "https://x.com/a/status/1")
        XCTAssertEqual(f.artist?.name, "はるかぜ")
        XCTAssertNil(f.artist?.xUrl)
        XCTAssertEqual(f.idolIds, ["765as_天海春香"])
        XCTAssertEqual(f.aspect, 640.0 / 500.0, accuracy: 0.0001)
        XCTAssertNil(f.status)
    }

    func testMyArtistAndStatusDecode() throws {
        let artist = try decoder().decode(FanartMyArtist.self, from: Data(#"""
        {"id":"a1","name":"ふが","pixiv_url":"https://www.pixiv.net/users/1","x_url":null,"trusted":false}
        """#.utf8))
        XCTAssertEqual(artist.pixivUrl, "https://www.pixiv.net/users/1")
        XCTAssertFalse(artist.trusted)
    }

    private func jpeg(width: Int, height: Int) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        }
        return image.jpegData(compressionQuality: 0.9)!
    }

    func testPrepareRedrawsToPlannedSizes() throws {
        let prepared = try FanartImagePrep.prepare(jpeg(width: 3000, height: 2000))
        XCTAssertEqual(prepared.thumbWidth, 640)
        XCTAssertEqual(Double(prepared.thumbHeight), 427, accuracy: 1)
        let full = try XCTUnwrap(UIImage(data: prepared.image))
        XCTAssertEqual(Int(full.size.width * full.scale), 2048)
        XCTAssertEqual(prepared.dhash?.count, 16)
        XCTAssertLessThanOrEqual(prepared.thumb.count, 512 * 1024)
    }

    func testPrepareRejectsTinyImages() {
        XCTAssertThrowsError(try FanartImagePrep.prepare(jpeg(width: 200, height: 200)))
    }
}
