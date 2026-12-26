"""一覧の並び順を組み立てる層。"""

# 画面から名前で選べる、固定の並び順
FIXED_ORDERS = {
    "newest": "published_at DESC, id DESC",
    "title": "title ASC, id ASC",
}


def fixed(name):
    """名前で選ぶ固定の並び順。知らない名前なら KeyError。"""
    return FIXED_ORDERS[name]


def by_codes(table, codes):
    """識別名を指定された順に並べる。"""
    whens = " ".join(f"WHEN {table}.code = '{code}' THEN {i}" for i, code in enumerate(codes))
    return f"CASE {whens} ELSE {len(codes)} END"
