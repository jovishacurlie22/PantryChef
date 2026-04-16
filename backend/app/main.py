"""
PantryChef - Main FastAPI Application
"""
import logging
import os
from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.staticfiles import StaticFiles
from app.api.routes import router
from app.core.config import settings
from app.core.startup import initialize_services

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info("🚀 Starting PantryChef API...")
    await initialize_services()
    logger.info("✅ Services initialized successfully")
    yield
    logger.info("🛑 Shutting down PantryChef API...")


app = FastAPI(
    title="PantryChef API",
    description="Multimodal AI for Zero-Waste Cooking",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.ALLOWED_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.add_middleware(GZipMiddleware, minimum_size=1000)

app.include_router(router, prefix="/api/v1")

# Serve generated audio files directly at /audio/<filename>
# This is a convenience mount alongside the /api/v1/audio/{filename} route.
_audio_dir = os.path.abspath(settings.TTS_OUTPUT_DIR)
os.makedirs(_audio_dir, exist_ok=True)
app.mount("/audio", StaticFiles(directory=_audio_dir), name="audio")


@app.get("/health")
async def health_check():
    return {"status": "healthy", "version": "1.0.0", "service": "PantryChef"}
