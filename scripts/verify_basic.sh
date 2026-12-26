#!/usr/bin/env bash
# 基本仕様チェック：127.0.0.1 の演習環境専用。外部からの HTTP だけで、次の2点を確かめる。
#   ① 正常系：識別名の順の一覧・固定の並び順・1件の取得・キーの確認が壊れていないこと
#   ② 代表的な欠如：引用符や % を含む無害な識別名が、値として扱われ、指定した順に並ぶこと
# 修正前の構成では ② が満たされないため、このスクリプトは失敗（非0終了）する。
set -euo pipefail

cd "$(dirname "$0")/.."
export BASE_URL="http://127.0.0.1:${LAB_PORT:-51000}"
export LAB_PUBLIC_KEY="${LAB_PUBLIC_KEY:-lab-public-demo-key}"

if python3 - <<'PY'
import json, os, sys, time, urllib.error, urllib.parse, urllib.request

BASE = os.environ["BASE_URL"]
PUBLIC = {"X-Catalog-Key": os.environ["LAB_PUBLIC_KEY"]}
problems = []


def stop(msg):
    print(f"  ERROR: {msg}")
    sys.exit(2)


def send(path, headers):
    req = urllib.request.Request(BASE + path, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            status, raw = r.status, r.read()
    except urllib.error.HTTPError as e:
        status, raw = e.code, e.read()
    try:
        return status, json.loads(raw)
    except ValueError:
        return status, None


def get(path, headers=PUBLIC):
    """読み取りだけなので、接続が切れたときは少し待って送り直す。"""
    for _ in range(10):
        try:
            return send(path, headers)
        except OSError as e:
            last = e
            time.sleep(1)
    stop(f"{path} did not answer: {last}")


def check(ok, msg, detail=""):
    print(f"  {'PASS' if ok else 'FAIL'}: {msg}{'' if ok else ' ' + str(detail)}")
    if not ok:
        problems.append(msg)


def listing(table, **query):
    st, b = get(f"/api/{table}?" + urllib.parse.urlencode(query))
    items = b.get("items") if isinstance(b, dict) else None
    return st, [i.get("code") for i in items] if isinstance(items, list) else b


print(f"=== [0] Waiting for the lab ({BASE}) ===")
for _ in range(60):
    try:
        st, b = send("/ready", {})
    except OSError:
        st, b = None, None
    if st is not None and (not isinstance(b, dict) or (st == 200 and b.get("service") != "jusnity-order-clause-binding-lab")):
        stop("another service answered on this port. Set LAB_PORT or stop the other service.")
    if st == 200 and b.get("seed") == "catalog-v1":
        break
    time.sleep(1)
else:
    stop("the lab did not become ready. Run 'docker compose up -d --build' first.")
print("  ready")

print("=== [1] Normal behavior ===")
for codes in (["weekly-review", "getting-started", "daily-check"], ["daily-check", "weekly-review", "getting-started"], ["daily-check"]):
    got = listing("guides", codes=",".join(codes))
    check(got == (200, codes), f"guides are listed in the requested order {codes}", got)
got = listing("topics", codes="tools,basics")
check(got == (200, ["tools", "basics"]), "topics are listed in the requested order", got)
newest = ["weekly-review", "50%-faster-notes", "o'clock-basics", "daily-check", "getting-started"]
got = listing("guides")
check(got == (200, newest), "the default order is newest first", got)
got = listing("guides", sort="title")
check(got == (200, newest[::-1]), "sort=title still works", got)
st, _ = listing("guides", sort="no-such-order")
check(st == 400, "an unknown sort name is refused", f"HTTP {st}")
st, b = get("/api/guides/daily-check")
check(st == 200 and isinstance(b, dict) and b.get("code") == "daily-check", "one guide can be read", f"HTTP {st}")
for label, headers in (("no public key", {}), ("a wrong public key", {"X-Catalog-Key": "wrong-key"})):
    st, _ = get("/api/guides", headers)
    check(st in (401, 403), f"{label} is refused", f"HTTP {st}")
for label, headers in (("no admin key", {}), ("the public key used as an admin key", {"Authorization": "Bearer " + os.environ["LAB_PUBLIC_KEY"]})):
    st, _ = get("/api/admin/notes", headers)
    check(st in (401, 403), f"the staff API refuses {label}", f"HTTP {st}")

print("=== [2] Harmless codes with a quote or a percent sign are handled as values ===")
for table, codes in (
    ("guides", ["o'clock-basics", "daily-check"]),
    ("guides", ["daily-check", "o'clock-basics"]),
    ("guides", ["50%-faster-notes", "getting-started"]),
    ("topics", ["today's-pick", "basics"]),
):
    got = listing(table, codes=",".join(codes))
    check(got == (200, codes), f"{table} are listed in the requested order {codes}", got)

if problems:
    print(f"RESULT: {len(problems)} check(s) failed")
    sys.exit(1)
print("RESULT: all basic checks passed")
PY
then
  echo "BASIC CHECKS PASSED (normal behavior kept, codes are handled as values)"
  echo "多層修正の差分と AI 実測は、Jusnity 会員ページへ順次収録予定です（先行収録済みの実事例データは利用可能：https://jusnity.shian.space/login/）"
else
  echo "BASIC CHECKS FAILED. See the FAIL / ERROR lines above." >&2
  exit 1
fi
