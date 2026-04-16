"""
PantryChef - Global Application State
"""
from typing import Optional, TYPE_CHECKING

if TYPE_CHECKING:
    from app.services.vision_service import VisionService
    from app.services.rag_service import RAGService
    from app.services.recipe_service import RecipeService
    from app.services.tts_service import TTSService


class AppState:
    vision_service: Optional["VisionService"] = None
    rag_service: Optional["RAGService"] = None
    recipe_service: Optional["RecipeService"] = None
    tts_service: Optional["TTSService"] = None


app_state = AppState()
