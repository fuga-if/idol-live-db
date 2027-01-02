// @ts-nocheck
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { initWasm, Resvg } from "@resvg/resvg-wasm";
import { it } from "vitest";
import { POLL_FONT, pollCardSvg, pollPostSvg } from "../worker/poll-og";
const t=Date.UTC(2027,0,1,14,59)/1000;
const I=(...z:any[])=>{const [name,votes,color,label]=z;return ({name,votes,color,stamps:[{label:label??name,color}]})};
const P=(...z:any[])=>{const [a,b,votes,ca,cb,la,lb]=z;return ({name:`${a} × ${b}`,votes,color:ca,stamps:[{label:la,color:ca},{label:lb,color:cb}]})};
const S=(...z:any[])=>{const [name,votes,color='#F34F6D']=z;return ({name,votes,color})};
const base:any={title:'カバーして欲しいアイドル',description:null,subject:null,scopeNote:'',endsAt:t,open:true,hidden:false,entryCount:24,totalVotes:90,asOf:t-3*86400};
const C:Record<string,any>={
idol:{...base,subject:'メタモルフォーゼ',description:'この曲が似合うと思うアイドルに投票してください。ソロでも、ユニットの代表としてでも大丈夫です。',entries:[I('桜守歌織',11,'#274079','歌織'),I('高垣楓',9,'#47D7AC','楓'),I('水嶋咲',8,'#FA7EB4','咲'),I('音無小鳥',7,'#FFF98E','小鳥'),I('秋月涼',6,'#B2D468','涼'),I('倉本千奈',6,'#F8AC5E','千奈')]},
pair:{...base,subject:'THE IDOLM@STER MILLION LIVE! 9thLIVE ChoruSp@rkle!! DAY2',title:'この公演で見たかったペアは？',scopeNote:'ミリオンライブ！限定',entries:[P('エミリー スチュアート','白石紬',21,'#554171','#EBE1FF','エミリー','紬'),P('周防桃子','馬場このみ',18,'#EFB864','#F1BECB','桃子','このみ'),P('ロコ','伴田路子',12,'#FFF03C','#FFF03C','ロコ','路子'),P('最上静香','春日未来',9,'#6495CF','#EA5B76','静香','未来'),P('天空橋朋花','田中琴葉',8,'#BEE3E3','#92CFBB','朋花','琴葉'),P('ジュリア','真壁瑞希',7,'#D7385F','#99B7DC','ジュリア','瑞希')]},
song:{...base,title:'寒いときに聞くと元気が出る曲',scopeNote:'学マス以外',entries:[S('仮装狂騒曲',31),S('M@STERPIECE',22),S('Thank You!',20),S('ラブ・ボディーソニック',18),S('流れ星キセキ -シンデレラガールズスターライトステージ-',16),S('ハッピーミルフィーユ',9)]},
live:{...base,title:'もう一度見たいライブは？',open:false,entries:[S('THE IDOLM@STER CINDERELLA GIRLS 7thLIVE TOUR Special 3chord♪ Funky Dancing! DAY1',31,'#2681C8'),S('THE IDOLM@STER SHINY COLORS 6thLIVE TOUR Come and Unite! Brilliant Blooming 横浜公演 DAY2',22),S('MOIW2023 DAY1',20),S('315プロダクション プロデューサーミーティング 2023',18),S('学園アイドルマスター 1st LIVE TOUR -標 / H.I.F CARAVAN- DAY1',16),S('ミリオン10th Act-4 DAY2',9)]},
two:{...base,entries:[S('READY!!',2),S('自分REST@RT',1)],entryCount:2,totalVotes:3},
one:{...base,subject:'天海春香',title:'春香さんに歌ってほしい曲',entries:[I('天海春香',1,'#E22B30','春香')],entryCount:1,totalVotes:1},
same:{...base,entries:[I('神崎蘭子',5,'#9a1e5a','蘭子'),I('遊佐こずえ',5,'#f2e6c8','こずえ'),I('プロデューサー',5,'#333333','プロデューサー'),I('アンデッド',5,null,'アンデッド'),I('ナターリア',5,'#ffb000','ナターリア'),I('イヴ・サンタクロース',5,'#dddddd','イヴ')]},
hidden:{...base,subject:'メタモルフォーゼ',hidden:true,entries:[]},
empty:{...base,entries:[],entryCount:0,totalVotes:0},
long:{...base,subject:'アイドルマスター シャイニーカラーズ 5thLIVE If I_wings. DAY1',title:'この公演で披露してほしかったけれど披露されなかった、いちばん心残りの曲を教えてください',scopeNote:'シャイニーカラーズ限定',description:'公演に参加した方も、配信で見た方も投票できます。\nコメントに理由を書いてもらえると、あとで読み返せてうれしいです。セットリストはアプリで確かめられます。',entries:[S('SHINY COLORS',12),S('リフレクトサイン',12),S('Wandering Dream Chaser',9),S('無自覚アプローチ',4),S('夢咲きAfter school',4),S('Spread the Wings!!',1)]},
};

it("render", async () => {
  await initWasm(readFileSync("node_modules/@resvg/resvg-wasm/index_bg.wasm")).catch(() => undefined);
  mkdirSync("poll-img", { recursive: true });
  const fontBuffers = ["Regular", "Bold"].map((w) => readFileSync(`public/fonts/og/LINESeedJP-${w}.ttf`));
  for (const [n, p] of Object.entries(C)) for (const [k, svg] of [["card", pollCardSvg(p)], ["post", pollPostSvg(p).svg]]) {
    const t0 = performance.now();
    const png = new Resvg(svg, { font: { fontBuffers, defaultFontFamily: POLL_FONT, loadSystemFonts: false } }).render().asPng();
    console.log(k, n, Math.round(performance.now() - t0), "ms", png.length);
    writeFileSync(`poll-img/${k}_${n}.png`, png);
  }
}, 120000);
