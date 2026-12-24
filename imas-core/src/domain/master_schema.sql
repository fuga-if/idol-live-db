CREATE TABLE anniversaries (
    id TEXT PRIMARY KEY NOT NULL,
    brand_id TEXT NOT NULL REFERENCES brands(id),
    label TEXT NOT NULL,
    date TEXT NOT NULL,
    kind TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE brands (id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, short_name TEXT NOT NULL, color TEXT, sort_order INTEGER NOT NULL);
CREATE TABLE costume_wears (
            id TEXT PRIMARY KEY NOT NULL,
            costume_id TEXT NOT NULL,
            show_id TEXT NOT NULL,
            setlist_item_id TEXT,
            idol_id TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (costume_id) REFERENCES costumes(id) ON DELETE CASCADE,
            FOREIGN KEY (show_id) REFERENCES shows(id) ON DELETE CASCADE,
            FOREIGN KEY (setlist_item_id) REFERENCES setlist_items(id) ON DELETE CASCADE,
            FOREIGN KEY (idol_id) REFERENCES idols(id) ON DELETE CASCADE
        );
CREATE TABLE costumes (
            id TEXT PRIMARY KEY NOT NULL,
            brand_id TEXT,
            name TEXT NOT NULL,
            name_kana TEXT,
            unit_id TEXT,
            idol_id TEXT,
            description TEXT,
            source_url TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0
        );
CREATE TABLE creators (
            id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, name_kana TEXT NOT NULL,
            aliases TEXT
        );
CREATE TABLE events (id TEXT PRIMARY KEY NOT NULL, brand_id TEXT, name TEXT NOT NULL, event_type TEXT NOT NULL, is_streaming INTEGER NOT NULL DEFAULT 0, is_solo INTEGER NOT NULL DEFAULT 1, kind TEXT NOT NULL DEFAULT 'live', ticket_deadline TEXT, ticket_lottery_date TEXT, ticket_url TEXT, joint_brand_ids TEXT, ticket_open_date TEXT, name_kana TEXT);
CREATE TABLE idol_brands (idol_id TEXT NOT NULL, brand_id TEXT NOT NULL, is_primary INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (idol_id, brand_id));
CREATE TABLE idol_facets (
            id TEXT PRIMARY KEY NOT NULL,
            idol_id TEXT NOT NULL,
            facet TEXT NOT NULL,
            value TEXT NOT NULL,
            origin TEXT NOT NULL DEFAULT 'official',
            source_note TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (idol_id) REFERENCES idols(id) ON DELETE CASCADE
        );
CREATE TABLE idol_hairstyles (
            id TEXT PRIMARY KEY NOT NULL,
            idol_id TEXT NOT NULL,
            label TEXT NOT NULL,
            is_main INTEGER NOT NULL DEFAULT 0,
            hair_color TEXT,
            hair_color_secondary TEXT,
            hair_length TEXT,
            styles TEXT,
            bangs TEXT,
            accessories TEXT,
            origin TEXT NOT NULL DEFAULT 'official',
            source_note TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (idol_id) REFERENCES idols(id) ON DELETE CASCADE
        );
CREATE TABLE idol_voice_actors (
  id TEXT PRIMARY KEY NOT NULL,
  idol_id TEXT NOT NULL,
  name TEXT NOT NULL,
  valid_from TEXT,
  valid_to TEXT
);
CREATE TABLE idols (id TEXT PRIMARY KEY NOT NULL, brand_id TEXT NOT NULL, name TEXT NOT NULL, name_kana TEXT, name_romaji TEXT, color TEXT, sort_order INTEGER NOT NULL, birthday TEXT, blood_type TEXT, height REAL, weight REAL, birth_place TEXT, age INTEGER, bust REAL, waist REAL, hip REAL, constellation TEXT, hobbies TEXT, talents TEXT, description TEXT, gender TEXT, handedness TEXT, family_name TEXT, given_name TEXT, nickname TEXT, debut_date TEXT, attribute TEXT, is_external INTEGER NOT NULL DEFAULT 0, aliases TEXT, sub_attribute TEXT);
CREATE TABLE meta (key TEXT PRIMARY KEY NOT NULL, value TEXT);
CREATE TABLE setlist_items (id TEXT PRIMARY KEY NOT NULL, show_id TEXT NOT NULL, song_id TEXT NOT NULL, position INTEGER NOT NULL, section TEXT, notes TEXT, unit_name TEXT, kind TEXT, UNIQUE(show_id, position));
CREATE TABLE "setlist_performers" (
            setlist_item_id TEXT NOT NULL,
            idol_id TEXT NOT NULL,
            PRIMARY KEY (setlist_item_id, idol_id),
            FOREIGN KEY (setlist_item_id) REFERENCES setlist_items(id) ON DELETE CASCADE,
            FOREIGN KEY (idol_id) REFERENCES idols(id) ON DELETE CASCADE
        );
CREATE TABLE "show_cast" (
            show_id TEXT NOT NULL,
            idol_id TEXT NOT NULL, cast_role TEXT NOT NULL DEFAULT 'member',
            PRIMARY KEY (show_id, idol_id),
            FOREIGN KEY (show_id) REFERENCES shows(id) ON DELETE CASCADE,
            FOREIGN KEY (idol_id) REFERENCES idols(id) ON DELETE CASCADE
        );
CREATE TABLE show_cast_performers (
            show_id TEXT NOT NULL,
            idol_id TEXT NOT NULL,
            performer_name TEXT NOT NULL,
            PRIMARY KEY (show_id, idol_id),
            FOREIGN KEY (show_id) REFERENCES shows(id) ON DELETE CASCADE,
            FOREIGN KEY (idol_id) REFERENCES idols(id) ON DELETE CASCADE
        );
CREATE TABLE show_tickets (
            id TEXT PRIMARY KEY NOT NULL,
            show_id TEXT NOT NULL,
            kind TEXT NOT NULL DEFAULT 'live',
            name TEXT NOT NULL,
            price INTEGER NOT NULL,
            is_estimate INTEGER NOT NULL DEFAULT 0,
            note TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            archive_starts_at TEXT,
            archive_ends_at TEXT,
            FOREIGN KEY (show_id) REFERENCES shows(id) ON DELETE CASCADE
        );
CREATE TABLE shows (id TEXT PRIMARY KEY NOT NULL, event_id TEXT NOT NULL, name TEXT NOT NULL, date TEXT NOT NULL, venue TEXT, venue_city TEXT, start_time TEXT, sort_order INTEGER NOT NULL, performer_type TEXT DEFAULT 'cast', venue_id TEXT, hall TEXT, stream_platform TEXT, venue_mode TEXT);
CREATE TABLE ticket_sales (
  id TEXT PRIMARY KEY NOT NULL,
  event_id TEXT NOT NULL,
  show_ids TEXT,
  kind TEXT NOT NULL,
  name TEXT NOT NULL,
  starts_at TEXT,
  ends_at TEXT,
  result_at TEXT,
  url TEXT,
  note TEXT,
  source_url TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE
);
CREATE TABLE song_artists (song_id TEXT NOT NULL, idol_id TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'original', PRIMARY KEY (song_id, idol_id, role));
CREATE TABLE song_facets (
            id TEXT PRIMARY KEY NOT NULL,
            song_id TEXT NOT NULL,
            facet TEXT NOT NULL,
            value TEXT NOT NULL,
            date TEXT,
            origin TEXT NOT NULL DEFAULT 'official',
            source_url TEXT,
            source_note TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (song_id) REFERENCES songs(id) ON DELETE CASCADE
        );
CREATE TABLE song_streams (
  song_id TEXT NOT NULL,
  service TEXT NOT NULL,
  service_id TEXT,
  available INTEGER NOT NULL,
  checked_at TEXT NOT NULL,
  PRIMARY KEY (service, song_id),
  FOREIGN KEY (song_id) REFERENCES songs(id) ON DELETE CASCADE
);
CREATE TABLE song_units (
  song_id TEXT NOT NULL,
  unit_id TEXT NOT NULL,
  PRIMARY KEY (song_id, unit_id)
);
CREATE TABLE songs (id TEXT PRIMARY KEY NOT NULL, title TEXT NOT NULL, title_kana TEXT, brand_id TEXT, song_type TEXT NOT NULL, release_date TEXT, duration_sec INTEGER, composer TEXT, lyricist TEXT, arranger TEXT, cd_series TEXT, cd_title TEXT, artwork_url TEXT, preview_url TEXT, apple_music_id TEXT, apple_music_album_id TEXT, isrc TEXT, lyrics_url TEXT, parent_song_id TEXT, singer_label TEXT, unit_name TEXT, unit_id TEXT, series_group TEXT, jasrac_code TEXT, unit_version_id TEXT, joint_brand_ids TEXT, is_collab INTEGER NOT NULL DEFAULT 0, has_kamisabi_card INTEGER NOT NULL DEFAULT 0, note TEXT, streaming_date TEXT, cd_release_date TEXT, first_appearance_note TEXT, bpm TEXT, bpm_source TEXT);
CREATE TABLE staff (
    id TEXT PRIMARY KEY NOT NULL,
    brand_id TEXT NOT NULL REFERENCES brands(id),
    name TEXT NOT NULL,
    name_kana TEXT,
    name_romaji TEXT,
    role TEXT,
    birthday TEXT,
    sort_order INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE unit_members (unit_id TEXT NOT NULL, idol_id TEXT NOT NULL, color TEXT, PRIMARY KEY (unit_id, idol_id));
CREATE TABLE unit_versions (
            id TEXT PRIMARY KEY NOT NULL, unit_id TEXT NOT NULL, code TEXT,
            name TEXT NOT NULL, catchphrase TEXT, logo_url TEXT,
            valid_from TEXT, valid_to TEXT,
            sort_order INTEGER NOT NULL DEFAULT 0
        );
CREATE TABLE units (id TEXT PRIMARY KEY NOT NULL, brand_id TEXT NOT NULL, name TEXT NOT NULL, is_permanent INTEGER NOT NULL DEFAULT 1, name_alt TEXT, name_kana TEXT);
CREATE TABLE venue_halls (
            id TEXT PRIMARY KEY NOT NULL, venue_id TEXT NOT NULL, name TEXT NOT NULL,
            capacity INTEGER
        );
CREATE TABLE venue_names (
            id TEXT PRIMARY KEY NOT NULL, venue_id TEXT NOT NULL, name TEXT NOT NULL,
            valid_from TEXT, valid_to TEXT
        );
CREATE TABLE venues (
            id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, name_kana TEXT,
            prefecture TEXT, city TEXT, aliases TEXT, capacity INTEGER,
            sort_order INTEGER NOT NULL DEFAULT 0
        );
CREATE INDEX idx_anniversaries_brand ON anniversaries(brand_id);
CREATE INDEX idx_anniversaries_date ON anniversaries(date);
CREATE INDEX idx_costume_wears_costume ON costume_wears(costume_id);
CREATE INDEX idx_costume_wears_item ON costume_wears(setlist_item_id);
CREATE INDEX idx_costume_wears_show ON costume_wears(show_id);
CREATE INDEX idx_costumes_brand ON costumes(brand_id);
CREATE INDEX idx_creators_name ON creators(name);
CREATE INDEX idx_events_is_solo ON events(is_solo);
CREATE INDEX idx_idol_facets_idol ON idol_facets(idol_id, facet);
CREATE INDEX idx_idol_hairstyles_idol ON idol_hairstyles(idol_id, sort_order);
CREATE UNIQUE INDEX idx_idol_hairstyles_label ON idol_hairstyles(idol_id, label);
CREATE UNIQUE INDEX idx_idol_hairstyles_main ON idol_hairstyles(idol_id) WHERE is_main = 1;
CREATE INDEX idx_idol_voice_actors_idol ON idol_voice_actors(idol_id);
CREATE INDEX idx_idols_attribute ON idols(attribute);
CREATE INDEX idx_idols_is_external ON idols(is_external);
CREATE INDEX idx_setlist_items_show ON setlist_items(show_id);
CREATE INDEX idx_setlist_items_song ON setlist_items(song_id);
CREATE INDEX idx_setlist_performers_idol ON setlist_performers(idol_id);
CREATE INDEX idx_show_cast_idol ON show_cast(idol_id);
CREATE INDEX idx_show_tickets_show ON show_tickets(show_id);
CREATE INDEX idx_shows_date ON shows(date);
CREATE INDEX idx_shows_event ON shows(event_id);
CREATE INDEX idx_shows_venue_id ON shows(venue_id);
CREATE INDEX idx_song_facets_song ON song_facets(song_id, facet);
CREATE INDEX idx_song_units_song ON song_units(song_id);
CREATE INDEX idx_song_units_unit ON song_units(unit_id);
CREATE INDEX idx_songs_brand ON songs(brand_id);
CREATE INDEX idx_songs_composer ON songs(composer);
CREATE INDEX idx_songs_series_group ON songs(series_group);
CREATE INDEX idx_songs_unit_version ON songs(unit_version_id);
CREATE INDEX idx_staff_birthday ON staff(birthday);
CREATE INDEX idx_staff_brand ON staff(brand_id);
CREATE INDEX idx_ticket_sales_event ON ticket_sales(event_id);
CREATE INDEX idx_song_streams_song ON song_streams(song_id);
CREATE INDEX idx_unit_versions_unit ON unit_versions(unit_id);
CREATE INDEX idx_venue_halls_venue ON venue_halls(venue_id);
CREATE INDEX idx_venue_names_venue ON venue_names(venue_id);
