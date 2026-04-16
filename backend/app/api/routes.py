"""
PantryChef - API Routes
"""
import time
import uuid
import logging
from typing import Optional, Annotated
from fastapi import APIRouter, UploadFile, File, Form, HTTPException, Depends
from fastapi.responses import FileResponse
import json
import os

from app.models.schemas import (
    PantryAnalysisResponse,
    RecipeGenerationRequest,
    IngredientDetectionResult,
    EvaluationRequest,
    EvaluationMetrics,
    UserPreferences,
)
from app.core.state import app_state
from app.core.config import settings

logger = logging.getLogger(__name__)
router = APIRouter()


def _parse_bool_form(value: str) -> bool:
    """
    FastAPI receives multipart form booleans as strings ("true"/"false"/"1"/"0").
    Python's bool("false") == True (non-empty string), so we must parse manually.
    """
    return str(value).strip().lower() in ("1", "true", "yes")


def get_services():
    """Dependency injection for services."""
    if not all([
        app_state.vision_service,
        app_state.rag_service,
        app_state.recipe_service,
        app_state.tts_service,
    ]):
        raise HTTPException(status_code=503, detail="Services not initialized")
    return app_state


@router.post("/analyze", response_model=PantryAnalysisResponse, summary="Analyze pantry image and generate recipes")
async def analyze_pantry(
    image: UploadFile = File(..., description="Pantry or fridge image"),
    preferences_json: str = Form(default="{}", description="JSON string of UserPreferences"),
    max_recipes: int = Form(default=3),
    # Accept as str because multipart form sends "true"/"false" strings,
    # which Python's bool() would incorrectly treat as always True.
    generate_audio: str = Form(default="true"),
    services=Depends(get_services),
):
    """
    Main endpoint: Image → Ingredients → Recipes → Audio
    
    Steps:
    1. Validate and read image
    2. Detect ingredients using vision model
    3. Retrieve candidate recipes via FAISS
    4. Generate/personalize recipes
    5. Optionally generate TTS audio
    """
    start_time = time.time()
    session_id = str(uuid.uuid4())[:8]

    # Parse preferences
    try:
        pref_data = json.loads(preferences_json)
        preferences = UserPreferences(**pref_data)
    except Exception as e:
        logger.warning(f"Invalid preferences: {e}, using defaults")
        preferences = UserPreferences()

    # Validate image
    if not image.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail=f"File must be an image, got {image.content_type}")

    image_bytes = await image.read()
    if len(image_bytes) > 20 * 1024 * 1024:  # 20MB limit
        raise HTTPException(status_code=413, detail="Image too large (max 20MB)")

    logger.info(f"[{session_id}] Processing image: {image.filename}, size: {len(image_bytes)} bytes")

    # Step 1: Detect ingredients
    ingredients, confidence_scores, raw_response = await services.vision_service.detect_ingredients(image_bytes)
    logger.info(f"[{session_id}] Detected {len(ingredients)} ingredients: {ingredients[:5]}...")

    detection_result = IngredientDetectionResult(
        ingredients=ingredients,
        confidence_scores=confidence_scores,
        raw_response=raw_response,
        model_used=settings.VISION_MODEL,
    )

    # Step 2: Retrieve relevant recipes via FAISS
    retrieved = services.rag_service.retrieve_recipes(
        ingredients=ingredients,
        top_k=max_recipes * 2,
        preferences=preferences,
    )
    logger.info(f"[{session_id}] Retrieved {len(retrieved)} candidate recipes")

    if not retrieved:
        # Fallback: retrieve without filters
        retrieved = services.rag_service.retrieve_recipes(
            ingredients=ingredients,
            top_k=max_recipes,
            preferences=None,
        )

    # Step 3: Generate/personalize recipes
    recipes = await services.recipe_service.generate_recipes(
        retrieved_recipes=retrieved,
        detected_ingredients=ingredients,
        preferences=preferences,
        max_recipes=max_recipes,
    )
    logger.info(f"[{session_id}] Generated {len(recipes)} recipes")

    # Step 4: Generate TTS audio for top recipe
    audio_url = None
    if _parse_bool_form(generate_audio) and recipes:
        top_recipe = recipes[0]
        recipe_text = services.recipe_service.format_recipe_for_tts(top_recipe)
        audio_path = await services.tts_service.generate_audio(recipe_text, session_id)
        if audio_path and os.path.exists(audio_path):
            audio_url = f"/api/v1/audio/{os.path.basename(audio_path)}"
            logger.info(f"[{session_id}] TTS audio generated: {audio_url}")

    # Calculate zero-waste score
    zero_waste_score = _calculate_zero_waste_score(
        ingredients, recipes[0].missing_ingredients if recipes else []
    )

    processing_time = int((time.time() - start_time) * 1000)
    logger.info(f"[{session_id}] Total processing time: {processing_time}ms")

    return PantryAnalysisResponse(
        session_id=session_id,
        detected_ingredients=detection_result,
        recipes=recipes,
        audio_url=audio_url,
        zero_waste_score=zero_waste_score,
        processing_time_ms=processing_time,
    )


@router.post("/detect-ingredients", response_model=IngredientDetectionResult, summary="Detect ingredients from image only")
async def detect_ingredients_only(
    image: UploadFile = File(...),
    services=Depends(get_services),
):
    """Detect ingredients from image without generating recipes."""
    image_bytes = await image.read()
    ingredients, confidence_scores, raw_response = await services.vision_service.detect_ingredients(image_bytes)
    return IngredientDetectionResult(
        ingredients=ingredients,
        confidence_scores=confidence_scores,
        raw_response=raw_response,
        model_used=settings.VISION_MODEL,
    )


@router.post("/recipes-from-text", summary="Get recipes from text ingredient list")
async def recipes_from_text(
    ingredients: list[str],
    preferences: Optional[UserPreferences] = None,
    max_recipes: int = 3,
    services=Depends(get_services),
):
    """Get recipes from a manually specified ingredient list (no image needed)."""
    if preferences is None:
        preferences = UserPreferences()

    retrieved = services.rag_service.retrieve_recipes(
        ingredients=ingredients,
        top_k=max_recipes * 2,
        preferences=preferences,
    )

    recipes = await services.recipe_service.generate_recipes(
        retrieved_recipes=retrieved,
        detected_ingredients=ingredients,
        preferences=preferences,
        max_recipes=max_recipes,
    )
    return {"recipes": recipes, "count": len(recipes)}


@router.get("/audio/{filename}", summary="Stream TTS audio file")
async def get_audio(filename: str):
    """Serve generated TTS audio files."""
    # Security: validate filename BEFORE constructing any path
    if ".." in filename or "/" in filename or "\\" in filename:
        raise HTTPException(status_code=400, detail="Invalid filename")
    if not filename.endswith(".mp3"):
        raise HTTPException(status_code=400, detail="Only .mp3 files served here")

    audio_dir = os.path.abspath(settings.TTS_OUTPUT_DIR)
    filepath = os.path.join(audio_dir, filename)

    # Double-check resolved path stays within audio directory
    if not os.path.abspath(filepath).startswith(audio_dir):
        raise HTTPException(status_code=400, detail="Invalid filename")

    if not os.path.exists(filepath):
        raise HTTPException(status_code=404, detail=f"Audio file not found: {filename}")

    return FileResponse(
        filepath,
        media_type="audio/mpeg",
        filename=filename,
        headers={"Accept-Ranges": "bytes"},  # enables seeking in audio players
    )


@router.post("/evaluate", response_model=EvaluationMetrics, summary="Evaluate system performance")
async def evaluate_metrics(request: EvaluationRequest):
    """
    Compute evaluation metrics:
    - Ingredient Detection: Precision, Recall, F1
    - Recipe Quality: ROUGE-1, ROUGE-2, ROUGE-L
    - Semantic Similarity: BERTScore P/R/F1
    """
    from app.services.evaluation_service import evaluate_system
    return evaluate_system(
        predicted_ingredients=request.predicted_ingredients,
        ground_truth_ingredients=request.ground_truth_ingredients,
        generated_recipe_text=request.generated_recipe_text,
        reference_recipe_text=request.reference_recipe_text,
    )


@router.get("/recipes/search", summary="Search recipes by query")
async def search_recipes(
    q: str,
    limit: int = 5,
    services=Depends(get_services),
):
    """Search recipes by text query (ingredients or dish name)."""
    ingredients = q.lower().split(",")
    ingredients = [i.strip() for i in ingredients if i.strip()]
    results = services.rag_service.retrieve_recipes(ingredients=ingredients, top_k=limit)
    return {
        "query": q,
        "results": [
            {"id": r["id"], "title": r["title"], "total_time": r["total_time_minutes"], "score": r["relevance_score"]}
            for r in results
        ]
    }


def _calculate_zero_waste_score(detected_ingredients: list, missing_ingredients: list) -> float:
    """
    Zero-waste score: higher = more pantry ingredients used.
    Score = (detected_used / total_recipe_ingredients)
    """
    if not detected_ingredients:
        return 0.0
    total_available = len(detected_ingredients)
    missing_count = len(missing_ingredients)
    used = max(0, total_available - missing_count)
    return round(min(1.0, used / max(total_available, 1)), 3)
