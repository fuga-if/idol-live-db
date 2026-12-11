/**
 * ノートの見たまま編集面 (アプリの WKWebView と同じ 1 枚)。Web の書く画面 (/notes/write/) が iframe で読む。
 *
 * 実体は ImasLiveDB/Resources/ArticleEditor/note_editor.html (アプリと Web で 1 つ)。インラインの
 * script/style を持つので、サイトの CSP のままでは動かない。Worker が /notes/write/editor/ で
 * この面だけ専用の CSP を付けて返す (worker/index.ts の editorPage)。
 */
import html from "../../../ImasLiveDB/Resources/ArticleEditor/note_editor.html?raw";

export function GET(): Response {
  return new Response(html, { headers: { "Content-Type": "text/html; charset=utf-8" } });
}
