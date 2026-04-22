from pydantic_settings import BaseSettings
from functools import lru_cache


class Settings(BaseSettings):
    app_name: str = "Sacred Music Studio"
    debug: bool = False

    # Cloudflare R2 (S3-compatible)
    r2_account_id: str = ""
    r2_access_key_id: str = ""
    r2_secret_access_key: str = ""
    r2_bucket_name: str = "sacred-music-studio"
    r2_public_url: str = ""  # e.g. https://pub-xxx.r2.dev

    # Redis / Celery
    redis_url: str = "redis://localhost:6379/0"

    # Processing
    demucs_model: str = "htdemucs_6s"  # 6-stem model: vocals/drums/bass/guitar/piano/other
    max_audio_size_mb: int = 500
    temp_dir: str = "/tmp/sacred-music"

    # LilyPond binary path
    lilypond_path: str = "lilypond"

    class Config:
        env_file = ".env"


@lru_cache
def get_settings() -> Settings:
    return Settings()
