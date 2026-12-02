from collections.abc import Generator
import logging
import re
import time

from sqlalchemy import create_engine, text
from sqlalchemy.exc import OperationalError
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

from app.config import settings

logger = logging.getLogger(__name__)

_SCHEMA_NAME_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


class Base(DeclarativeBase):
    pass


engine = create_engine(
    settings.DATABASE_URL,
    pool_pre_ping=True,
)

SessionLocal = sessionmaker(
    bind=engine,
    autocommit=False,
    autoflush=False,
    class_=Session,
)


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def init_db() -> None:
    """Ensure service schema and tables exist on startup with connection retries."""
    schema = settings.DB_SCHEMA
    if not _SCHEMA_NAME_RE.match(schema):
        raise ValueError(f"Invalid PostgreSQL schema name: {schema!r}")

    # Import models before calling Base.metadata.create_all
    from app import models  # noqa: F401

    last_error: Exception | None = None
    for attempt in range(1, settings.DB_CONNECT_MAX_RETRIES + 1):
        try:
            with engine.begin() as conn:
                conn.execute(text(f'CREATE SCHEMA IF NOT EXISTS "{schema}"'))
            Base.metadata.create_all(bind=engine)
            logger.info(
                "Database initialized: schema '%s' and tables are ready.",
                schema,
            )
            return
        except OperationalError as exc:
            last_error = exc
            logger.warning(
                "Database connection attempt %d/%d failed: %s. Retrying in %.1fs...",
                attempt,
                settings.DB_CONNECT_MAX_RETRIES,
                exc,
                settings.DB_CONNECT_RETRY_DELAY,
            )
            if attempt < settings.DB_CONNECT_MAX_RETRIES:
                time.sleep(settings.DB_CONNECT_RETRY_DELAY)

    raise RuntimeError(
        f"Could not initialize database after {settings.DB_CONNECT_MAX_RETRIES} attempts"
    ) from last_error
