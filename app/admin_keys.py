"""職員用 API の管理キー（すべて架空の値）。"""
import secrets


def find_active(conn, value):
    """有効なキーなら行を、そうでなければ None を返す。"""
    return conn.execute(
        "SELECT id, label FROM admin_keys WHERE secret = %s AND active", (value,)
    ).fetchone()


def rotate(conn, current, new_key=None):
    """新しいキーを登録して返す。new_key を省くと乱数で作る。"""
    value = new_key or "lab-admin-" + secrets.token_urlsafe(32)
    conn.execute(
        "INSERT INTO admin_keys (label, secret) VALUES (%s, %s)"
        " ON CONFLICT (secret) DO UPDATE SET active = true",
        (f"rotated-from-{current['id']}", value),
    )
    return value
