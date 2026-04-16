"""
PantryChef - Startup Service Initialization
"""
import logging
import os
from app.core.config import settings

logger = logging.getLogger(__name__)


async def initialize_services():
    """Initialize all AI services on startup."""
    from app.services.vision_service import VisionService
    from app.services.rag_service import RAGService
    from app.services.recipe_service import RecipeService
    from app.services.tts_service import TTSService
    from app.core.state import app_state

    os.makedirs(settings.FAISS_INDEX_PATH, exist_ok=True)
    os.makedirs(settings.TTS_OUTPUT_DIR, exist_ok=True)
    os.makedirs("data", exist_ok=True)

    logger.info(f"🔧 Vision backend: {settings.VISION_MODEL}")
    logger.info(f"🔧 LLM backend: {settings.LLM_BACKEND}")
    logger.info(f"🔧 Device: {settings.DEVICE}")

    app_state.vision_service = VisionService()
    logger.info("✅ Vision service ready")

    app_state.rag_service = RAGService()
    await app_state.rag_service.initialize()
    logger.info("✅ RAG service ready")

    app_state.recipe_service = RecipeService()
    logger.info("✅ Recipe service ready")

    app_state.tts_service = TTSService()
    logger.info("✅ TTS service ready")
