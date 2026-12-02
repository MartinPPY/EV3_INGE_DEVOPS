import os
from pathlib import Path
from dotenv import load_dotenv

# Load backend/.env when running locally; container env vars take precedence (override=False)
_backend_env = Path(__file__).resolve().parents[2] / ".env"
if _backend_env.exists():
    load_dotenv(dotenv_path=_backend_env, override=False)
load_dotenv(override=False)


class Settings:
    SERVICE_NAME: str = "orders-service"
    POSTGRES_USER: str = os.getenv("POSTGRES_USER", "microservices_user")
    POSTGRES_PASSWORD: str = os.getenv("POSTGRES_PASSWORD", "microservices_pass")
    POSTGRES_DB: str = os.getenv("POSTGRES_DB", "microservices_db")
    POSTGRES_HOST: str = os.getenv("POSTGRES_HOST", "localhost")
    POSTGRES_PORT: str = os.getenv("POSTGRES_PORT", "5432")
    DB_SCHEMA: str = os.getenv("DB_SCHEMA") or os.getenv("ORDERS_SCHEMA", "orders_svc")
    PRODUCTS_SERVICE_URL: str = os.getenv(
        "PRODUCTS_SERVICE_URL", "http://localhost:8001"
    ).rstrip("/")
    HTTP_TIMEOUT: float = float(os.getenv("HTTP_TIMEOUT", "5.0"))
    DB_CONNECT_MAX_RETRIES: int = int(os.getenv("DB_CONNECT_MAX_RETRIES", "10"))
    DB_CONNECT_RETRY_DELAY: float = float(os.getenv("DB_CONNECT_RETRY_DELAY", "2"))

    @property
    def DATABASE_URL(self) -> str:
        url = os.getenv("DATABASE_URL")
        if url:
            return url
        return (
            f"postgresql+psycopg://{self.POSTGRES_USER}:{self.POSTGRES_PASSWORD}"
            f"@{self.POSTGRES_HOST}:{self.POSTGRES_PORT}/{self.POSTGRES_DB}"
        )


settings = Settings()
