"""一覧を読むモデル層。公開 API のすべての一覧がここを通る。"""

COLUMNS = {
    "guides": "code, title, summary, published_at",
    "topics": "code, title, published_at",
}


def find_page(conn, table, *, codes=None, order=None, limit=20):
    """1ページ分の行を返す。order を省くと id の順。"""
    sql = f"SELECT {COLUMNS[table]} FROM {table}"
    params = []
    if codes is not None:
        sql += f" WHERE {table}.code = ANY(%s)"
        params.append(list(codes))
    sql += f" ORDER BY {order if order is not None else 'id'}"
    sql += " LIMIT %s"
    params.append(limit)
    return conn.execute(sql, params).fetchall()


def find_one(conn, table, code):
    sql = f"SELECT {COLUMNS[table]} FROM {table} WHERE code = %s"
    return conn.execute(sql, (code,)).fetchone()
