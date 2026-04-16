"""
PantryChef - Recipe Generation Service
Supports: OpenAI (best quality), HuggingFace local model, Mock (dev/testing)
"""
import logging
import json
import uuid
from typing import List, Dict, Any
from app.core.config import settings
from app.models.schemas import (
    Recipe, RecipeIngredient, RecipeStep, NutritionInfo, UserPreferences
)

logger = logging.getLogger(__name__)


RECIPE_SYSTEM_PROMPT = """You are an expert chef and nutritionist specializing in zero-waste cooking.
Your task is to take a retrieved recipe and personalize it based on:
1. Available ingredients from the user's pantry
2. User dietary preferences
3. Zero-waste principles (use what's available, suggest creative substitutions)

Always respond with valid JSON only, no other text."""

RECIPE_USER_PROMPT_TEMPLATE = """Personalize this recipe for the user.

Available pantry ingredients: {available_ingredients}
User preferences: {preferences}

Base recipe to personalize:
{base_recipe}

Return a JSON object with this exact structure:
{{
  "title": "recipe title",
  "description": "2-3 sentence appetizing description",
  "zero_waste_tips": ["tip1", "tip2", "tip3"],
  "substitutions": {{"original_ingredient": "pantry_substitute"}},
  "cooking_tips": ["personalized tip based on their skill level"]
}}"""


def _recipe_from_dict(data: Dict[str, Any], preferences: UserPreferences) -> Recipe:
    """Convert raw recipe dict to Recipe schema."""
    ingredients = [
        RecipeIngredient(
            name=i.get("name", ""),
            quantity=i.get("quantity", ""),
            unit=i.get("unit"),
            is_available=True
        )
        for i in data.get("ingredients", [])
    ]

    instructions = [
        RecipeStep(
            step_number=s.get("step_number", idx + 1),
            instruction=s.get("instruction", ""),
            duration_minutes=s.get("duration_minutes"),
            tips=s.get("tips"),
        )
        for idx, s in enumerate(data.get("instructions", []))
    ]

    # Scale servings if needed
    servings = data.get("servings", 2)
    target_servings = preferences.servings
    if target_servings != servings and servings > 0:
        scale = target_servings / servings
        for ing in ingredients:
            try:
                qty = float(ing.quantity)
                ing.quantity = f"{qty * scale:.1f}".rstrip("0").rstrip(".")
            except (ValueError, TypeError):
                pass

    nutrition = None
    if n := data.get("nutrition"):
        nutrition = NutritionInfo(**n)

    return Recipe(
        id=data.get("id", str(uuid.uuid4())),
        title=data.get("title", ""),
        description=data.get("description", ""),
        ingredients=ingredients,
        instructions=instructions,
        total_time_minutes=data.get("total_time_minutes", 30),
        prep_time_minutes=data.get("prep_time_minutes", 10),
        cook_time_minutes=data.get("cook_time_minutes", 20),
        servings=target_servings,
        difficulty=data.get("difficulty", "intermediate"),
        cuisine=data.get("cuisine", "International"),
        dietary_tags=data.get("dietary_tags", []),
        zero_waste_tips=data.get("zero_waste_tips", []),
        nutrition=nutrition,
        relevance_score=data.get("relevance_score", 0.0),
        missing_ingredients=data.get("missing_ingredients", []),
    )


class RecipeService:
    def __init__(self):
        self.llm = None
        self.llm_backend = settings.LLM_BACKEND
        if self.llm_backend == "openai" and settings.OPENAI_API_KEY:
            self._setup_openai()
        elif self.llm_backend == "huggingface":
            self._setup_hf()
        else:
            self.llm_backend = "mock"
            logger.info("🎭 Using MOCK recipe generator (set LLM_BACKEND + keys for AI generation)")

    def _setup_openai(self):
        try:
            import openai
            self.llm = openai.AsyncOpenAI(api_key=settings.OPENAI_API_KEY)
            logger.info("✅ OpenAI LLM ready")
        except Exception as e:
            logger.warning(f"OpenAI setup failed: {e}, falling back to mock")
            self.llm_backend = "mock"

    def _setup_hf(self):
        """
        Local HuggingFace model for recipe personalization.
        Uses Mistral-7B-Instruct as a capable, open-source alternative.
        """
        try:
            from transformers import pipeline
            import torch
            self.llm = pipeline(
                "text-generation",
                model=settings.HF_MODEL_NAME,
                torch_dtype=torch.float16,
                device_map="auto",
                max_new_tokens=500,
            )
            logger.info("✅ HuggingFace LLM ready")
        except Exception as e:
            logger.warning(f"HF model load failed: {e}, falling back to mock")
            self.llm_backend = "mock"

    async def generate_recipes(
        self,
        retrieved_recipes: List[Dict[str, Any]],
        detected_ingredients: List[str],
        preferences: UserPreferences,
        max_recipes: int = 3,
    ) -> List[Recipe]:
        """Generate/personalize recipes from retrieved candidates."""
        recipes = []
        for raw_recipe in retrieved_recipes[:max_recipes]:
            recipe = await self._personalize_recipe(raw_recipe, detected_ingredients, preferences)
            recipes.append(recipe)
        return recipes

    async def _personalize_recipe(
        self,
        raw_recipe: Dict,
        detected_ingredients: List[str],
        preferences: UserPreferences,
    ) -> Recipe:
        """Personalize a single recipe using LLM or rule-based logic."""
        if self.llm_backend == "openai":
            personalized = await self._openai_personalize(raw_recipe, detected_ingredients, preferences)
            if personalized:
                raw_recipe.update(personalized)
        elif self.llm_backend == "huggingface":
            personalized = self._hf_personalize(raw_recipe, detected_ingredients, preferences)
            if personalized:
                raw_recipe.update(personalized)
        else:
            # Rule-based personalization
            raw_recipe = self._rule_based_personalize(raw_recipe, detected_ingredients, preferences)

        return _recipe_from_dict(raw_recipe, preferences)

    async def _openai_personalize(self, recipe, ingredients, preferences):
        """Use OpenAI to personalize recipe."""
        try:
            pref_str = f"Dietary: {[p.value for p in preferences.dietary]}, Time: {preferences.cooking_time.value}"
            prompt = RECIPE_USER_PROMPT_TEMPLATE.format(
                available_ingredients=", ".join(ingredients),
                preferences=pref_str,
                base_recipe=json.dumps({k: v for k, v in recipe.items() if k != "ingredients_text"}, indent=2)
            )
            response = await self.llm.chat.completions.create(
                model="gpt-4o-mini",
                messages=[
                    {"role": "system", "content": RECIPE_SYSTEM_PROMPT},
                    {"role": "user", "content": prompt}
                ],
                temperature=0.7,
                max_tokens=600,
            )
            raw = response.choices[0].message.content.strip()
            raw = raw.replace("```json", "").replace("```", "").strip()
            return json.loads(raw)
        except Exception as e:
            logger.warning(f"OpenAI personalization failed: {e}")
            return None

    def _hf_personalize(self, recipe, ingredients, preferences):
        """Use local HF model to personalize recipe."""
        try:
            pref_str = f"Dietary: {[p.value for p in preferences.dietary]}"
            prompt = f"<s>[INST] {RECIPE_SYSTEM_PROMPT}\n\n{RECIPE_USER_PROMPT_TEMPLATE.format(available_ingredients=', '.join(ingredients[:8]), preferences=pref_str, base_recipe=recipe['title'])} [/INST]"
            output = self.llm(prompt)[0]["generated_text"]
            json_start = output.rfind("{")
            json_end = output.rfind("}") + 1
            if json_start >= 0:
                return json.loads(output[json_start:json_end])
        except Exception as e:
            logger.warning(f"HF personalization failed: {e}")
        return None

    def _rule_based_personalize(
        self,
        recipe: Dict,
        detected_ingredients: List[str],
        preferences: UserPreferences,
    ) -> Dict:
        """
        Rule-based personalization without LLM.
        Adds zero-waste tips based on detected ingredients.
        """
        extra_tips = []
        ing_set = set(i.lower() for ing in detected_ingredients for i in ing.split())

        # Zero-waste tips based on what they have
        if any(w in ing_set for w in ["onion", "onions"]):
            extra_tips.append("Save onion skins to make a flavorful vegetable stock")
        if any(w in ing_set for w in ["lemon", "lime", "orange"]):
            extra_tips.append("Zest citrus before juicing and freeze zest for future recipes")
        if any(w in ing_set for w in ["herb", "herbs", "parsley", "cilantro", "basil"]):
            extra_tips.append("Blend wilting herbs with olive oil and freeze in ice cube trays")
        if any(w in ing_set for w in ["bread", "baguette", "sourdough"]):
            extra_tips.append("Stale bread makes great breadcrumbs, croutons, or panzanella")
        if any(w in ing_set for w in ["carrot", "carrots"]):
            extra_tips.append("Carrot tops can be used in pesto or chimichurri")

        if extra_tips:
            existing_tips = recipe.get("zero_waste_tips", [])
            recipe["zero_waste_tips"] = list(set(existing_tips + extra_tips))[:5]

        # Add skill-level tip
        skill_tips = {
            "beginner": "Take your time with each step – cooking should be enjoyable!",
            "intermediate": "Taste and adjust seasoning as you go for best results.",
            "advanced": "Feel free to experiment with technique variations.",
        }
        if not recipe.get("cooking_tips"):
            recipe["cooking_tips"] = [skill_tips.get(preferences.skill_level, "")]

        return recipe

    def format_recipe_for_tts(self, recipe: Recipe) -> str:
        """Convert recipe to natural language for TTS narration."""
        lines = [
            f"Here's how to make {recipe.title}.",
            f"{recipe.description}",
            f"This recipe takes {recipe.total_time_minutes} minutes and serves {recipe.servings}.",
            "",
            "You will need:",
        ]

        for ing in recipe.ingredients:
            unit_str = f" {ing.unit}" if ing.unit else ""
            lines.append(f"  {ing.quantity}{unit_str} of {ing.name}.")

        lines.append("")
        lines.append("Instructions:")

        for step in recipe.instructions:
            dur = f" This takes about {step.duration_minutes} minutes." if step.duration_minutes else ""
            lines.append(f"Step {step.step_number}: {step.instruction}{dur}")

        if recipe.zero_waste_tips:
            lines.append("")
            lines.append("Zero waste tips:")
            for tip in recipe.zero_waste_tips[:2]:
                lines.append(f"  {tip}")

        return "\n".join(lines)
