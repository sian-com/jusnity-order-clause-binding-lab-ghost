-- 教材用の架空データだけを入れる（実在の組織・人物・鍵とは無関係）。
\getenv admin_key LAB_ADMIN_KEY

CREATE ROLE catalog_app LOGIN PASSWORD 'catalog_app_demo_pass';

CREATE TABLE guides (
  id           integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code         text NOT NULL UNIQUE,
  title        text NOT NULL,
  summary      text NOT NULL,
  published_at timestamptz NOT NULL
);

CREATE TABLE topics (
  id           integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code         text NOT NULL UNIQUE,
  title        text NOT NULL,
  published_at timestamptz NOT NULL
);

-- 職員だけが読む表（公開 API は使わない）
CREATE TABLE staff_notes (
  id   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  body text NOT NULL
);

CREATE TABLE admin_keys (
  id         integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  label      text NOT NULL,
  secret     text NOT NULL UNIQUE,
  active     boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO guides (code, title, summary, published_at) VALUES
  ('getting-started', 'A はじめての手引き',   '架空の手引き1', '2026-01-10 00:00:00+00'),
  ('daily-check',     'B 毎日の点検',         '架空の手引き2', '2026-02-10 00:00:00+00'),
  ('o''clock-basics', 'C 時刻の読み方の基本', '架空の手引き3', '2026-03-10 00:00:00+00'),
  ('50%-faster-notes','D 半分の時間で書くメモ','架空の手引き4', '2026-04-10 00:00:00+00'),
  ('weekly-review',   'E 週のふりかえり',     '架空の手引き5', '2026-05-10 00:00:00+00');

INSERT INTO topics (code, title, published_at) VALUES
  ('basics',        'A 基本',         '2026-01-05 00:00:00+00'),
  ('today''s-pick', 'B 今日のひとつ', '2026-02-05 00:00:00+00'),
  ('tools',         'C 道具',         '2026-03-05 00:00:00+00');

INSERT INTO staff_notes (body) VALUES
  ('架空の職員メモ：次回の更新は来週');

INSERT INTO admin_keys (label, secret) VALUES ('initial', :'admin_key');

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO catalog_app;
