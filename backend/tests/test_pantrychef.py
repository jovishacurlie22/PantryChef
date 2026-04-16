"""
PantryChef - Test Suite
Run with: pytest tests/ -v
"""
import pytest
import asyncio
from io import BytesIO
from PIL import Image
import json


@pytest.fixture
def sample_image_bytes():
    """Create a sample test image."""
    img = Image.new("RGB", (640, 480), color=(100, 150, 200))
    buf = BytesIO()
    img.save(buf, format="JPEG")
    return buf.getvalue()


@pytest.fixture
def client():
    """Create test client."""
    from fastapi.testclient import TestClient
    from app.main import app
    with TestClient(app) as c:
        yield c


class TestIngredientMetrics:
    def test_perfect_detection(self):
        from app.services.evaluation_service import compute_ingredient_metrics
        pred = ["eggs", "milk", "cheese"]
        gt = ["eggs", "milk", "cheese"]
        p, r, f1 = compute_ingredient_metrics(pred, gt)
        assert p == 1.0
        assert r == 1.0
        assert f1 == 1.0

    def test_partial_detection(self):
        from app.services.evaluation_service import compute_ingredient_metrics
        pred = ["eggs", "milk"]
        gt = ["eggs", "milk", "cheese", "butter"]
        p, r, f1 = compute_ingredient_metrics(pred, gt)
        assert p == 1.0  # all predicted are correct
        assert r == 0.5  # only 2/4 ground truth found
        assert f1 == pytest.approx(0.6667, abs=0.001)

    def test_no_overlap(self):
        from app.services.evaluation_service import compute_ingredient_metrics
        pred = ["apple", "banana"]
        gt = ["eggs", "milk"]
        p, r, f1 = compute_ingredient_metrics(pred, gt)
        assert f1 == 0.0

    def test_partial_string_match(self):
        from app.services.evaluation_service import compute_ingredient_metrics
        pred = ["cherry tomatoes"]
        gt = ["tomatoes"]
        p, r, f1 = compute_ingredient_metrics(pred, gt)
        assert f1 > 0  # partial match should give nonzero F1


class TestROUGE:
    def test_identical_text(self):
        from app.services.evaluation_service import compute_rouge_scores
        text = "Mix eggs with flour and bake for 20 minutes."
        scores = compute_rouge_scores(text, text)
        assert scores["rouge_1"] == pytest.approx(1.0, abs=0.01)
        assert scores["rouge_l"] == pytest.approx(1.0, abs=0.01)

    def test_different_text(self):
        from app.services.evaluation_service import compute_rouge_scores
        hyp = "Fry the eggs in butter"
        ref = "Boil water and add pasta"
        scores = compute_rouge_scores(hyp, ref)
        assert scores["rouge_1"] < 0.5

    def test_partial_overlap(self):
        from app.services.evaluation_service import compute_rouge_scores
        hyp = "Beat eggs in a bowl with salt and pepper"
        ref = "Beat eggs with salt in a bowl"
        scores = compute_rouge_scores(hyp, ref)
        assert scores["rouge_1"] > 0.6


class TestRAGService:
    @pytest.mark.asyncio
    async def test_retrieval_returns_results(self):
        from app.services.rag_service import RAGService
        svc = RAGService()
        svc._load_embedding_model()
        await svc._build_index()
        results = svc.retrieve_recipes(["eggs", "milk", "cheese"], top_k=3)
        assert len(results) > 0
        assert all("title" in r for r in results)
        assert all("relevance_score" in r for r in results)

    @pytest.mark.asyncio
    async def test_preference_filtering_vegetarian(self):
        from app.services.rag_service import RAGService
        from app.models.schemas import UserPreferences, DietaryPreference
        svc = RAGService()
        svc._load_embedding_model()
        await svc._build_index()
        prefs = UserPreferences(dietary=[DietaryPreference.VEGETARIAN])
        results = svc.retrieve_recipes(["eggs", "cheese"], top_k=5, preferences=prefs)
        for r in results:
            assert "vegetarian" in r.get("dietary_tags", [])

    @pytest.mark.asyncio
    async def test_time_filter(self):
        from app.services.rag_service import RAGService
        from app.models.schemas import UserPreferences, CookingTimePreference
        svc = RAGService()
        svc._load_embedding_model()
        await svc._build_index()
        prefs = UserPreferences(cooking_time=CookingTimePreference.UNDER_30)
        results = svc.retrieve_recipes(["pasta", "garlic"], top_k=5, preferences=prefs)
        for r in results:
            assert r["total_time_minutes"] <= 30


class TestVisionService:
    @pytest.mark.asyncio
    async def test_mock_detection(self, sample_image_bytes):
        import os
        os.environ["VISION_MODEL"] = "mock"
        from app.services.vision_service import VisionService
        svc = VisionService()
        svc.model_type = "mock"
        ingredients, scores, raw = await svc.detect_ingredients(sample_image_bytes)
        assert len(ingredients) > 0
        assert all(isinstance(i, str) for i in ingredients)
        assert all(0 < s < 1 for s in scores.values())

    def test_ingredient_parsing(self):
        from app.services.vision_service import VisionService
        svc = VisionService()
        svc.model_type = "mock"
        raw = "eggs, milk, cheddar cheese\ngarlic, olive oil"
        ingredients, confidence = svc._parse_ingredients(raw)
        assert "eggs" in ingredients
        assert "milk" in ingredients
        assert "cheddar cheese" in ingredients


class TestTTSService:
    @pytest.mark.asyncio
    async def test_mock_audio_generation(self, tmp_path):
        from app.services.tts_service import TTSService
        import app.core.config as cfg
        cfg.settings.TTS_OUTPUT_DIR = str(tmp_path)
        svc = TTSService()
        svc.engine = "mock"
        path = await svc.generate_audio("Hello world, this is a test recipe.", "test123")
        assert path is not None
        assert path.endswith(".mp3")


class TestAPI:
    def test_health_check(self, client):
        response = client.get("/health")
        assert response.status_code == 200
        data = response.json()
        assert data["status"] == "healthy"

    def test_evaluate_endpoint(self, client):
        payload = {
            "predicted_ingredients": ["eggs", "milk", "cheese"],
            "ground_truth_ingredients": ["eggs", "milk", "butter"],
            "generated_recipe_text": "Beat eggs with milk and pour into pan",
            "reference_recipe_text": "Whisk eggs with milk and cook in butter",
        }
        response = client.post("/api/v1/evaluate", json=payload)
        assert response.status_code == 200
        data = response.json()
        assert "ingredient_f1" in data
        assert "rouge_1" in data
        assert "bert_score_f1" in data
        assert 0 <= data["ingredient_f1"] <= 1
