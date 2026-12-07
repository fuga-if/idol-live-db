//! 用語辞典 (記事) の Web の出面: 曲タグのページに載せる記事、言葉のページ (`/words/<id>/`)、
//! 索引 (`/glossary/`)。
//!
//! 本文の読み方はコア (`domain::articles::article_blocks`)、五十音の区切りも同じ規則
//! (`article_index`)。ここはリンクの行き先を Web のページの道に置き換え、ページを組むだけ。
//! **読むだけ。** 書くのはアプリ (ログインが要る)。

use super::context::{Ctx, GLOSSARY_PATH};
use super::lists::{collection_json_ld, Emitted};
use crate::domain::articles::{article_blocks, article_index, ArticleBlockView, ArticleIndexInput, ArticleRunView};
use crate::web_export::content;
use crate::web_export::dto::*;
use std::collections::HashMap;

/// 記事 1 本を Web の形に。行き先のページが無いリンクは文字だけにする。記事が無ければ `None`。
pub fn web_article(ctx: &Ctx, target_type: &str, target_id: &str) -> Option<WebArticle> {
    let row = ctx.community.article(target_type, target_id)?;
    let href = |kind: &str, id: &str| -> Option<String> {
        match kind {
            "song_tag" => ctx.tag_ranking.iter().any(|r| r.tag.id == id).then(|| ctx.tag_path(id)),
            "term" => ctx.word_path(id),
            "song" => ctx.song_ref(id).map(|r| r.path),
            "idol" => ctx.idol_ref(id).map(|r| r.path),
            "unit" => ctx.unit_ref(id).map(|r| r.path),
            "event" => ctx.event_ref(id).map(|r| r.path),
            "show" => ctx.show_ref(id).map(|r| r.path),
            _ => None,
        }
    };
    let runs = |runs: &[ArticleRunView]| -> Vec<WebArticleRun> {
        runs.iter()
            .map(|r| WebArticleRun {
                text: r.text.clone(),
                href: match (&r.link_kind, &r.link_id) {
                    (Some(k), Some(i)) => href(k, i),
                    _ => None,
                },
            })
            .collect()
    };
    let blocks: Vec<WebArticleBlock> = article_blocks(&row.body_md)
        .into_iter()
        .map(|b| match b {
            ArticleBlockView::Heading { text } => WebArticleBlock {
                kind: WebArticleBlockKind::Heading,
                runs: vec![WebArticleRun { text, href: None }],
                items: vec![],
            },
            ArticleBlockView::Paragraph { runs: r } => WebArticleBlock {
                kind: WebArticleBlockKind::Paragraph,
                runs: runs(&r),
                items: vec![],
            },
            ArticleBlockView::Bullets { items } => WebArticleBlock {
                kind: WebArticleBlockKind::List,
                runs: vec![],
                items: items.iter().map(|i| runs(i)).collect(),
            },
        })
        .collect();
    if blocks.is_empty() {
        return None;
    }
    Some(WebArticle {
        title: content::ARTICLE_SECTION_TITLE.to_string(),
        kind_label: match target_type {
            "term" => content::GLOSSARY_KIND_WORD,
            "song" => "曲",
            "idol" => "アイドル",
            "unit" => "ユニット",
            "event" => "ライブ",
            _ => content::GLOSSARY_KIND_SONG_TAG,
        }
        .to_string(),
        notice: row.is_initial_ai.then(|| content::ARTICLE_INITIAL_AI_NOTICE.to_string()),
        blocks,
        footnote: content::article_footnote(row.revision_count, row.editor_count),
        glossary_link: NavLink::new(content::GLOSSARY_LINK_LABEL, GLOSSARY_PATH),
    })
}

/// 記事の頭の文 (索引と検索結果の説明に使う)。
fn preview(markdown: &str) -> Option<String> {
    imas_article::parse(markdown, imas_article::Syntax::GLOSSARY).preview()
}

fn glossary_crumbs(leaf: Option<(&str, &str)>) -> Vec<Crumb> {
    let mut crumbs = vec![Ctx::crumb("ホーム", "/"), Ctx::crumb(content::GLOSSARY_TITLE, GLOSSARY_PATH)];
    if let Some((name, path)) = leaf {
        crumbs.push(Ctx::crumb(name, path));
    }
    crumbs
}

/// 言葉のページ (`/words/<id>/`)。記事のある言葉だけ。
pub fn word_pages(ctx: &Ctx) -> Vec<Emitted<WordPage>> {
    ctx.community
        .articles_of("term")
        .into_iter()
        .filter_map(|row| {
            let path = ctx.word_path(&row.target_id)?;
            let article = web_article(ctx, "term", &row.target_id)?;
            let title = row.target_id.clone();
            let key = ctx.key("words", &row.target_id)?.to_string();
            Some(Emitted {
                data: format!("glossary/words-{}.json", Ctx::param_key(&key)),
                route_kind: RouteKind::Word,
                param_key: Some(key),
                page: WordPage {
                    schema_version: SCHEMA_VERSION,
                    path: path.clone(),
                    seo: ctx.seo(
                        &title,
                        &content::word_page_description(&title, preview(&row.body_md).as_deref()),
                        &path,
                        None,
                        collection_json_ld(&title, &path),
                        glossary_crumbs(Some((&title, &path))),
                    ),
                    title,
                    article,
                },
                path,
            })
        })
        .collect()
}

/// 用語辞典の索引 (`/glossary/`)。Web にページのある記事 (曲タグ・言葉) を五十音で。
/// 1 本も無ければ出さない。
pub fn glossary_index(ctx: &Ctx) -> Option<Emitted<GlossaryPage>> {
    // 区切りはコアの article_index に任せる。id は種類を頭に付けて区別する。
    let mut targets: HashMap<String, (String, Option<&'static str>)> = HashMap::new();
    let mut inputs: Vec<ArticleIndexInput> = Vec::new();
    for r in &ctx.tag_ranking {
        if let Some(a) = ctx.community.article("song_tag", &r.tag.id) {
            let key = format!("song_tag:{}", r.tag.id);
            targets.insert(key.clone(), (ctx.tag_path(&r.tag.id), None));
            inputs.push(ArticleIndexInput {
                target_id: key,
                name: r.tag.name.clone(),
                preview: preview(&a.body_md),
                is_initial_ai: a.is_initial_ai,
                count: None,
            });
        }
    }
    for a in ctx.community.articles_of("term") {
        let Some(path) = ctx.word_path(&a.target_id) else { continue };
        let key = format!("term:{}", a.target_id);
        targets.insert(key.clone(), (path, Some(content::GLOSSARY_KIND_WORD)));
        inputs.push(ArticleIndexInput {
            target_id: key,
            name: a.target_id.clone(),
            preview: preview(&a.body_md),
            is_initial_ai: a.is_initial_ai,
            count: None,
        });
    }
    if inputs.is_empty() {
        return None;
    }
    let view = article_index(inputs);
    let sections: Vec<GlossarySection> = view
        .sections
        .into_iter()
        .map(|s| GlossarySection {
            label: s.label,
            items: s
                .rows
                .into_iter()
                .filter_map(|row| {
                    let (path, kind) = targets.get(&row.target_id)?;
                    Some(GlossaryItem {
                        name: row.name,
                        path: path.clone(),
                        kind_label: kind.map(str::to_string),
                        preview: row.has_article.then_some(row.subtitle),
                    })
                })
                .collect(),
        })
        .collect();
    let total = sections.iter().map(|s| s.items.len() as u32).sum();
    Some(Emitted {
        path: GLOSSARY_PATH.to_string(),
        data: "glossary/index.json".to_string(),
        route_kind: RouteKind::GlossaryIndex,
        param_key: None,
        page: GlossaryPage {
            schema_version: SCHEMA_VERSION,
            path: GLOSSARY_PATH.to_string(),
            title: content::GLOSSARY_TITLE.to_string(),
            lede: content::GLOSSARY_LEDE.to_string(),
            sections,
            total,
            seo: ctx.seo(
                content::GLOSSARY_TITLE,
                content::GLOSSARY_DESCRIPTION,
                GLOSSARY_PATH,
                None,
                collection_json_ld(content::GLOSSARY_TITLE, GLOSSARY_PATH),
                glossary_crumbs(None),
            ),
        },
    })
}

