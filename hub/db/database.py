import os
from pathlib import Path

from sqlalchemy import create_engine, event, text
from sqlalchemy.orm import DeclarativeBase, sessionmaker

_default_db_path = Path.home() / ".grovia" / "hub.db"
DATABASE_URL = os.getenv("GROVIA_DB_URL", f"sqlite:///{_default_db_path}")

engine = create_engine(DATABASE_URL, connect_args={"check_same_thread": False})


@event.listens_for(engine, "connect")
def _set_sqlite_pragmas(dbapi_conn, connection_record):
    cursor = dbapi_conn.cursor()
    cursor.execute("PRAGMA foreign_keys=ON")
    cursor.close()


SessionLocal = sessionmaker(bind=engine)


class Base(DeclarativeBase):
    pass


# M1: parse the actual SQLite file path from DATABASE_URL so chmod targets the right file
if DATABASE_URL.startswith("sqlite:///") and not DATABASE_URL.endswith(":memory:"):
    _db_file_path = Path(DATABASE_URL.replace("sqlite:///", ""))
    if _db_file_path.is_absolute():
        _actual_db_path = _db_file_path
    else:
        _actual_db_path = Path.cwd() / _db_file_path
else:
    _actual_db_path = None


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def init_db():
    # M1: use the parsed path for directory creation and chmod
    if _actual_db_path is not None:
        os.makedirs(_actual_db_path.parent, exist_ok=True)
        # ADR-005: restrict directory so WAL/SHM companion files are inaccessible to other users
        os.chmod(_actual_db_path.parent, 0o700)
    with engine.connect() as conn:
        conn.execute(text("PRAGMA journal_mode=WAL"))
        conn.execute(text("PRAGMA foreign_keys = ON"))
        conn.commit()
    Base.metadata.create_all(bind=engine)
    if _actual_db_path is not None and _actual_db_path.exists():
        os.chmod(_actual_db_path, 0o600)
