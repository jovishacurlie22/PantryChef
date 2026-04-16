"""
PantryChef - Data Preparation Script
Downloads and processes RecipeNLG dataset for FAISS indexing.

Usage:
    python scripts/prepare_data.py --source sample    # Use built-in samples (default)
    python scripts/prepare_data.py --source recipenlg --file /path/to/full_dataset.csv
    python scripts/prepare_data.py --source custom --file /path/to/recipes.json
"""
import argparse
import json
import os
import sys
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


def prepare_sample_data():
    """Use the built-in sample recipes (no download needed)."""
    sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
    from app.services.rag_service import SAMPLE_RECIPES
    output_path = "data/recipes.json"
    os.makedirs("data", exist_ok=True)
    with open(output_path, "w") as f:
        json.dump(SAMPLE_RECIPES, f, indent=2)
    logger.info(f"✅ Saved {len(SAMPLE_RECIPES)} sample recipes to {output_path}")
    return SAMPLE_RECIPES


def prepare_recipenlg_data(csv_path: str, max_recipes: int = 5000):
    """
    Process RecipeNLG CSV dataset.
    Download from: https://recipenlg.cs.put.poznan.pl/
    
    The dataset has columns: title, ingredients, directions, link, source, NER
    """
    try:
        import pandas as pd
    except ImportError:
        logger.error("pandas required: pip install pandas")
        sys.exit(1)

    logger.info(f"Loading RecipeNLG from {csv_path}...")
    df = pd.read_csv(csv_path, nrows=max_recipes)

    recipes = []
    for idx, row in df.iterrows():
        try:
            # Parse ingredients (stored as list string)
            import ast
            raw_ingredients = ast.literal_eval(row["ingredients"]) if isinstance(row["ingredients"], str) else []
            directions = ast.literal_eval(row["directions"]) if isinstance(row["directions"], str) else []
            ner_ingredients = ast.literal_eval(row.get("NER", "[]")) if isinstance(row.get("NER", "[]"), str) else []

            # Build structured recipe
            recipe = {
                "id": f"nlg_{idx:05d}",
                "title": str(row["title"]).strip(),
                "description": f"A delicious {row['title']} recipe.",
                "ingredients_text": " ".join(ner_ingredients).lower(),
                "ingredients": [
                    {"name": ing.lower().strip(), "quantity": "as needed", "unit": None}
                    for ing in ner_ingredients[:15]
                ],
                "instructions": [
                    {"step_number": i+1, "instruction": step.strip(), "duration_minutes": None}
                    for i, step in enumerate(directions[:10]) if step.strip()
                ],
                "total_time_minutes": 45,  # Default, RecipeNLG doesn't always include this
                "prep_time_minutes": 15,
                "cook_time_minutes": 30,
                "servings": 4,
                "difficulty": "intermediate",
                "cuisine": "International",
                "dietary_tags": _infer_dietary_tags(ner_ingredients),
                "zero_waste_tips": _generate_zero_waste_tips(ner_ingredients),
                "nutrition": None,
            }
            recipes.append(recipe)
        except Exception as e:
            logger.debug(f"Skipping recipe {idx}: {e}")
            continue

    output_path = "data/recipes.json"
    os.makedirs("data", exist_ok=True)
    with open(output_path, "w") as f:
        json.dump(recipes, f, indent=2)

    logger.info(f"✅ Processed {len(recipes)} RecipeNLG recipes → {output_path}")
    return recipes


def _infer_dietary_tags(ingredients: list) -> list:
    """Infer dietary tags from ingredient list."""
    ing_lower = " ".join(ingredients).lower()
    tags = []

    meat_keywords = ["chicken", "beef", "pork", "lamb", "fish", "shrimp", "bacon", "ham", "turkey", "meat"]
    dairy_keywords = ["milk", "cheese", "butter", "cream", "yogurt", "parmesan", "mozzarella"]
    egg_keywords = ["egg", "eggs"]
    gluten_keywords = ["flour", "wheat", "bread", "pasta", "barley", "rye", "soy sauce"]

    has_meat = any(k in ing_lower for k in meat_keywords)
    has_dairy = any(k in ing_lower for k in dairy_keywords)
    has_eggs = any(k in ing_lower for k in egg_keywords)
    has_gluten = any(k in ing_lower for k in gluten_keywords)

    if not has_meat:
        tags.append("vegetarian")
        if not has_dairy and not has_eggs:
            tags.append("vegan")
            tags.append("dairy_free")

    if not has_dairy and has_meat:
        tags.append("dairy_free")

    if not has_gluten:
        tags.append("gluten_free")

    return tags


def _generate_zero_waste_tips(ingredients: list) -> list:
    """Generate zero-waste tips based on ingredients."""
    tips = []
    ing_lower = " ".join(ingredients).lower()

    if "vegetable" in ing_lower or "carrot" in ing_lower or "celery" in ing_lower:
        tips.append("Save vegetable scraps to make homemade stock")
    if "lemon" in ing_lower or "lime" in ing_lower or "orange" in ing_lower:
        tips.append("Zest citrus before juicing and freeze for later use")
    if "herb" in ing_lower or "parsley" in ing_lower or "cilantro" in ing_lower:
        tips.append("Freeze unused herbs in olive oil ice cube trays")
    if not tips:
        tips.append("Store leftovers properly to extend shelf life and reduce waste")

    return tips


def rebuild_faiss_index():
    """Rebuild FAISS index from data/recipes.json."""
    import asyncio
    sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
    from app.services.rag_service import RAGService

    async def _rebuild():
        svc = RAGService()
        svc._load_embedding_model()
        # Remove existing index to force rebuild
        import shutil
        shutil.rmtree("data/faiss_index", ignore_errors=True)
        await svc._build_index()
        logger.info(f"✅ FAISS index rebuilt with {len(svc.recipes)} recipes")

    asyncio.run(_rebuild())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="PantryChef Data Preparation")
    parser.add_argument("--source", choices=["sample", "recipenlg", "custom"], default="sample")
    parser.add_argument("--file", type=str, help="Path to data file (for recipenlg or custom)")
    parser.add_argument("--max-recipes", type=int, default=5000, help="Max recipes to process")
    parser.add_argument("--rebuild-index", action="store_true", help="Rebuild FAISS index after preparing data")
    args = parser.parse_args()

    if args.source == "sample":
        prepare_sample_data()
    elif args.source == "recipenlg":
        if not args.file:
            logger.error("--file required for recipenlg source")
            sys.exit(1)
        prepare_recipenlg_data(args.file, args.max_recipes)
    elif args.source == "custom":
        if not args.file:
            logger.error("--file required for custom source")
            sys.exit(1)
        import shutil
        shutil.copy(args.file, "data/recipes.json")
        logger.info(f"✅ Copied {args.file} to data/recipes.json")

    if args.rebuild_index:
        rebuild_faiss_index()
