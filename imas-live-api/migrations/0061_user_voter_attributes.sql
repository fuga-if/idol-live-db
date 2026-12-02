-- 投票に添える属性 (性別・年代・P になった年・担当ブランドを添えるか・はじめての投票で聞いたか)。
-- これまで端末にだけ持っていたものを、ログインしたアカウント (users 行) に持たせる。
-- 機種変更や 2 台目でも聞き直さず、同じ属性が以後の投票すべてに添えられる。
-- 値は JSON 1 つ (imas-core の VoterAttributes の形。キーは snake_case)。NULL はまだ保存していない。
-- どの属性も任意。退会 (DELETE /users/me) で users 行と一緒に消える。
ALTER TABLE users ADD COLUMN voter_attrs TEXT;
