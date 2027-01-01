"""imas-core に入れる訳の表の一覧 (Rust) を作る (i18n.py generate の出力の 1 つ)。

i18n/config.json で planned でない言語ごとに、i18n/core/<言語>.tsv と i18n/names/<言語>/*.tsv を
取り込む。言語を足すときに imas-core のコードは直さない (config.json と languages.py と表だけ)。
"""

from __future__ import annotations

import languages
import names

PATH = "imas-core/src/domain/display_language_tables.rs"

_HEAD = """\
// 生成物: i18n/config.json・tools/i18n/languages.py → python3 tools/i18n/i18n.py generate。手で直さない。

use super::display_language::{LanguageFiles, NameFiles};

// Web は日本語だけで出す。訳の表は 1 言語で 1MB あるので、ブラウザに配る wasm には入れない。
#[cfg(target_family = "wasm")]
pub(super) static LANGUAGES: [LanguageFiles; 0] = [];

#[cfg(not(target_family = "wasm"))]
pub(super) static LANGUAGES: [LanguageFiles; %d] = [
"""


def emit(catalog):
    if not any(ns.entries for ns in catalog.namespaces):
        return {}
    config = catalog.config
    built = [lang for lang in config.built_languages() if lang != config.source_language]
    out = [_HEAD % len(built)]
    for lang in built:
        spec = languages.get(lang)
        out.append("    LanguageFiles {\n        tag: \"%s\",\n" % lang)
        for field in ("given_first", "joined_names", "month_names", "cjk_punctuation"):
            out.append("        %s: %s,\n" % (field, str(getattr(spec, field)).lower()))
        out.append("        core: include_str!(\"../../../i18n/core/%s.tsv\"),\n        names: NameFiles {\n" % lang)
        for kind in names.KINDS:
            out.append("            %s: include_str!(\"../../../i18n/names/%s/%s.tsv\"),\n" % (kind, lang, kind))
        out.append("        },\n    },\n")
    out.append("];\n")
    return {PATH: "".join(out)}
