/**
 * 楽曲の検索の wasm が返す JSON の形 (`web/wasm/imas-query-wasm/src/song_search_view.rs` の写しの構造体)。
 * 条件そのもの (`SongSearchQuery`) は ts-rs の生成物 (`../schema/`)。
 */
import type { SongSearchQuery } from "../schema/SongSearchQuery";

export interface SearchChip {
  key: string;
  /** 種類の小さな字。空なら出さない。 */
  kind: string;
  name: string;
  detail: string | null;
  /** 検索欄の文から拾ったものか (外すと、その語を拾わなくなる)。 */
  fromText: boolean;
}

export interface SongSearchView {
  query: SongSearchQuery;
  chips: SearchChip[];
  /** 検索欄の中で色を付ける範囲 (UTF-16 = JS の文字位置)。 */
  highlights: { start: number; end: number }[];
  unmatchedWords: string[];
  needsAi: boolean;
}

export interface SongRowHit {
  id: string;
  note: string | null;
  /** `note` が「N 回」のときの回数。 */
  count: number | null;
}

export interface KeyLabel {
  key: string;
  label: string;
}

export interface SongSearchOptions {
  songTypes: KeyLabel[];
  streamingStates: KeyLabel[];
  services: KeyLabel[];
  brands: KeyLabel[];
  sorts: { key: string; label: string; defaultAscending: boolean }[];
}

export type CdRowKind = "series" | "cd" | "singles" | "sungBy";

export interface CdRow {
  kind: CdRowKind;
  value: string;
  title: string;
  subtitle: string;
}

export interface CdSection {
  /** 空なら見出しを出さない。 */
  title: string;
  count: number | null;
  rows: CdRow[];
}

export interface CdGroup {
  title: string;
  allLabel: string;
  allSeriesGroup: string | null;
  allCdSeries: string[];
  orderLabel: string;
  rows: CdRow[];
}

export interface LiveSection {
  title: string;
  countLabel: string;
  rows: { eventId: string; date: string; name: string; venue: string; themeKey: string }[];
}

export interface NameHit {
  id: string;
  name: string;
  hint: string;
}
