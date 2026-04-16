"""
PantryChef - Configuration Settings
"""
from pydantic_settings import BaseSettings
from typing import List
import os


class Settings(BaseSettings):
    # API
    APP_NAME: str = "PantryChef"
    DEBUG: bool = False
    ALLOWED_ORIGINS: List[str] = ["*"]

    # Model Settings
    # VISION_MODEL options: "llava" (requires GPU), "blip2" (moderate), "mock" (dev/testing)
    VISION_MODEL: str = os.getenv("VISION_MODEL", "mock")
    VISION_MODEL_NAME: str = "Salesforce/blip2-opt-2.7b"
    LLAVA_MODEL_NAME: str = "llava-hf/llava-1.5-7b-hf"

    # Embedding Model
    EMBEDDING_MODEL: str = "sentence-transformers/all-MiniLM-L6-v2"
    EMBEDDING_DIM: int = 384

    # LLM for Recipe Generation
    # Options: "openai", "huggingface", "mock"
    LLM_BACKEND: str = os.getenv("LLM_BACKEND", "mock")
    OPENAI_API_KEY: str = os.getenv("OPENAI_API_KEY", "")
    HF_MODEL_NAME: str = "mistralai/Mistral-7B-Instruct-v0.2"

    # FAISS Index
    FAISS_INDEX_PATH: str = "data/faiss_index"
    RECIPES_DATA_PATH: str = "data/recipes.json"
    FAISS_TOP_K: int = 10

    # TTS
    TTS_OUTPUT_DIR: str = "data/audio"
    TTS_LANGUAGE: str = "en"

    # Device
    DEVICE: str = os.getenv("DEVICE", "cpu")  # "cuda", "mps", "cpu"

    class Config:
        env_file = ".env"
        case_sensitive = True


settings = Settings()
