import SwiftUI

// ImasArticleProse — 記事 (用語辞典) の本文。小見出し・段落・箇条書きと、アプリ内リンク。
// 百科事典の読み物の形: 面に入れず紙面に刷り、小見出しは墨の太い罫で区切って行間を広く取る。
//
// 本文の読み方はコア (`articleBlocks`) が決め、ここは描くだけ。リンクは色を付けず、
// 墨の点線の下線で示す (色はペンライトの用途に取っておく。DESIGN_SYSTEM §1-3)。
// 押されたリンクは `onLink(kind, id, text)` で呼び出し側へ返す。

struct ImasArticleProse: View {
    let blocks: [ArticleBlockView]
    let onLink: (_ kind: String, _ id: String, _ text: String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .heading(let text):
                    // 百科事典の小見出し: 太字の下に墨の太い罫 (本文の区切りがひと目で分かる)。
                    VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                        Text(text)
                            .imasText(.cardTitle)
                            .accessibilityAddTraits(.isHeader)
                        Rectangle().fill(DS.ink).frame(height: 2)
                    }
                    .padding(.top, DS.Space.gapLoose)
                case .paragraph(let runs):
                    Text(attributed(runs))
                        .imasText(.body)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                case .bullets(let items):
                    VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .firstTextBaseline, spacing: DS.Space.gap) {
                                Text("・").imasText(.body)
                                Text(attributed(item))
                                    .imasText(.body)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == Self.scheme,
                  let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
                  let kind = items.first(where: { $0.name == "kind" })?.value,
                  let id = items.first(where: { $0.name == "id" })?.value
            else { return .discarded }
            onLink(kind, id, items.first(where: { $0.name == "text" })?.value ?? id)
            return .handled
        })
    }

    private static let scheme = "imasarticle"

    private func attributed(_ runs: [ArticleRunView]) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            if let kind = run.linkKind, let id = run.linkId {
                var c = URLComponents()
                c.scheme = Self.scheme
                c.host = "link"
                c.queryItems = [.init(name: "kind", value: kind), .init(name: "id", value: id), .init(name: "text", value: run.text)]
                piece.link = c.url
                piece.foregroundColor = DS.ink
                piece.underlineStyle = Text.LineStyle(pattern: .dot, color: DS.ink3)
            }
            out += piece
        }
        return out
    }
}
