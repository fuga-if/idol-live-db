# 製品の前提

アイドルライブDB (コードでの名前は ImasLiveDB) が誰のための何で、何をしないか。

## 作業を始める前に (クラウドの Claude 向け)

`CLAUDE.md` は `.gitignore` 済みで clone に入らない。代わりに次の順で読む。

1. この文書と、確かめ方の [`.claude/skills/verify/SKILL.md`](../.claude/skills/verify/SKILL.md)
2. 触る場所の設計: iOS [`ARCHITECTURE.md`](ARCHITECTURE.md) / [Android](ARCHITECTURE-android.md) / [Worker](ARCHITECTURE-worker.md) / [Web](ARCHITECTURE-web.md) / [公開データ API](ARCHITECTURE-data-api.md)
3. 画面と文言なら [`DESIGN_SYSTEM.md`](DESIGN_SYSTEM.md) (§0 の作り方、§14 の早見表、§16 の文言)
4. 認証・投稿・歌詞・鍵・費用に触るなら [`SECURITY.md`](SECURITY.md)

- 枝は `develop` から切る。決まりは [README](../README.md) の「開発フロー」。`main` には入れない。
- `develop` への push は Web 版を自動で公開する。対象は `web/`・`imas-core/`・`imas-text-fold/`・`db/master.sql` など (`.github/workflows/web-deploy.yml` の `paths`)。push の前に、公開してよい中身かを確かめる。
- `imas-live-api` と `imas-data-api` のデプロイはオーナーだけが行う。一度に全部へは出さず、割合を分けて段階的に出す。公開済みの古いアプリも同じ API を使っているため、応答のキー・ステータス・`Cache-Control` の変化はそのまま不具合になる。

## 誰のどんな場面のためか

- アイドルマスターのライブに行く・配信で見るファンが、公演・セトリ・曲・アイドルを引き、自分の参加と「聴けた曲」を残す。
- 次のライブの前に予習し、会場でコールガイドを開き、終わったあとにセトリを見返す。
- 同じファン同士で、お題の投票・タグ・コールガイド・ノートを書き足す。
- データを使いたい開発者が、公開リポジトリ・公開データ API・MCP サーバから同じデータを引く。

非公式のファンメイドで、公式とは関係がない。

## 大事にする体験

- 「次のライブ」と「参加の記録」を最優先で見せること (`DESIGN_SYSTEM.md` §1)。
- 記録として信頼できること。事実は公式の出典で確かめ、予想・機械予測は見た目を分けて % を付ける。
- 利用者の記録 (担当・参加・お気に入り・メモ) を失わないこと。端末の DB の変更は追加だけにする (`CONTRIBUTING.md` §5)。

## やらないこと

- キャラクター画像・公式ロゴの収録、ジャケット画像の同梱 (`CONTRIBUTING.md` §2)
- アプリ名・表示に「アイマス」「アイドルマスター」などの固有名称を入れること (同上)
- 歌詞をまとめて取れる口を作ること ([`JASRAC.md`](JASRAC.md) §0)
- お題のコメントへの返信・@・DM (`POLL-COMMENTS.md`。足すなら届出が要るかを先に確かめる)
- サーバから LLM を呼ぶこと (`ARCHITECTURE-mcp.md` §1)
- Web に担当・タグ付け・編集などの書き込みを足すこと。Web はマスタの閲覧・検索・共有のためにある。例外はノート (`/notes/`) とお題 (`/polls/`) だけ (`ARCHITECTURE-web.md` §1〜§2)

## お金の決まり

- 広告も課金も入れない (`CONTRIBUTING.md` §1)。入れると歌詞の許諾が商用配信に変わり、許諾番号と報告の形式も変わる。NexTone の許諾もアプリ内課金が無いことが前提になっている (`JASRAC.md` §0・§1)。
- Cloudflare は Workers Paid の月 5 ドルに収める。超える請求は出さない (`imas-live-api/README.md`「料金プラン」)。
- Web のマスタのページは静的に焼き、閲覧で Worker も D1 も動かさない (`ARCHITECTURE-web.md` §2)。

## データの決まり

- マスタの基準は CloudKit、投票・タグなどの集計の基準は Worker の D1。集計を CloudKit に寄せ直さない (README「データソースは 2 系統」)。
- 「何を出すか・どう並べるか・どう照合するか」は共有コア `imas-core` (Rust) に 1 か所だけ書き、Swift・Kotlin・TypeScript に写さない。
- 一般の利用者によるマスタの修正は、その場で反映せず修正リクエスト (GitHub の Issue) に回す (`imas-live-api/src/edits.ts`・`edit_requests.ts`)。

## 迷ったときの決め方

1. 許諾と版権に反するなら作らない。
2. 事実が確かめられなければ推測で埋めず、空のままにする (`CONTRIBUTING.md` §4)。
3. 規則を書く場所に迷ったらコアに置く。
4. iOS と Android は同じ形にする。片方だけなら PR にそう書く (`CONTRIBUTING.md` §3)。
5. 言葉はファンの言い方に合わせる。担当・オリメン・披露・回収・現地 (`DESIGN_SYSTEM.md` §1・§16)。
