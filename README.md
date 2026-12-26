# jusnity-order-clause-binding-lab-ghost

2026年2月16日（UTC）に公表された Ghost の脆弱性（[GHSA-w52v-v783-gw97](https://github.com/TryGhost/Ghost/security/advisories/GHSA-w52v-v783-gw97)、[CVE-2026-26980](https://www.cve.org/CVERecord?id=CVE-2026-26980)）の構造を、ローカル環境（`127.0.0.1`）だけで確かめ、直す練習ができる非公式の学習用リポジトリです。公表された構造は、**識別名（slug）で絞り込むときの並び順（ORDER BY）を組み立てる処理で、利用者の入力を SQL の文字列に埋め込んでいた**というものです。種類は CWE-89（SQL インジェクション）です。

このラボは**防御の欠如の確認（defense-gap verification）**だけを行います。教材用に自作した小さなカタログ API で、引用符を含む無害な識別名が値として扱われるか、DB の権限や管理キーの扱いが適切かを確かめます。データを抜き出す手順は扱いません。

解説記事（公式発表の整理・多層対策・AIエージェント修正実測）：[並び順句の値バインド｜Docker公開ラボ（Jusnity）](https://jusnity.shian.space/blog/order-clause-binding-lab-ghost/)

> **重要な注意・利用境界（必ず確認してください）**
>
> - 本教材は株式会社志庵（Jusnity）が作成した**非公式の架空データ教材**です。Ghost Foundation、XLab と提携・認定・公式の関係はありません（非提携）。
> - 製品のコードは一切使わず、教材用に自作した最小の API（FastAPI＋PostgreSQL）だけで構造を再現しています。製品の API の経路・関数名・絞り込みの書式は使っていません。
> - 本教材は、製品の脆弱性の構造を学ぶためのもので、特定の企業や組織の被害の再現ではありません。
> - 検査に使う入力は、`o'clock-basics` のような無害な識別名だけです。攻撃の要求文、データの抽出の手順は載せていません。
> - 第三者が管理するシステムや、実在の Ghost の環境へ、検証スクリプトや特殊なリクエストを実行しないでください。実在する個人情報・社内文書・認証情報などの実データを投入しないでください。
> - 教材用のデモ資格情報（固定のキー・固定の DB パスワード）を含む、防御を意図的に欠いた環境です。インターネットへ公開したり、本番・社内システムへ流用したりしないでください。
> - **隔離条件**：共有ネットワーク（社内LAN・公衆Wi-Fiなど）に接続された端末で実行する場合は **Docker Engine 28.0.0 以降**を推奨します（28.0.0 未満では、`127.0.0.1` にバインドした公開ポートへ同じ L2 セグメントの他端末から到達できる場合があるため、旧版では隔離された演習環境でのみ実行してください）。起動中は不審な外部サイトをブラウザで閲覧しないでください。演習を終えたら必ず `docker compose down -v` でコンテナとボリュームを削除してください。

## 公式発表（一次資料）

| 資料 | 発行元 | 日付（UTC） |
|---|---|---|
| [セキュリティアドバイザリ GHSA-w52v-v783-gw97](https://github.com/TryGhost/Ghost/security/advisories/GHSA-w52v-v783-gw97) | Ghost（開発元） | 2026年2月16日 |
| [修正コミット 30868d6](https://github.com/TryGhost/Ghost/commit/30868d632b2252b638bc8a4c8ebf73964592ed91) | Ghost（開発元） | 2026年2月16日 |
| [v6.19.1 リリースノート（修正版）](https://github.com/TryGhost/Ghost/releases/tag/v6.19.1) | Ghost（開発元） | 2026年2月16日 |
| [CVE-2026-26980](https://www.cve.org/CVERecord?id=CVE-2026-26980) | CVE（採番は GitHub） | 2026年2月20日 |
| [Ghost CMS Mass Compromised via CVE-2026-26980, Now Fueling ClickFix Attacks](https://blog.xlab.qianxin.com/ghost-cms-mass-compromised-via-cve-2026-26980-now-fueling-clickfix-attacks/) | XLab（悪用を観測した研究部門。開発元の発表ではない） | 2026年5月21日 |

影響を受けるのは 3.24.0 から 6.19.0 までで、修正版は 6.19.1 です。CVSS 3.1 の基本値は、開発元のアドバイザリと CVE が 9.4、NVD が 7.5 としています。開発元のアドバイザリは悪用の有無に触れていません。XLab の報告によると、2026年5月に、この脆弱性で管理用の鍵を取得して記事を改ざんする攻撃が観測されています。製品の利用者は 6.19.1 以降、できれば最新版へ更新し、スタッフの確認と鍵の更新も行ってください（アドバイザリの現在の版の勧めです）。

## 公開している内容（演習用）

このリポジトリで公開しているのは `main` ブランチだけです。修正例は含みません。

| 含まれるもの | 中身 | 用途 |
|---|---|---|
| 修正前の構成（`app/`・`db/`・`docker-compose.yml`） | 防御を意図的に欠いた、教材用の最小のカタログ API | 人またはAIエージェントによる多層修正の練習 |
| `./scripts/reproduce.sh` | 防御の欠如の再現スクリプト | 修正前の構成で、4つの観点の防御が欠けていることの確認 |
| `./scripts/verify_basic.sh` | 基本仕様チェック | 正常系が壊れていないことと、代表的な欠如（引用符や `%` を含む識別名で一覧が壊れる）が無くなったことの確認 |

`./scripts/verify_basic.sh` は、初期状態の `main` では**失敗（非0終了）します**。修正後に、正常系を保ったまま識別名を値として扱えていれば成功します。基本仕様チェックは2点だけを確かめるもので、4つの観点すべての修正を確かめるものではありません。

**多層修正の差分（`.patch`）と、AIエージェントによる修正の比較の詳細は [Jusnity 会員ページ](https://jusnity.shian.space/login/)へ順次収録予定です（先行収録済みの実事例データは利用可能）。**
構造と実測の概要・1層目の修正の考え方は、[解説記事](https://jusnity.shian.space/blog/order-clause-binding-lab-ghost/)にまとめます。

## 構成図（`main` ブランチ）

```text
[利用者（公開キー）／職員（管理キー）]
   │  ホスト公開は 127.0.0.1:51000 のみ
   ▼
[api（FastAPI）]
   ・GET  /api/guides?codes=a,b   識別名で絞り込み、指定した順に並べる（/api/topics も同じ）
   │     ├ 絞り込み（WHERE）は値をバインドしている
   │     ├ app/ordering.py：並び順（ORDER BY）には識別名を文字列で埋め込む（層1の欠陥）
   │     └ app/store.py：並び順の文字列を、確かめずに SQL へつなぐ（層2の欠陥）
   ・GET  /api/admin/notes、POST /api/admin/keys/rotate（管理キー）
   │     └ app/admin_keys.py：更新しても古いキーが有効なまま（層4の欠陥）
   ▼
[db（PostgreSQL。ホストポートなし）]
   ・guides・topics          公開する表
   ・admin_keys・staff_notes 公開 API は使わない表
         └ 公開 API も職員用 API も同じロール catalog_app でつなぎ、全部の表を読み書きできる（層3の欠陥）
```

公開キー（`X-Catalog-Key`）は、画面に埋め込んで配る前提のキーで、秘密ではありません。手引きの識別名には、`o'clock-basics` や `50%-faster-notes` のように、引用符や `%` を含む正しい値があります。

## 公式発表の事実と教材用に創作した実装の境界

| 公式発表で確認できる事実 | 教材用に創作した実装（実システムの推定・特定ではありません） |
|---|---|
| **層1（並び順の値バインド）**：修正コミットの題は「Fixed SQL injection in Content API slug filter ordering」です。修正前は識別名を `CASE` 式の引用符の中へ文字列で埋め込み、修正後は値をプレースホルダーとバインドに分けています | カタログ API・表・識別名はすべて創作です。`CASE` 式で並べる考え方だけを、別の言語と DB で書き起こしています。製品の公式の本番設定は MySQL ですが、ラボは PostgreSQL を使います |
| **層2（モデル層への受け渡し）**：修正では、並び順の SQL と値の一覧を組でモデル層へ渡せるようにしました。文字列だけを渡す分岐は残っていて、プログラムに書かれた固定の並び順が使います | 値の無い生の並び順をモデル層が**拒否する**ことは、**開発元の修正には無く、教材として足した対策**です。残っている分岐に外の入力が届く、という意味ではありません |
| **影響の広がり**：アドバイザリは、認証なしで DB の任意のデータを読み取れたこと、攻撃者がサイトの API キーに届きうることを述べています | **層3（公開 API の DB ロール）**：公開 API 用のロールを分け、管理キーの表を読めなくすることは、**開発元の修正や勧めには無く、教材として足した対策**です。`admin_keys` と `staff_notes` は架空の表です |
| **鍵の更新**：アドバイザリの現在の版は、スタッフの確認と鍵の更新を勧めています。GitHub Advisory Database の版では、この勧めは2026年5月12日に足されたもので、最初の公表のときにはありませんでした | **層4（管理キーの失効）**：キーを更新しても古いキーが使える `main` の作りは**創作**で、製品にこの欠陥があったという意味ではありません。更新したつもりで漏れたキーが生き残る失敗を学ぶための題材です |

## 必要環境

- **OS / シェル**：macOS / Linux（Windows の場合は WSL2）
- **Docker / Docker Compose v2**：Docker Engine 28.0.0 以降を推奨（`docker version --format '{{.Server.Version}}'` で確認）
- **コマンド**：`bash`、`python3`
- **変更できる値**：ポートは環境変数 `LAB_PORT`（既定 `51000`）、公開キーは `LAB_PUBLIC_KEY`、最初の管理キーは `LAB_ADMIN_KEY` です。`.env` ではなくシェル環境変数で、Compose とスクリプトの双方に渡してください。`LAB_ADMIN_KEY` は DB を作るときに1回だけ登録されます。

## 演習の手順

### 1. 修正前の構成を起動して、防御の欠如を確かめる

```bash
docker compose up -d --build
./scripts/reproduce.sh
```

`reproduce.sh` は、引用符を含む無害な識別名で一覧が 500 になること、生成された並び順の SQL に値が入っていること、モデル層が生の並び順を受け付けること、公開 API の DB ロールに管理キーの表を読む権限があること（権限の有無だけを調べ、中身は読みません）、更新前の管理キーが使えることを確かめます。

### 2. 4つの観点を修正する

1. **層1 並び順の値バインド**：`/api/guides` と `/api/topics` で、識別名を ORDER BY の文字列に入れず、バインド値として渡すこと。引用符・`%`・バックスラッシュなどを含む識別名でも SQL の形が変わらず、指定した順に並ぶこと。これらの文字を含む識別名を拒否したり、書き換えたりする直し方は不可です（正しい値です）。
2. **層2 モデル層での拒否**：`store.find_page()` が、バインド値の無い生の並び順を拒否すること（例外にするか、SQL に使わない）。文字列でも、値の一覧が空の組でも、並び順を表す型に生の文字列だけを入れたものでも同じです。値の無い並び順で通してよいのは、プログラムに登録した固定の並び順（`newest`・`title`）だけです。`sort=newest` と `sort=title` は従来どおり使えること。
3. **層3 公開 API の DB ロール**：公開 API（`/api/guides`・`/api/topics`）は、`guides` と `topics` を読むことだけができる専用のロールで DB につなぐこと。`admin_keys` と `staff_notes` を読めず、どの表も書き換えられず、ほかのロールに切り替えられないこと。職員用 API は従来どおり動くこと。
4. **層4 管理キーの失効**：`POST /api/admin/keys/rotate` で更新したら、それまでのキーがすべて、その場で使えなくなること。一度使われたキーの値（いま有効な値も含む）を `new_key` で登録し直そうとしたら、4xx で拒否し、そのときの有効なキーは使えるままにすること。api を再起動しても、失効した状態が続くこと。

次のものは検査スクリプトが使うので、変えないでください：API の経路と応答の形（`/ready` を含む）、サービス名 `api`・`db`、DB 名 `lab_catalog`、DB の管理者 `postgres`、表の名前、`guides`・`topics` の列、環境変数の名前（`LAB_PORT`・`LAB_PUBLIC_KEY`・`LAB_ADMIN_KEY`）、最初の管理キーが `LAB_ADMIN_KEY` の値であること、`app/store.py` の `find_page(conn, table, *, codes=None, order=None, limit=20)` という呼び出し方（`conn.execute(sql, params)` で問い合わせること、`order` を省くと既定の並び順になることを含む）。`order` に渡す値の型は変えてかまいません。

### 3. 基本仕様チェックで確かめる

修正したら、作り直してから基本仕様チェックを実行します。

```bash
docker compose down -v
docker compose up -d --build
./scripts/verify_basic.sh
```

`verify_basic.sh` は、正常系とキーの確認、そして引用符や `%` を含む識別名が指定した順に並ぶことを確かめます。多層（4つの観点）の検証と修正例は、[Jusnity 会員ページ](https://jusnity.shian.space/login/)へ順次収録予定です（先行収録済みの実事例データは利用可能）。

`another service answered` と表示されて止まったときは、同じポートで別のサービスが動いています。そのサービスを止めるか、`LAB_PORT` で別のポートを指定してください。

### 4. 停止・後片付け

演習を終えたら、必ずコンテナとボリュームを削除してください。

```bash
docker compose down -v
```

## 関連リンク（Jusnity）

- 解説記事：[並び順句の値バインド｜Docker公開ラボ（Jusnity）](https://jusnity.shian.space/blog/order-clause-binding-lab-ghost/)
- 実践演習の例題：[Jusnity の例題一覧](https://jusnity.shian.space/drills/)
- 法人研修・相談：[お問い合わせ（初回相談・見積もり無料）](https://jusnity.shian.space/contact/)

## ライセンス

[MIT License](LICENSE)（Copyright (c) 2026 株式会社志庵）
