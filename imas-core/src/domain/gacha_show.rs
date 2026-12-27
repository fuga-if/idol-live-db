//! 称号ガチャの演出の時間割と光。
//!
//! 流れ: 会場 (タップで開演 → 3 回寄る → (プチュン) → 当たりの色 → 柱) → 1 枚ずつ → リザルト。
//!
//! 会場は 3D で描いた動画を使う。動画には色を焼き込まず、光の層 (ペンライト・照明・舞台・地・柱) を
//! 白黒で持ち、アプリのシェーダが色を掛ける。その色と強さを、時刻から決めるのがここ。
//! iOS (Metal) と Android (GLES) は、[`GachaLight::uniforms`] を写して描くだけにする。
//!
//! 絵の式とカメラの道は `design/gacha3d/v2/` の `grade.py` / `shots.py` と同じ値 (変えるときは両方)。

use crate::domain::gacha::{top_item_index, GachaEffectInput, GachaItemInput, GachaItemKind, GachaRarity, GachaStage};

/// 動画のコマ数 (毎秒)。
pub const FPS: u32 = 30;
/// 開演の直後と、次へ進めない間の短い待ち (うっかりの 2 度押しで飛ばさない)。
const LOCK_MS: u32 = 350;
/// SSR 以上は長めに見せる。
const LOCK_TOP_MS: u32 = 800;

/// 使う動画。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum GachaClip {
    /// 会場を回る (タップの前)。
    Tour,
    /// 開演待ちの繰り返し。
    Wait,
    /// タップから柱まで (プチュンなし。プチュンのときも切れるまではこれ)。
    Run,
    /// プチュンのあと、虹からそのまま柱へ。
    Burst,
    /// プチュンのあと、虹 → アイドルの色 → 柱。
    BurstIdol,
}

/// 動画 1 本の決まり。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaClipInfo {
    pub clip: GachaClip,
    /// ファイル名の頭 (`run` なら `run_a.mp4` と `run_b.mp4`)。
    pub name: String,
    pub frames: u32,
    /// 柱の動画 (`run_p10.mp4` など) が始まるコマ。無ければ None。
    pub pillar_from: Option<u32>,
}

/// 今の光。`uniforms` はシェーダへそのまま渡す (4 つ組 × 18。並びはシェーダの頭に書いてある)。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct GachaLight {
    pub clip: GachaClip,
    pub frame: u32,
    pub uniforms: Vec<f32>,
}

/// 音を 1 つ鳴らす時刻。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaSoundCue {
    pub at_ms: u32,
    /// 音のファイル名 (拡張子なし)。
    pub sound: String,
}

/// 1 枚ずつの場面の段取り。時刻は札が出てからの ms。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaCardBeats {
    pub rarity: GachaRarity,
    /// 昇格するときに先に見せるレア度。
    pub low: Option<GachaRarity>,
    /// レア度の札が震え始める。昇格しないなら None。
    pub promote_ms: Option<u32>,
    /// 上のレア度に変わる。
    pub up_ms: Option<u32>,
    /// 称号が出る。
    pub name_ms: u32,
    /// 出終わり。ここまでのタップは、出終わりまで飛ばす。
    pub done_ms: u32,
    /// 出終わってから、次へのタップを受けない長さ。
    pub lock_ms: u32,
    /// 鳴らす音。最後の 1 つが決めの音 (飛ばしたときもこれだけは鳴らす)。
    pub cues: Vec<GachaSoundCue>,
}

/// 演出の全体。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaShowPlan {
    /// 「タップで開演」の文字の色 (合図)。
    pub cue: GachaStage,
    /// タップの前に会場を回る長さ。
    pub tour_ms: u32,
    /// 開演から 1 枚目までの長さ。
    pub venue_ms: u32,
    /// 開演してすぐの、飛ばすタップを受けない長さ。
    pub venue_lock_ms: u32,
    /// 会場の音 (拡張子なしのファイル名)。
    pub venue_sound: String,
    /// 使う動画の順 (開演のあと)。
    pub clips: Vec<GachaClip>,
    /// いちばんの当たりが何枚目か (0 から)。リザルトのモニターに出す。
    pub top_index: u32,
    pub cards: Vec<GachaCardBeats>,
}

/// モニターに出す札。一度に出すのは必ず 1 枚だけ。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq)]
pub struct GachaBoardShot {
    /// 何枚目の札か。
    pub index: u32,
    /// 開き具合 (0 で閉じている、1 で開き切り)。
    pub fold: f32,
}

/// タップのとき。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum GachaTapAction {
    /// 何もしない。
    Ignore,
    /// 今の出方を最後まで飛ばす。
    Finish,
    /// 次へ。
    Next,
}

pub fn clip_infos() -> Vec<GachaClipInfo> {
    let c = |clip, name: &str, frames, pillar_from| GachaClipInfo { clip, name: name.into(), frames, pillar_from };
    vec![
        c(GachaClip::Tour, "tour", 30, None),
        c(GachaClip::Wait, "wait", 48, None),
        c(GachaClip::Run, "run", 225, Some(98)),
        c(GachaClip::Burst, "burst", 105, Some(26)),
        c(GachaClip::BurstIdol, "burst1", 150, Some(74)),
    ]
}

/// 演出で鳴らす音のファイル (拡張子なし)。
pub fn sound_names() -> Vec<String> {
    let mut v: Vec<String> = ["crowd_loop", "flip", "reveal_r", "reveal_sr", "reveal_top", "promote", "idol_color", "result_in", "result_loop"]
        .iter()
        .map(|s| format!("gacha_{s}"))
        .collect();
    for a in ["white", "gold", "rainbow", "puchun"] {
        v.push(format!("gacha_venue_{a}"));
        v.push(format!("gacha_venue_{a}_idol"));
    }
    v
}

// ---------------------------------------------------------------------------
// 色 (すべて線形)
// ---------------------------------------------------------------------------

type Rgb = [f32; 3];

fn lin(hex: &str) -> Option<Rgb> {
    let h = hex.trim_start_matches('#');
    if h.len() != 6 || !h.is_ascii() {
        return None;
    }
    let mut out = [0.0; 3];
    for (i, o) in out.iter_mut().enumerate() {
        let c = f32::from(u8::from_str_radix(&h[i * 2..i * 2 + 2], 16).ok()?) / 255.0;
        *o = if c <= 0.04045 { c / 12.92 } else { ((c + 0.055) / 1.055).powf(2.4) };
    }
    Some(out)
}

fn luma(c: Rgb) -> f32 {
    c[0] * 0.2126 + c[1] * 0.7152 + c[2] * 0.0722
}

/// 画面の色より少し濃くする (明るい所が白へ飛ぶぶんを補う)。
fn sat(c: Rgb, k: f32) -> Rgb {
    let y = luma(c);
    c.map(|v| (y + (v - y) * k).max(0.0))
}

fn affine(c: Rgb, mul: f32, add: f32) -> Rgb {
    c.map(|v| v * mul + add)
}

/// 札の色。暗い色はモニターの黒い文字が読めるところまで明るくする。
fn item_color(hex: Option<&str>) -> Rgb {
    let c = hex.and_then(lin).unwrap_or([0.92, 0.88, 0.80]);
    affine(c, 1.0, (0.20 - luma(c)).max(0.0))
}

const WHITE: Rgb = [0.921_582, 0.879_622, 0.799_103]; // #F6F1E7
const COOL: Rgb = [0.50, 0.80, 1.22];
const GOLD: Rgb = [1.0, 0.48, 0.075];
const BLUE: Rgb = [0.10, 0.34, 1.0];
/// R の札のときの青 (#6FA8FF を 1.5 倍濃く)。
fn card_blue() -> Rgb {
    sat(lin("#6FA8FF").unwrap_or(BLUE), 1.5)
}

/// 光の当て方。色は強さを掛けた値。
#[derive(Clone, Copy, Debug, PartialEq)]
struct Look {
    pen: Rgb,
    beam: Rgb,
    led: Rgb,
    mon: Rgb,
    base: f32,
    /// 7 色のペンライト・照明の強さ。
    rainbow: [f32; 2],
}

impl Look {
    fn plain(pen: (Rgb, f32), beam: (Rgb, f32), led: (Rgb, f32), base: f32) -> Self {
        let m = |(c, k): (Rgb, f32)| affine(c, k, 0.0);
        Look { pen: m(pen), beam: m(beam), led: m(led), mon: [0.0; 3], base, rainbow: [0.0; 2] }
    }

    fn mix(self, o: Look, u: f32) -> Look {
        let f = |a: f32, b: f32| a + (b - a) * u;
        let g = |a: Rgb, b: Rgb| [f(a[0], b[0]), f(a[1], b[1]), f(a[2], b[2])];
        Look {
            pen: g(self.pen, o.pen),
            beam: g(self.beam, o.beam),
            led: g(self.led, o.led),
            mon: g(self.mon, o.mon),
            base: f(self.base, o.base),
            rainbow: [f(self.rainbow[0], o.rainbow[0]), f(self.rainbow[1], o.rainbow[1])],
        }
    }

    /// 寄る瞬間のふくらみ。地とモニターは変えない。
    fn flash(mut self, g: f32) -> Look {
        for c in [&mut self.pen, &mut self.beam, &mut self.led] {
            *c = affine(*c, g, 0.0);
        }
        self.rainbow = [self.rainbow[0] * g, self.rainbow[1] * g];
        self
    }

    fn enter() -> Self {
        Self::plain((WHITE, 0.22), (COOL, 0.30), (COOL, 0.30), 3.6)
    }

    fn stage(s: GachaStage) -> Self {
        match s {
            GachaStage::White => Self::plain((WHITE, 0.95), (COOL, 0.75), (COOL, 0.65), 0.65),
            GachaStage::Gold => Self::plain((GOLD, 1.15), (affine(GOLD, 0.62, 0.36), 0.62), (GOLD, 1.0), 0.6),
            GachaStage::Rainbow => {
                Look { rainbow: [1.35, 1.25], ..Self::plain(([0.0; 3], 0.0), ([0.0; 3], 0.0), (WHITE, 0.6), 0.6) }
            }
        }
    }

    /// 会場がその子の色に染まる。モニターにもその色を敷く (札の場面)。
    fn idol(color: Rgb) -> Self {
        let c = sat(color, 1.7);
        let l = Self::plain((c, 1.5), (affine(c, 0.55, 0.32), 0.62), (affine(c, 0.8, 0.1), 0.7), 0.6);
        Look { mon: affine(affine(c, 0.85, 0.08), 0.95, 0.0), ..l }
    }

    fn pillars() -> Self {
        Self::plain((WHITE, 0.30), (COOL, 0.16), (COOL, 0.16), 0.9)
    }

    /// 1 枚ずつの場面。モニターは札の色、会場はレア度の色。
    fn card(r: GachaRarity, color: Rgb) -> Self {
        let m = affine(sat(color, 1.5), 0.85, 0.08);
        let blue = card_blue();
        let (l, k) = match r {
            GachaRarity::N => (Self::plain((WHITE, 0.8), (COOL, 0.45), (COOL, 0.4), 0.6), 0.95),
            GachaRarity::R => {
                (Self::plain((blue, 0.95), (affine(blue, 0.6, 0.25), 0.5), (affine(blue, 0.8, 0.1), 0.55), 0.6), 1.0)
            }
            GachaRarity::Sr => (Self::stage(GachaStage::Gold), 1.25),
            GachaRarity::Ssr | GachaRarity::Ur => {
                (Look { rainbow: [1.35, 1.0], ..Self::stage(GachaStage::Rainbow) }, 1.1)
            }
        };
        Look { mon: affine(m, k, 0.0), ..l }
    }
}

/// 札を畳む・開く長さ (ms)。
const FOLD: u32 = 100;

fn ease(u: f32) -> f32 {
    let u = u.clamp(0.0, 1.0);
    u * u * (3.0 - 2.0 * u)
}

// ---------------------------------------------------------------------------
// カメラ (柱が画面のどこに立つかを求めるため)
// ---------------------------------------------------------------------------

/// (秒, 位置, 見る所)。
type Key = (f32, Rgb, Rgb);

const RUN_KEYS: [Key; 3] = [
    (3.5, [0.0, -21.7, 4.2], [0.0, 2.0, 8.0]),
    (4.9, [0.0, -20.5, 3.9], [0.0, 0.0, 7.6]),
    (8.5, [0.0, -20.1, 3.9], [0.0, 0.0, 7.6]),
];
const BURST_KEYS: [Key; 6] = [
    (3.9, [3.8, -35.0, 7.6], [0.0, -4.0, 5.6]),
    (4.5, [3.0, -33.0, 7.3], [0.0, -3.0, 6.0]),
    (5.5, [-2.4, -21.0, 4.4], [0.0, 2.0, 8.9]),
    (6.2, [-2.0, -20.7, 4.4], [0.0, 2.0, 8.9]),
    (6.9, [0.0, -20.5, 3.9], [0.0, 0.0, 7.6]),
    (9.0, [0.0, -20.1, 3.9], [0.0, 0.0, 7.6]),
];

fn camera_at(keys: &[Key], t: f32) -> (Rgb, Rgb) {
    let t = t.clamp(keys[0].0, keys[keys.len() - 1].0);
    let i = keys.windows(2).position(|w| t <= w[1].0).unwrap_or(0);
    let (a, b) = (keys[i], keys[i + 1]);
    let u = ease((t - a.0) / (b.0 - a.0));
    let mix = |p: Rgb, q: Rgb| [p[0] + (q[0] - p[0]) * u, p[1] + (q[1] - p[1]) * u, p[2] + (q[2] - p[2]) * u];
    (mix(a.1, b.1), mix(a.2, b.2))
}

/// `burst` の寄り方 (はじめゆっくり・途中 2〜3 倍・最後ゆっくり) をならしたもの。コマ → 元の秒。
fn burst_time(frame: u32) -> f32 {
    let step = |i: i32| match i {
        ..=11 => 1.0f32,
        12..=29 => 2.0,
        30..=36 => 3.0,
        37..=46 => 2.0,
        _ => 1.0,
    };
    let k = |d: i32| (-0.5 * (d as f32 / 3.5).powi(2)).exp();
    let total: f32 = (-9..=9).map(k).sum();
    let sum: f32 = (0..frame as i32).map(|i| (-9..=9).map(|d| step((i + d).max(0)) * k(d)).sum::<f32>() / total).sum();
    3.9 + sum / FPS as f32
}

/// 柱の番号を画面の横の位置から求める式の係数。`i = (X·c - a) / (b - X·d)`、X は -1..1。
fn pillar_slots(clip: GachaClip, frame: u32, count: usize) -> [f32; 4] {
    let sec = frame as f32 / FPS as f32;
    let (p, at) = match clip {
        GachaClip::Burst => camera_at(&BURST_KEYS, burst_time(frame)),
        GachaClip::BurstIdol => camera_at(&BURST_KEYS, 3.9 + sec),
        _ => camera_at(&RUN_KEYS, 1.0 + sec),
    };
    let sub = |a: Rgb, b: Rgb| [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
    let dot = |a: Rgb, b: Rgb| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    let f = sub(at, p);
    let n = dot(f, f).sqrt();
    let f = f.map(|v| v / n);
    let m = (f[0] * f[0] + f[1] * f[1]).sqrt();
    let s = [f[1] / m, -f[0] / m, 0.0]; // f × 上
    let th = 40f32.to_radians().tan() * 1080.0 / 2340.0;
    const SPACING: f32 = 1.52;
    let first = [-(count as f32 - 1.0) / 2.0 * SPACING, 0.45, 6.0];
    let d = sub(first, p);
    [dot(d, s) / th, SPACING * s[0] / th, dot(d, f), SPACING * f[0]]
}

// ---------------------------------------------------------------------------
// 時間割
// ---------------------------------------------------------------------------

/// 会場の時刻 (開演からの ms)。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct VenueTimes {
    /// 3 回目に寄って当たりの色になる。プチュンのときは、明けて虹になる。
    hit: u32,
    /// アイドルの色に染まる。
    idol: Option<u32>,
    pillar: u32,
    end: u32,
}

const CLOSE1: u32 = 800;
const CLOSE2: u32 = 1650;
const CLOSE3: u32 = 2400;
const PUCHUN_AT: u32 = 2500;
/// 線が縮んで消えるまで。残りは真っ暗。
const PUCHUN_LINE: u32 = 600;
const BURST_AT: u32 = 3900;
const RISE: u32 = 720;

/// 演出 1 回分。
pub struct Show {
    stages: [GachaStage; 3],
    puchun: bool,
    times: VenueTimes,
    pillars: Vec<GachaRarity>,
    colors: Vec<Rgb>,
    plan: GachaShowPlan,
}

fn beats(item: &GachaItemInput) -> GachaCardBeats {
    let rarity = GachaRarity::parse(&item.rarity).unwrap_or(GachaRarity::N);
    let low = item.from.as_deref().and_then(GachaRarity::parse).filter(|f| *f < rarity);
    let top = rarity >= GachaRarity::Ssr;
    let (promote_ms, up_ms, name_ms, done_ms) = match (low.is_some(), rarity) {
        (true, _) if top => (Some(600), Some(1020), 1850, 2100),
        (true, _) => (Some(550), Some(970), 970, 1200),
        (false, _) if top => (None, None, 930, 1180),
        (false, GachaRarity::Sr) => (None, None, 600, 800),
        (false, _) => (None, None, 380, 550),
    };
    let reveal = |r: GachaRarity| if r >= GachaRarity::Sr { "gacha_reveal_sr" } else { "gacha_reveal_r" };
    let mut cues = vec![(0, "gacha_flip")];
    if let (Some(l), Some(p)) = (low, promote_ms) {
        cues.extend([(100, reveal(l)), (p, "gacha_promote")]);
    }
    if top {
        cues.extend([(up_ms.unwrap_or(100), "gacha_reveal_top"), (name_ms, "gacha_idol_color")]);
    } else {
        cues.push((name_ms, reveal(rarity)));
    }
    GachaCardBeats {
        rarity,
        low,
        promote_ms,
        up_ms,
        name_ms,
        done_ms,
        lock_ms: if top { LOCK_TOP_MS } else { LOCK_MS },
        cues: cues.into_iter().map(|(at_ms, s)| GachaSoundCue { at_ms, sound: s.into() }).collect(),
    }
}

impl Show {
    /// サーバーの effect に従い、結果より上の色は出さない。
    pub fn new(effect: &GachaEffectInput, items: &[GachaItemInput]) -> Self {
        let top_index = top_item_index(items);
        let top = items.get(top_index);
        let top_rarity = top.and_then(|i| GachaRarity::parse(&i.rarity)).unwrap_or(GachaRarity::N);
        let top_stage = top_rarity.stage();
        let stage_at = |i: usize| effect.closeups.get(i).and_then(|s| GachaStage::parse(s));
        let cue = GachaStage::parse(&effect.cue).unwrap_or(GachaStage::White).min(top_stage);
        let c1 = stage_at(0).unwrap_or(cue).min(top_stage);
        let c2 = stage_at(1).unwrap_or(c1).max(c1).min(top_stage);
        let c3 = stage_at(2).unwrap_or(top_stage).max(c2).min(top_stage);
        // プチュンは UR だけ (2026-12-27 の決定)。サーバーが SSR に付けてきても出さない。
        // 明けたら虹なので、虹でないときは付けない。
        let puchun = top_rarity == GachaRarity::Ur && c3 == GachaStage::Rainbow;
        // アイドルの色に染まるのは 1 回のときだけ (10 回は 1 枚ずつの場面で見せる)。
        let idol = items.len() == 1 && top.is_some_and(|i| GachaItemKind::parse(&i.kind) == Some(GachaItemKind::Idol));
        let times = match (puchun, idol) {
            (true, false) => VenueTimes { hit: BURST_AT, idol: None, pillar: BURST_AT + 880, end: 7000 },
            (true, true) => VenueTimes { hit: BURST_AT, idol: Some(BURST_AT + 900), pillar: BURST_AT + 2500, end: 8600 },
            (false, false) => VenueTimes { hit: CLOSE3, idol: None, pillar: 3280, end: 5800 },
            (false, true) => VenueTimes { hit: CLOSE3, idol: Some(3280), pillar: 4880, end: 7200 },
        };
        let base = match (puchun, c3) {
            (true, _) => "puchun",
            (_, GachaStage::White) => "white",
            (_, GachaStage::Gold) => "gold",
            (_, GachaStage::Rainbow) => "rainbow",
        };
        let mut clips = vec![GachaClip::Run];
        if puchun {
            clips.push(if idol { GachaClip::BurstIdol } else { GachaClip::Burst });
        }
        let cards: Vec<_> = items.iter().map(beats).collect();
        Show {
            stages: [c1, c2, c3],
            puchun,
            times,
            // 昇格するものは、上がる前の色で立てる (ここで先に分からないように)。
            pillars: cards.iter().map(|c| c.low.unwrap_or(c.rarity)).collect(),
            colors: items.iter().map(|i| item_color(i.color.as_deref())).collect(),
            plan: GachaShowPlan {
                cue,
                tour_ms: 1000,
                venue_ms: times.end,
                venue_lock_ms: LOCK_MS,
                venue_sound: format!("gacha_venue_{base}{}", if idol { "_idol" } else { "" }),
                clips,
                top_index: top_index as u32,
                cards,
            },
        }
    }

    pub fn plan(&self) -> GachaShowPlan {
        self.plan.clone()
    }

    /// タップの前。会場を回ってから、開演待ちを繰り返す。
    pub fn waiting_light(&self, ms: u32) -> GachaLight {
        let f = ms * FPS / 1000;
        let (clip, frame) = if f < 30 { (GachaClip::Tour, f) } else { (GachaClip::Wait, (f - 30) % 48) };
        light(clip, frame, Look::enter(), 0.0, ms)
    }

    /// 開演してから `ms` の光。
    pub fn venue_light(&self, ms: u32) -> GachaLight {
        let t = &self.times;
        let since = |at: u32| (ms as f32 - at as f32) / 1000.0;
        let dark = self.puchun && (PUCHUN_AT..BURST_AT).contains(&ms);
        let after = self.puchun && ms >= BURST_AT;
        let (clip, frame) = if after {
            (self.plan.clips[1], (ms - BURST_AT) * FPS / 1000)
        } else {
            (GachaClip::Run, ms * FPS / 1000)
        };
        let last = clip_infos().iter().find(|c| c.clip == clip).map_or(0, |c| c.frames - 1);
        let frame = frame.min(last);

        let [c1, c2, c3] = self.stages;
        let mut look = Look::enter().mix(Look::stage(GachaStage::White), ease(since(0) / 0.3));
        look = look.mix(Look::stage(c1), ease(since(CLOSE1) / 0.2));
        look = look.mix(Look::stage(c2), ease(since(CLOSE2) / 0.2));
        if after {
            look = Look::stage(c3);
        } else if !self.puchun {
            look = look.mix(Look::stage(c3), ease(since(CLOSE3) / 0.18));
        }
        if let Some(at) = t.idol {
            // 会場のモニターには当たりの色を出さない (だれかは札で見せる)。
            let idol = Look { mon: [0.0; 3], ..Look::idol(self.colors[0]) };
            look = look.mix(idol, ease(since(at) / 0.4));
        }
        look = look.mix(Look::pillars(), ease(since(t.pillar) / 0.42));
        for (at, k) in [(CLOSE1, 0.7), (CLOSE2, 0.7), (t.hit, if self.puchun { 0.7 } else { 0.9 })] {
            let s = since(at);
            if (0.0..0.5).contains(&s) {
                look = look.flash(1.0 + k * (1.0 - s / 0.5).powi(2));
            }
        }
        let mut out = light(clip, frame, look, 0.0, ms);
        if dark {
            let u = ((ms - PUCHUN_AT) as f32 / PUCHUN_LINE as f32).min(1.0);
            out.uniforms[20..24].copy_from_slice(&[1.0, 0.0022 * (1.0 - u) + 0.0006, 0.5 * (1.0 - u).powf(0.6), (1.0 - u).sqrt()]);
        } else if ms >= t.pillar {
            let u = (since(t.pillar) / (RISE as f32 / 1000.0)).min(1.0);
            out.uniforms[11] = 1.0;
            out.uniforms[15] = 0.70 - 0.80 * (1.0 - (1.0 - u).powi(3));
            for (i, r) in self.pillars.iter().take(10).enumerate() {
                let (c, kind) = match r {
                    GachaRarity::N => ([0.46, 0.46, 0.52], 0.0),
                    GachaRarity::R => (affine(BLUE, 1.25, 0.0), 0.0),
                    GachaRarity::Sr => (affine(GOLD, 1.15, 0.0), 0.0),
                    GachaRarity::Ssr => ([1.0; 3], 1.0),
                    GachaRarity::Ur => ([1.0; 3], 2.0),
                };
                out.uniforms[24 + i * 4..28 + i * 4].copy_from_slice(&[c[0], c[1], c[2], kind]);
            }
            let n = self.pillars.len().min(10);
            out.uniforms[64..68].copy_from_slice(&pillar_slots(clip, frame, n));
            out.uniforms[68] = n as f32;
        }
        out
    }

    fn final_look(&self, i: usize) -> Look {
        let (b, c) = (&self.plan.cards[i], self.colors[i]);
        if b.rarity == GachaRarity::Ssr { Look::idol(c) } else { Look::card(b.rarity, c) }
    }

    /// `index` 枚目が出てから `ms` の光。背景は動かない絵で、`clock_ms` で明かりだけを揺らす。
    pub fn card_light(&self, index: u32, ms: u32, clock_ms: u32) -> GachaLight {
        let i = (index as usize).min(self.plan.cards.len().saturating_sub(1));
        let Some(b) = self.plan.cards.get(i) else { return still(Look::enter(), clock_ms) };
        let c = self.colors[i];
        let u = |at: u32, dur: f32| ease((ms as f32 - at as f32) / dur);
        let first = Look::card(b.low.unwrap_or(b.rarity), c);
        let mut look = if i == 0 { first } else { self.final_look(i - 1).mix(first, u(0, 220.0)) };
        if let Some(up) = b.up_ms {
            look = look.mix(Look::card(b.rarity, c), u(up, if b.rarity >= GachaRarity::Ssr { 150.0 } else { 180.0 }));
        }
        look = look.mix(self.final_look(i), u(b.name_ms, 350.0));
        still(look, clock_ms)
    }

    /// リザルトを出してから `ms` の光 (いちばんの当たりの色へ)。
    pub fn result_light(&self, ms: u32, clock_ms: u32) -> GachaLight {
        let n = self.plan.cards.len();
        if n == 0 {
            return still(Look::enter(), clock_ms);
        }
        still(self.final_look(n - 1).mix(self.final_look(self.plan.top_index as usize), ease(ms as f32 / 350.0)), clock_ms)
    }

    /// `index` 枚目の場面の `ms` にモニターへ出す札。前の札を畳み切ってから、次の札を開く。
    pub fn card_board(&self, index: u32, ms: u32) -> GachaBoardShot {
        if index > 0 && ms < FOLD {
            return GachaBoardShot { index: index - 1, fold: 1.0 - ease(ms as f32 / FOLD as f32) };
        }
        // 1 枚目は、会場から寄り切ってから開く。
        let start = if index == 0 { 250 } else { FOLD };
        GachaBoardShot { index, fold: ease(ms.saturating_sub(start) as f32 / FOLD as f32) }
    }

    /// リザルトの `ms` にモニターへ出す札。`from` は直前まで出ていた札 (会場から飛ばしたときは None)。
    pub fn result_board(&self, from: Option<u32>, ms: u32) -> GachaBoardShot {
        let top = self.plan.top_index;
        if self.plan.cards.len() < 2 || from == Some(top) {
            return GachaBoardShot { index: top, fold: 1.0 };
        }
        match from {
            Some(index) if ms < FOLD => GachaBoardShot { index, fold: 1.0 - ease(ms as f32 / FOLD as f32) },
            _ => GachaBoardShot { index: top, fold: ease(ms.saturating_sub(FOLD) as f32 / 120.0) },
        }
    }

    /// 1 枚ずつの場面でタップしたとき。
    pub fn card_tap(&self, index: u32, ms: u32) -> GachaTapAction {
        match self.plan.cards.get(index as usize) {
            Some(b) if ms < b.done_ms => GachaTapAction::Finish,
            Some(b) if ms < b.done_ms + b.lock_ms => GachaTapAction::Ignore,
            _ => GachaTapAction::Next,
        }
    }
}

fn still(look: Look, clock_ms: u32) -> GachaLight {
    light(GachaClip::Wait, 0, look, (clock_ms % 1600) as f32 / 1600.0, clock_ms)
}

fn light(clip: GachaClip, frame: u32, l: Look, phase: f32, ms: u32) -> GachaLight {
    let mut u = vec![0.0; 72];
    u[..20].copy_from_slice(&[
        l.pen[0], l.pen[1], l.pen[2], l.rainbow[0],
        l.beam[0], l.beam[1], l.beam[2], l.rainbow[1],
        l.led[0], l.led[1], l.led[2], 0.0, // 柱の強さ
        l.mon[0], l.mon[1], l.mon[2], 0.0, // 柱の先の高さ
        l.base, phase, (ms * FPS / 1000 % 64) as f32, 0.0, // 地・揺れ・粒の種
    ]);
    GachaLight { clip, frame, uniforms: u }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn item(kind: &str, rarity: &str, from: Option<&str>) -> GachaItemInput {
        GachaItemInput {
            kind: kind.into(),
            id: "x".into(),
            rarity: rarity.into(),
            from: from.map(Into::into),
            color: Some("#6495CF".into()),
            preview_song_id: None,
        }
    }

    fn show(cue: &str, c: [&str; 3], puchun: bool, items: &[GachaItemInput]) -> Show {
        let e = GachaEffectInput { cue: cue.into(), closeups: c.iter().map(|s| s.to_string()).collect(), puchun };
        Show::new(&e, items)
    }

    #[test]
    fn ten_with_puchun_follows_the_decided_times() {
        let mut items = vec![item("song", "N", None); 10];
        items[3] = item("song", "UR", None);
        items[7] = item("idol", "SSR", Some("SR"));
        let s = show("gold", ["white", "gold", "rainbow"], true, &items);
        let p = s.plan();
        assert_eq!((p.venue_ms, p.top_index), (7000, 3));
        assert_eq!(p.clips, vec![GachaClip::Run, GachaClip::Burst]); // 10 回はアイドルの色を挟まない
        assert_eq!(p.venue_sound, "gacha_venue_puchun");
        // 暗転は 1.4 秒
        assert_eq!(s.venue_light(2499).uniforms[20], 0.0);
        assert_eq!(s.venue_light(2500).uniforms[20], 1.0);
        assert_eq!(s.venue_light(3899).uniforms[20], 1.0);
        let hit = s.venue_light(3900);
        assert_eq!((hit.clip, hit.frame, hit.uniforms[20]), (GachaClip::Burst, 0, 0.0));
        assert!(hit.uniforms[3] > 1.35); // 虹 + ふくらみ
        // 柱は上がる前の色 (金)
        let end = s.venue_light(6900);
        assert_eq!(end.uniforms[68], 10.0);
        assert_eq!(end.uniforms[24 + 7 * 4..28 + 7 * 4], [1.15, 0.48 * 1.15, 0.075 * 1.15, 0.0]);
    }

    #[test]
    fn idol_color_only_for_single_draw() {
        let one = show("white", ["white", "white", "gold"], false, &[item("idol", "SR", None)]);
        assert_eq!(one.plan().venue_sound, "gacha_venue_gold_idol");
        assert_eq!(one.plan().venue_ms, 7200);
        let l = one.venue_light(4500).uniforms;
        assert!(l[2] > l[0]); // 青い子の色
        let song = show("white", ["white", "white", "gold"], false, &[item("song", "SR", None)]);
        assert_eq!(song.plan().venue_ms, 5800);
    }

    #[test]
    fn never_shows_color_above_result() {
        let s = show("rainbow", ["rainbow"; 3], true, &[item("song", "R", None)]);
        assert_eq!(s.plan().cue, GachaStage::White);
        assert_eq!(s.plan().venue_sound, "gacha_venue_white");
        assert!((0..5800).step_by(50).all(|t| s.venue_light(t).uniforms[3] == 0.0));
    }

    #[test]
    fn only_ur_cuts_to_black() {
        let c = ["gold", "gold", "rainbow"];
        for flag in [false, true] {
            let s = show("gold", c, flag, &[item("song", "UR", None)]);
            assert_eq!(s.plan().clips, vec![GachaClip::Run, GachaClip::Burst]);
            // SSR は、サーバーがプチュンを付けてきても虹からそのまま柱へ。
            let mut ten = vec![item("song", "N", None); 10];
            ten[7] = item("idol", "SSR", Some("SR"));
            for (items, sound) in [(ten, "gacha_venue_rainbow"), (vec![item("idol", "SSR", None)], "gacha_venue_rainbow_idol")] {
                let s = show("gold", c, flag, &items);
                assert_eq!((s.plan().clips, s.plan().venue_sound.as_str()), (vec![GachaClip::Run], sound));
                assert!((0..=s.plan().venue_ms).all(|t| s.venue_light(t).uniforms[20] == 0.0));
            }
        }
    }

    #[test]
    fn frames_stay_inside_the_clips() {
        for (rarity, kind) in [("SSR", "song"), ("SSR", "idol"), ("UR", "song"), ("UR", "idol")] {
            let s = show("gold", ["gold", "gold", "rainbow"], false, &[item(kind, rarity, None)]);
            for t in (0..=s.plan().venue_ms).step_by(16) {
                let l = s.venue_light(t);
                let c = clip_infos().into_iter().find(|c| c.clip == l.clip).unwrap();
                assert!(l.frame < c.frames);
                if l.uniforms[11] > 0.0 {
                    assert!(l.frame >= c.pillar_from.unwrap(), "{rarity} {kind} {t}");
                }
            }
        }
    }

    #[test]
    fn tap_finishes_then_waits_then_goes_next() {
        let s = show("white", ["white"; 3], false, &[item("song", "N", None), item("idol", "SSR", Some("SR"))]);
        assert_eq!(s.card_tap(0, 100), GachaTapAction::Finish);
        assert_eq!(s.card_tap(0, 899), GachaTapAction::Ignore);
        assert_eq!(s.card_tap(0, 900), GachaTapAction::Next);
        assert_eq!(s.card_tap(1, 2899), GachaTapAction::Ignore);
        assert_eq!(s.card_tap(1, 2900), GachaTapAction::Next);
    }

    #[test]
    fn previous_card_never_comes_back_after_folding() {
        let s = show("white", ["white"; 3], false, &[item("song", "N", None), item("idol", "SSR", Some("SR")), item("song", "R", None)]);
        assert_eq!(s.card_board(0, 0), GachaBoardShot { index: 0, fold: 0.0 });
        for i in 1..3 {
            assert_eq!(s.card_board(i, 0), GachaBoardShot { index: i - 1, fold: 1.0 });
            let mut last = 1.0;
            for ms in 0..3000 {
                let b = s.card_board(i, ms);
                if ms < 100 {
                    assert!(b.index == i - 1 && b.fold <= last);
                    last = b.fold;
                } else {
                    assert_eq!(b.index, i);
                }
            }
            // 替わる所では、どちらの札も見えていない。
            assert!(last < 0.01 && s.card_board(i, 100).fold == 0.0);
        }
    }

    #[test]
    fn result_folds_only_the_card_that_was_showing() {
        let ten = [item("song", "N", None), item("idol", "SSR", Some("SR")), item("song", "R", None)];
        let s = show("white", ["white"; 3], false, &ten);
        assert_eq!(s.result_board(Some(2), 0), GachaBoardShot { index: 2, fold: 1.0 });
        assert_eq!(s.result_board(Some(2), 100), GachaBoardShot { index: 1, fold: 0.0 });
        assert_eq!(s.result_board(Some(1), 0), GachaBoardShot { index: 1, fold: 1.0 });
        // 会場から飛ばしたときは、まだ見せていない札を出さない。
        assert!((0..3000).all(|ms| s.result_board(None, ms).index == 1));
        let one = show("white", ["white"; 3], false, &ten[..1]);
        assert_eq!(one.result_board(None, 0), GachaBoardShot { index: 0, fold: 1.0 });
    }

    #[test]
    fn promotion_shows_the_lower_rarity_first() {
        let b = beats(&item("idol", "SSR", Some("SR")));
        assert_eq!((b.low, b.promote_ms, b.up_ms), (Some(GachaRarity::Sr), Some(600), Some(1020)));
        assert_eq!(b.cues.last().unwrap().sound, "gacha_idol_color");
        assert_eq!(beats(&item("song", "SR", Some("SSR"))).low, None);
        let names = sound_names();
        assert!(b.cues.iter().all(|c| names.contains(&c.sound)));
    }

    #[test]
    fn dark_colors_are_lifted_for_reading() {
        assert!(luma(item_color(Some("#101010"))) >= 0.199);
        assert_eq!(item_color(None), item_color(Some("bad")));
    }

    /// 鳴らす音と流す動画が、アプリに入れる置き場にそろっている (名前の打ち間違いは無音・真っ暗になるだけで気づけない)。
    #[test]
    fn every_sound_and_clip_is_in_the_app() {
        let dir = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../ImasLiveDB/Resources");
        let has = |p: String| assert!(dir.join(&p).is_file(), "{p} が無い");
        for s in sound_names() {
            has(format!("GachaSounds/{s}.m4a"));
        }
        has("GachaVenue/gacha_still.mp4".into());
        for c in clip_infos() {
            let pillars: &[&str] = match c.clip {
                GachaClip::Tour | GachaClip::Wait => &[],
                GachaClip::BurstIdol => &["p1"],
                _ => &["p10", "p1"],
            };
            for k in ["a", "b"].iter().chain(pillars) {
                has(format!("GachaVenue/gacha_{}_{k}.mp4", c.name));
            }
        }
    }

    /// (動画, コマ, 1 本目の x, 10 本目の x)。grade.py の slots_for の値。
    const PILLAR_REFERENCE: [(GachaClip, u32, f32, f32); 9] = [
        (GachaClip::Run, 98, 0.08906, 0.91094),
        (GachaClip::Run, 150, 0.07749, 0.92251),
        (GachaClip::Run, 224, 0.07112, 0.92888),
        (GachaClip::Burst, 26, 0.11712, 0.87425),
        (GachaClip::Burst, 40, 0.07833, 0.91290),
        (GachaClip::Burst, 104, 0.07141, 0.92859),
        (GachaClip::BurstIdol, 74, 0.07873, 0.91283),
        (GachaClip::BurstIdol, 90, 0.07928, 0.92072),
        (GachaClip::BurstIdol, 149, 0.07122, 0.92878),
    ];

    /// 柱の位置は、絵を描いた側 (grade.py の slots_for) と同じ所に来る。
    /// 画角はここでは 80 度に決め打ちなので、寄りの途中のコマだけ画面の幅の 0.3% までずれてよい。
    #[test]
    fn pillar_slots_match_the_renderer() {
        let x = |s: [f32; 4], i: f32| 0.5 + 0.5 * (s[0] + i * s[1]) / (s[2] + i * s[3]);
        for (clip, frame, first, last) in PILLAR_REFERENCE {
            let s = pillar_slots(clip, frame, 10);
            assert!((x(s, 0.0) - first).abs() < 3e-3 && (x(s, 9.0) - last).abs() < 3e-3, "{clip:?} {frame} {} {}", x(s, 0.0), x(s, 9.0));
        }
    }
}
