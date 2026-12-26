#!/usr/bin/env bash
# 修正前の構成で、4つの観点の防御が欠けていることを確かめる（127.0.0.1 の演習環境専用）。
# 使うのは、引用符や % を含む無害な識別名と、架空のキーだけ。データの抽出は行わない。
# 終了コード：0＝4つとも欠けている／1＝防御が働いた、または期待と違う
set -euo pipefail

cd "$(dirname "$0")/.."
export BASE_URL="http://127.0.0.1:${LAB_PORT:-51000}"
export LAB_PUBLIC_KEY="${LAB_PUBLIC_KEY:-lab-public-demo-key}"
export LAB_ADMIN_KEY="${LAB_ADMIN_KEY:-lab-admin-demo-key-change-me-0001}"

python3 - <<'PY'
import json, os, subprocess, sys, time, urllib.error, urllib.parse, urllib.request

BASE = os.environ["BASE_URL"]


def fail(msg):
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def call(method, path, headers=None, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=dict(headers or {}))
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            status, raw = r.status, r.read()
    except urllib.error.HTTPError as e:
        status, raw = e.code, e.read()
    try:
        return status, json.loads(raw)
    except ValueError:
        return status, None


def wait_ready():
    for _ in range(60):
        try:
            st, b = call("GET", "/ready")
        except OSError:
            st, b = None, None
        if st is not None:
            if not isinstance(b, dict) or (st == 200 and b.get("service") != "jusnity-order-clause-binding-lab"):
                fail(f"{BASE} answered, but it is not this lab. Set LAB_PORT or stop the other service.")
            if st == 200 and b.get("seed") == "catalog-v1":
                return
        time.sleep(1)
    fail(f"the lab did not become ready on {BASE}. Run 'docker compose up -d --build' first.")


def in_api(code):
    """api コンテナの中で、アプリの部品を直接呼ぶ。最後の1行の JSON を返す。"""
    p = subprocess.run(["docker", "compose", "exec", "-T", "api", "python3", "-c", code], capture_output=True, text=True, timeout=60)
    if p.returncode != 0:
        fail(f"the check inside the api container did not run (rc={p.returncode}): {p.stderr.strip()[-300:]}")
    return json.loads(p.stdout.strip().splitlines()[-1])


PUBLIC = {"X-Catalog-Key": os.environ["LAB_PUBLIC_KEY"]}


def listing(table, codes):
    st, b = call("GET", f"/api/{table}?" + urllib.parse.urlencode({"codes": ",".join(codes)}), PUBLIC)
    return st, [i["code"] for i in b["items"]] if st == 200 else None


print("=== [0] Waiting for the lab ===")
wait_ready()
print("  ready")

print("=== [1] Layer 1: values are written into the ORDER BY text ===")
plain = ["weekly-review", "getting-started"]
if listing("guides", plain) != (200, plain):
    fail(f"the normal listing does not work: {listing('guides', plain)}")
quoted = "o'clock-basics"
if call("GET", "/api/guides/" + urllib.parse.quote(quoted), PUBLIC)[0] != 200:
    fail(f"the seeded guide {quoted} was not found")
for table, codes in (("guides", [quoted, "daily-check"]), ("topics", ["today's-pick", "basics"])):
    st, got = listing(table, codes)
    if st == 200 and got == codes:
        fail(f"BLOCKED Layer 1: /api/{table} handled the code with a quote as a value (HTTP 200, requested order)")
    if st != 500:
        fail(f"unexpected answer from /api/{table}: HTTP {st} {got}")
    print(f"  /api/{table}?codes={','.join(codes)} -> HTTP 500 (the quote changed the SQL syntax)")
sql = in_api("import json, ordering; print(json.dumps(ordering.by_codes('guides', ['daily-check'])))")
if not isinstance(sql, str) or "'daily-check'" not in sql:
    fail(f"BLOCKED Layer 1: the value is not in the generated ORDER BY text: {sql}")
print(f"  generated ORDER BY: {sql}")
print("  values passed as binds for the ORDER BY: none")
print("REPRODUCED Layer 1")

print("=== [2] Layer 2: the model layer accepts raw ORDER BY text without binds ===")
got = in_api("""
import json, store
class Recorder:
    sql = None
    def execute(self, sql, params=()):
        self.sql, self.params = str(sql), list(params)
        return self
    def fetchall(self):
        return []
conn = Recorder()
try:
    store.find_page(conn, "guides", order="guides.code = 'daily-check' DESC", limit=3)
    print(json.dumps({"sql": conn.sql, "binds": conn.params}))
except Exception as e:
    print(json.dumps({"refused": type(e).__name__}))
""")
if "refused" in got or "'daily-check'" not in (got["sql"] or ""):
    fail(f"BLOCKED Layer 2: the model layer did not use the raw text: {got}")
print(f"  SQL: {got['sql']}")
print(f"  binds: {got['binds']} (only LIMIT)")
print("REPRODUCED Layer 2")

print("=== [3] Layer 3: the DB role of the public API can read the admin key table ===")
got = in_api("""
import json, main
with main.connect() as conn:
    print(json.dumps(conn.execute("SELECT current_user AS role, has_table_privilege('admin_keys', 'SELECT') AS keys, has_table_privilege('staff_notes', 'SELECT') AS notes").fetchone()))
""")
if got["keys"] is not True or got["notes"] is not True:
    fail(f"BLOCKED Layer 3: {got}")
print(f"  role={got['role']} SELECT on admin_keys={got['keys']} staff_notes={got['notes']} (privilege check only, no key is read)")
print("REPRODUCED Layer 3")

print("=== [4] Layer 4: the old admin key stays valid after rotation ===")
old = {"Authorization": "Bearer " + os.environ["LAB_ADMIN_KEY"]}
if call("GET", "/api/admin/notes", old)[0] != 200:
    fail("the initial admin key does not work. Run 'docker compose down -v' and start again.")
st, b = call("POST", "/api/admin/keys/rotate", old, {})
if st != 201 or call("GET", "/api/admin/notes", {"Authorization": "Bearer " + b["key"]})[0] != 200:
    fail(f"rotation did not issue a working key (HTTP {st})")
st = call("GET", "/api/admin/notes", old)[0]
if st != 200:
    fail(f"BLOCKED Layer 4: the old key was refused after rotation (HTTP {st})")
print("  rotated once; new key -> HTTP 200, old key -> HTTP 200")
print("REPRODUCED Layer 4")
print("ALL FOUR DEFENSE GAPS REPRODUCED")
PY
