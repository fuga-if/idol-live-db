-- シャニマス PJ: REFRAC7IONS のユニットごとのメンバーカラー (unit_members.color) と、
-- 未登録だった 2 ユニット (彼岸流 / No 1 feel alone) を入れる。
-- 色の根拠: シャニソン (Song for Prism) の Shiny Runway の照明プリセット「PJ:REFRAC7IONS」
--   (ペンライト同期つき)。公式の告知では、Still blue のユニットライト・個別ライトが
--   「PJ: REFRAC7IONS の新イメージカラー」 (https://idolmaster-official.jp/news/01_19533)。
-- ユニット・メンバーの根拠: https://shinycolors-song-for-prism.idolmaster-official.jp/refractions/
--   と Still blue のグッズ一覧 (ユニット別の法被・個別ライト)。
BEGIN;
INSERT OR IGNORE INTO units (id, brand_id, name, is_permanent, name_alt, name_kana) VALUES
  ('unit_彼岸流', 'sc', '彼岸流', 0, NULL, NULL),
  ('unit_no_1_feel_alone', 'sc', 'No 1 feel alone', 0, NULL, NULL);
INSERT OR IGNORE INTO unit_members (unit_id, idol_id) VALUES
  ('unit_彼岸流', 'sc_有栖川夏葉'), ('unit_彼岸流', 'sc_和泉愛依'), ('unit_彼岸流', 'sc_桑山千雪'),
  ('unit_彼岸流', 'sc_風野灯織'), ('unit_彼岸流', 'sc_白瀬咲耶'),
  ('unit_no_1_feel_alone', 'sc_杜野凛世'), ('unit_no_1_feel_alone', 'sc_大崎甘奈'),
  ('unit_no_1_feel_alone', 'sc_福丸小糸'), ('unit_no_1_feel_alone', 'sc_三峰結華');
UPDATE songs SET unit_id = 'unit_彼岸流' WHERE id IN ('sc_散花-sanka-', 'sc_紅花-benibana-') AND COALESCE(unit_id, '') = '';
UPDATE songs SET unit_id = 'unit_no_1_feel_alone' WHERE id IN ('sc_tokyo自由系ガール', 'sc_mytime') AND COALESCE(unit_id, '') = '';

WITH c(unit_id, idol_id, color) AS (VALUES
  ('unit_im_a_cutie_finder', 'sc_黛冬優子', '#7DF9FF'),
  ('unit_im_a_cutie_finder', 'sc_園田智代子', '#C1F9A2'),
  ('unit_im_a_cutie_finder', 'sc_鈴木羽那', '#FFBCD9'),
  ('unit_im_a_cutie_finder', 'sc_七草にちか', '#CEC5F0'),
  ('unit_im_a_cutie_finder', 'sc_大崎甜花', '#FFB366'),
  ('unit_fumage', 'sc_浅倉透', '#719BAD'),
  ('unit_fumage', 'sc_幽谷霧子', '#B86D77'),
  ('unit_sonic_heart_and_signal', 'sc_八宮めぐる', '#EC6816'),
  ('unit_sonic_heart_and_signal', 'sc_市川雛菜', '#235BC8'),
  ('unit_sonic_heart_and_signal', 'sc_月岡恋鐘', '#8E4593'),
  ('unit_sonic_heart_and_signal', 'sc_小宮果穂', '#E3FF00'),
  ('unit__desire', 'sc_芹沢あさひ', '#ED6C00'),
  ('unit__desire', 'sc_樋口円香', '#FE347E'),
  ('unit__desire', 'sc_緋田美琴', '#006374'),
  ('unit__desire', 'sc_斑鳩ルカ', '#6050DC'),
  ('unit__desire', 'sc_西城樹里', '#D94DFF'),
  ('unit__desire', 'sc_田中摩美々', '#F4D500'),
  ('unit_ザふたりトラベラー', 'sc_郁田はるき', '#E83F1D'),
  ('unit_ザふたりトラベラー', 'sc_櫻木真乃', '#FBC600'),
  ('unit_彼岸流', 'sc_有栖川夏葉', '#EB6101'),
  ('unit_彼岸流', 'sc_和泉愛依', '#B7282E'),
  ('unit_彼岸流', 'sc_桑山千雪', '#93B881'),
  ('unit_彼岸流', 'sc_風野灯織', '#FBFBF6'),
  ('unit_彼岸流', 'sc_白瀬咲耶', '#355273'),
  ('unit_no_1_feel_alone', 'sc_杜野凛世', '#E8ECEF'),
  ('unit_no_1_feel_alone', 'sc_大崎甘奈', '#FDDDCD'),
  ('unit_no_1_feel_alone', 'sc_福丸小糸', '#CFD4F1'),
  ('unit_no_1_feel_alone', 'sc_三峰結華', '#B0E0E6')
)
UPDATE unit_members
  SET color = (SELECT c.color FROM c WHERE c.unit_id = unit_members.unit_id AND c.idol_id = unit_members.idol_id)
  WHERE EXISTS (SELECT 1 FROM c WHERE c.unit_id = unit_members.unit_id AND c.idol_id = unit_members.idol_id);
COMMIT;
