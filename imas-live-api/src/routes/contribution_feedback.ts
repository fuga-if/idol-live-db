// routes/contribution_feedback.ts — データを入れた人への手応えと、公演ページの奥付の入口。
// 本体は contribution_feedback.ts。ここは道順だけ。

import { accountDocs } from "./account_doc";
import {
  handleGetMyFeedback, handleGetShowCredits, handlePostCreditOptIn, handlePostShowViews,
} from "../contribution_feedback";
import type { Route } from "../routing";
import { decodePathParam } from "./guards";

export const contributionFeedbackRoutes: readonly Route[] = [
  { method: "GET", path: "/me/feedback", handler: (ctx) => handleGetMyFeedback(ctx), doc: accountDocs.feedback },
  { method: "POST", path: "/shows/views", handler: (ctx) => handlePostShowViews(ctx), doc: accountDocs.showViews },
  { method: "POST", path: "/users/me/credit", handler: (ctx) => handlePostCreditOptIn(ctx), doc: accountDocs.creditOptIn },
  {
    method: "GET", path: "/shows/:showId/credits", handler: (ctx, p) => {
      const showId = decodePathParam(ctx, p.showId, "show_id");
      if (showId instanceof Response) return showId;
      return handleGetShowCredits(ctx, showId);
    },
    doc: accountDocs.showCredits,
  },
];
