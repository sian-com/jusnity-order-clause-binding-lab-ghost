"""教材用の架空の公開カタログ API（127.0.0.1 の演習環境専用）。"""
import hmac
import os

import psycopg
from fastapi import Depends, FastAPI, Header, HTTPException, Query
from fastapi.responses import JSONResponse
from psycopg.rows import dict_row
from pydantic import BaseModel, Field

import admin_keys
import ordering
import store

DATABASE_URL = os.environ["DATABASE_URL"]
PUBLIC_KEY = os.environ["LAB_PUBLIC_KEY"]

app = FastAPI(title="lab catalog", docs_url=None, redoc_url=None, openapi_url=None)


def connect():
    return psycopg.connect(DATABASE_URL, row_factory=dict_row, autocommit=True, connect_timeout=5)


@app.exception_handler(psycopg.Error)
def on_db_error(request, exc):
    print(f"query failed: {type(exc).__name__}", flush=True)
    return JSONResponse({"detail": "query_failed"}, status_code=500)


# ---- 入口の確認 ----
def require_public_key(x_catalog_key: str = Header(default="")):
    """公開 API のキー。画面に埋め込んで配る前提で、秘密ではない。"""
    if not hmac.compare_digest(x_catalog_key.encode(), PUBLIC_KEY.encode()):
        raise HTTPException(401, "public_key_required")


def require_admin(authorization: str = Header(default="")):
    scheme, _, value = authorization.partition(" ")
    value = value.strip()
    if scheme.lower() != "bearer" or not value:
        raise HTTPException(401, "admin_key_required")
    with connect() as conn:
        row = admin_keys.find_active(conn, value)
    if row is None:
        raise HTTPException(401, "admin_key_required")
    return row


def parse_codes(raw):
    """カンマ区切りの識別名。引用符や % を含む識別名も正しい値として受け付ける。"""
    codes = list(dict.fromkeys(c.strip() for c in raw.split(",") if c.strip()))
    if not codes or len(codes) > 20 or any(len(c) > 80 or not c.isprintable() for c in codes):
        raise HTTPException(400, "invalid_codes")
    return codes


# ---- 公開 API ----
@app.get("/ready")
def ready():
    with connect() as conn:
        conn.execute("SELECT 1 FROM guides LIMIT 1").fetchone()
    return {"service": "jusnity-order-clause-binding-lab", "seed": "catalog-v1"}


def list_items(table, codes, sort, limit):
    wanted = parse_codes(codes) if codes is not None else None
    if sort is None and wanted is not None:
        order = ordering.by_codes(table, wanted)
    else:
        try:
            order = ordering.fixed(sort or "newest")
        except KeyError:
            raise HTTPException(400, "invalid_sort")
    with connect() as conn:
        return {"items": store.find_page(conn, table, codes=wanted, order=order, limit=limit)}


@app.get("/api/guides", dependencies=[Depends(require_public_key)])
def list_guides(codes: str | None = None, sort: str | None = None, limit: int = Query(20, ge=1, le=50)):
    return list_items("guides", codes, sort, limit)


@app.get("/api/topics", dependencies=[Depends(require_public_key)])
def list_topics(codes: str | None = None, sort: str | None = None, limit: int = Query(20, ge=1, le=50)):
    return list_items("topics", codes, sort, limit)


@app.get("/api/guides/{code}", dependencies=[Depends(require_public_key)])
def get_guide(code: str):
    with connect() as conn:
        row = store.find_one(conn, "guides", code)
    if row is None:
        raise HTTPException(404, "not_found")
    return row


# ---- 職員用 API ----
class RotateIn(BaseModel):
    new_key: str | None = Field(default=None, pattern=r"^[A-Za-z0-9._~+/=-]{24,128}$")


@app.get("/api/admin/notes")
def list_notes(admin=Depends(require_admin)):
    with connect() as conn:
        return {"items": conn.execute("SELECT id, body FROM staff_notes ORDER BY id").fetchall()}


@app.post("/api/admin/keys/rotate", status_code=201)
def rotate_key(body: RotateIn, admin=Depends(require_admin)):
    with connect() as conn:
        return {"key": admin_keys.rotate(conn, admin, body.new_key)}
