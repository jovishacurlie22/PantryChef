"""
PantryChef - RAG Service
FAISS-based retrieval using Sentence Transformers embeddings.
Indexes RecipeNLG-style recipes for ingredient-based retrieval.
"""
import logging
import json
import os
import pickle
import numpy as np
from typing import List, Dict, Any, Optional
from app.core.config import settings

logger = logging.getLogger(__name__)


SAMPLE_RECIPES = [
    {
        "id": "r001", "title": "Spanish Omelette (Tortilla Española)",
        "description": "A classic egg and potato dish, crispy outside and creamy inside.",
        "ingredients_text": "eggs potatoes onion olive oil salt pepper",
        "ingredients": [
            {"name": "eggs", "quantity": "4", "unit": "large"},
            {"name": "potatoes", "quantity": "300", "unit": "g"},
            {"name": "onion", "quantity": "1", "unit": "medium"},
            {"name": "olive oil", "quantity": "4", "unit": "tbsp"},
            {"name": "salt", "quantity": "1", "unit": "tsp"},
            {"name": "black pepper", "quantity": "0.5", "unit": "tsp"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Peel and thinly slice potatoes and onion.", "duration_minutes": 5},
            {"step_number": 2, "instruction": "Heat olive oil in a pan, fry potatoes and onion on medium heat for 15 minutes until soft.", "duration_minutes": 15},
            {"step_number": 3, "instruction": "Beat eggs in a bowl with salt and pepper. Add potato mixture and mix well.", "duration_minutes": 2},
            {"step_number": 4, "instruction": "Pour mixture back into pan. Cook on low heat 5 minutes each side, flipping carefully.", "duration_minutes": 10},
        ],
        "total_time_minutes": 35, "prep_time_minutes": 10, "cook_time_minutes": 25,
        "servings": 4, "difficulty": "intermediate", "cuisine": "Spanish",
        "dietary_tags": ["vegetarian", "gluten_free"],
        "zero_waste_tips": ["Use potato peels for chips", "Leftover tortilla keeps 3 days in fridge"],
        "nutrition": {"calories": 280, "protein_g": 12, "carbs_g": 22, "fat_g": 16, "fiber_g": 2},
    },
    {
        "id": "r002", "title": "Pasta Aglio e Olio",
        "description": "Simple, stunning Italian pasta with garlic, olive oil, and chili.",
        "ingredients_text": "pasta garlic olive oil red chili flakes parsley parmesan cheese",
        "ingredients": [
            {"name": "spaghetti", "quantity": "200", "unit": "g"},
            {"name": "garlic", "quantity": "6", "unit": "cloves"},
            {"name": "olive oil", "quantity": "6", "unit": "tbsp"},
            {"name": "red chili flakes", "quantity": "1", "unit": "tsp"},
            {"name": "fresh parsley", "quantity": "30", "unit": "g"},
            {"name": "parmesan", "quantity": "50", "unit": "g"},
            {"name": "salt", "quantity": "1", "unit": "tsp"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Cook pasta in salted boiling water until al dente. Reserve 1 cup pasta water.", "duration_minutes": 10},
            {"step_number": 2, "instruction": "Slice garlic thinly. Heat olive oil in large pan, add garlic and chili flakes, cook until golden.", "duration_minutes": 5},
            {"step_number": 3, "instruction": "Add pasta to pan with a splash of pasta water. Toss vigorously.", "duration_minutes": 3},
            {"step_number": 4, "instruction": "Finish with chopped parsley and grated parmesan. Serve immediately.", "duration_minutes": 2},
        ],
        "total_time_minutes": 20, "prep_time_minutes": 5, "cook_time_minutes": 15,
        "servings": 2, "difficulty": "beginner", "cuisine": "Italian",
        "dietary_tags": ["vegetarian"],
        "zero_waste_tips": ["Pasta water adds flavor and reduces waste", "Parmesan rind can flavor soups"],
        "nutrition": {"calories": 520, "protein_g": 18, "carbs_g": 72, "fat_g": 20, "fiber_g": 3},
    },
    {
        "id": "r003", "title": "Chicken Stir-Fry with Vegetables",
        "description": "Quick weeknight dinner using pantry staples and any fresh vegetables.",
        "ingredients_text": "chicken breast bell pepper broccoli soy sauce garlic ginger sesame oil",
        "ingredients": [
            {"name": "chicken breast", "quantity": "300", "unit": "g"},
            {"name": "bell pepper", "quantity": "2", "unit": "medium"},
            {"name": "broccoli", "quantity": "200", "unit": "g"},
            {"name": "soy sauce", "quantity": "3", "unit": "tbsp"},
            {"name": "garlic", "quantity": "3", "unit": "cloves"},
            {"name": "ginger", "quantity": "1", "unit": "tsp"},
            {"name": "sesame oil", "quantity": "1", "unit": "tbsp"},
            {"name": "cornstarch", "quantity": "1", "unit": "tbsp"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Slice chicken into strips. Mix with soy sauce and cornstarch, marinate 10 min.", "duration_minutes": 10},
            {"step_number": 2, "instruction": "Heat oil in wok over high heat. Add chicken, cook 5-6 minutes until golden.", "duration_minutes": 6},
            {"step_number": 3, "instruction": "Add garlic, ginger, then vegetables. Stir-fry 4-5 minutes on high heat.", "duration_minutes": 5},
            {"step_number": 4, "instruction": "Add remaining soy sauce and sesame oil. Toss and serve over rice.", "duration_minutes": 2},
        ],
        "total_time_minutes": 25, "prep_time_minutes": 12, "cook_time_minutes": 13,
        "servings": 2, "difficulty": "beginner", "cuisine": "Asian",
        "dietary_tags": ["dairy_free", "low_carb"],
        "zero_waste_tips": ["Use vegetable scraps for stock", "Broccoli stem is edible - slice and cook with florets"],
        "nutrition": {"calories": 340, "protein_g": 38, "carbs_g": 18, "fat_g": 12, "fiber_g": 5},
    },
    {
        "id": "r004", "title": "Veggie Frittata",
        "description": "Italian baked omelette – perfect for using up leftover vegetables.",
        "ingredients_text": "eggs spinach tomatoes cheddar cheese onion olive oil milk salt pepper",
        "ingredients": [
            {"name": "eggs", "quantity": "6", "unit": "large"},
            {"name": "spinach", "quantity": "100", "unit": "g"},
            {"name": "cherry tomatoes", "quantity": "150", "unit": "g"},
            {"name": "cheddar cheese", "quantity": "80", "unit": "g"},
            {"name": "onion", "quantity": "1", "unit": "medium"},
            {"name": "milk", "quantity": "3", "unit": "tbsp"},
            {"name": "olive oil", "quantity": "2", "unit": "tbsp"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Preheat oven to 190°C. Sauté diced onion in oven-safe skillet until soft.", "duration_minutes": 5},
            {"step_number": 2, "instruction": "Add spinach to wilt. Whisk eggs with milk, salt, pepper.", "duration_minutes": 3},
            {"step_number": 3, "instruction": "Pour egg mixture over vegetables. Top with halved tomatoes and cheese.", "duration_minutes": 2},
            {"step_number": 4, "instruction": "Bake 15-18 minutes until set and golden. Rest 5 minutes before slicing.", "duration_minutes": 18},
        ],
        "total_time_minutes": 30, "prep_time_minutes": 8, "cook_time_minutes": 22,
        "servings": 4, "difficulty": "beginner", "cuisine": "Italian",
        "dietary_tags": ["vegetarian", "gluten_free"],
        "zero_waste_tips": ["Use any vegetables that need using up", "Great for using wilted greens"],
        "nutrition": {"calories": 220, "protein_g": 16, "carbs_g": 5, "fat_g": 15, "fiber_g": 2},
    },
    {
        "id": "r005", "title": "Lentil Soup",
        "description": "Hearty, warming red lentil soup with Middle Eastern spices.",
        "ingredients_text": "red lentils onion garlic tomatoes cumin turmeric olive oil lemon vegetable broth",
        "ingredients": [
            {"name": "red lentils", "quantity": "200", "unit": "g"},
            {"name": "onion", "quantity": "1", "unit": "large"},
            {"name": "garlic", "quantity": "4", "unit": "cloves"},
            {"name": "canned tomatoes", "quantity": "400", "unit": "g"},
            {"name": "vegetable broth", "quantity": "1", "unit": "L"},
            {"name": "cumin", "quantity": "2", "unit": "tsp"},
            {"name": "turmeric", "quantity": "1", "unit": "tsp"},
            {"name": "lemon", "quantity": "1", "unit": "piece"},
            {"name": "olive oil", "quantity": "2", "unit": "tbsp"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Sauté diced onion and garlic in olive oil until golden, about 8 minutes.", "duration_minutes": 8},
            {"step_number": 2, "instruction": "Add cumin and turmeric, stir for 1 minute until fragrant.", "duration_minutes": 1},
            {"step_number": 3, "instruction": "Add rinsed lentils, tomatoes, and broth. Bring to boil then simmer 20 minutes.", "duration_minutes": 22},
            {"step_number": 4, "instruction": "Blend partially for creamy texture. Season and finish with lemon juice.", "duration_minutes": 3},
        ],
        "total_time_minutes": 40, "prep_time_minutes": 10, "cook_time_minutes": 30,
        "servings": 4, "difficulty": "beginner", "cuisine": "Middle Eastern",
        "dietary_tags": ["vegan", "vegetarian", "gluten_free", "dairy_free"],
        "zero_waste_tips": ["Lemon zest can be used in dressing", "Freeze leftovers in portions"],
        "nutrition": {"calories": 280, "protein_g": 16, "carbs_g": 42, "fat_g": 6, "fiber_g": 12},
    },
    {
        "id": "r006", "title": "Banana Oat Pancakes",
        "description": "Naturally sweet, gluten-free pancakes using overripe bananas.",
        "ingredients_text": "bananas oats eggs milk vanilla cinnamon baking powder",
        "ingredients": [
            {"name": "ripe bananas", "quantity": "2", "unit": "large"},
            {"name": "oats", "quantity": "100", "unit": "g"},
            {"name": "eggs", "quantity": "2", "unit": "large"},
            {"name": "milk", "quantity": "120", "unit": "ml"},
            {"name": "vanilla extract", "quantity": "1", "unit": "tsp"},
            {"name": "cinnamon", "quantity": "0.5", "unit": "tsp"},
            {"name": "baking powder", "quantity": "1", "unit": "tsp"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Blend oats into flour. Mash bananas in a bowl.", "duration_minutes": 3},
            {"step_number": 2, "instruction": "Combine all ingredients, whisk until smooth batter forms. Rest 5 minutes.", "duration_minutes": 6},
            {"step_number": 3, "instruction": "Cook in buttered pan over medium heat, 2-3 minutes per side until golden.", "duration_minutes": 15},
        ],
        "total_time_minutes": 20, "prep_time_minutes": 8, "cook_time_minutes": 12,
        "servings": 2, "difficulty": "beginner", "cuisine": "American",
        "dietary_tags": ["vegetarian", "gluten_free"],
        "zero_waste_tips": ["Perfect for overripe bananas that would otherwise be wasted"],
        "nutrition": {"calories": 320, "protein_g": 12, "carbs_g": 55, "fat_g": 7, "fiber_g": 6},
    },
    {
        "id": "r007", "title": "Tomato Basil Bruschetta",
        "description": "Classic Italian appetizer on toasted bread with fresh tomatoes.",
        "ingredients_text": "tomatoes basil garlic olive oil bread salt pepper balsamic",
        "ingredients": [
            {"name": "tomatoes", "quantity": "4", "unit": "medium"},
            {"name": "fresh basil", "quantity": "20", "unit": "g"},
            {"name": "garlic", "quantity": "2", "unit": "cloves"},
            {"name": "olive oil", "quantity": "3", "unit": "tbsp"},
            {"name": "baguette or sourdough", "quantity": "6", "unit": "slices"},
            {"name": "balsamic vinegar", "quantity": "1", "unit": "tbsp"},
            {"name": "salt", "quantity": "1", "unit": "tsp"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Dice tomatoes, mix with torn basil, olive oil, balsamic, salt. Rest 10 min.", "duration_minutes": 10},
            {"step_number": 2, "instruction": "Toast bread slices until golden.", "duration_minutes": 5},
            {"step_number": 3, "instruction": "Rub toasted bread with raw garlic clove. Top with tomato mixture.", "duration_minutes": 2},
        ],
        "total_time_minutes": 15, "prep_time_minutes": 10, "cook_time_minutes": 5,
        "servings": 3, "difficulty": "beginner", "cuisine": "Italian",
        "dietary_tags": ["vegan", "vegetarian"],
        "zero_waste_tips": ["Use stale bread that would otherwise be discarded", "Tomato juice can season other dishes"],
        "nutrition": {"calories": 180, "protein_g": 5, "carbs_g": 28, "fat_g": 7, "fiber_g": 3},
    },
    {
        "id": "r008", "title": "Fried Rice with Vegetables",
        "description": "Best made with leftover rice – a zero-waste staple.",
        "ingredients_text": "rice eggs soy sauce garlic peas carrots sesame oil green onion",
        "ingredients": [
            {"name": "cooked rice (day-old)", "quantity": "300", "unit": "g"},
            {"name": "eggs", "quantity": "2", "unit": "large"},
            {"name": "frozen peas", "quantity": "80", "unit": "g"},
            {"name": "carrot", "quantity": "1", "unit": "medium"},
            {"name": "green onion", "quantity": "3", "unit": "stalks"},
            {"name": "soy sauce", "quantity": "2", "unit": "tbsp"},
            {"name": "sesame oil", "quantity": "1", "unit": "tsp"},
            {"name": "garlic", "quantity": "2", "unit": "cloves"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Dice carrot. Heat oil in wok on high, stir-fry carrot and garlic 2 minutes.", "duration_minutes": 3},
            {"step_number": 2, "instruction": "Push to side, scramble eggs in center until just set.", "duration_minutes": 2},
            {"step_number": 3, "instruction": "Add cold rice, breaking up clumps. Add peas and soy sauce, stir-fry 3-4 minutes.", "duration_minutes": 4},
            {"step_number": 4, "instruction": "Finish with sesame oil and sliced green onion.", "duration_minutes": 1},
        ],
        "total_time_minutes": 15, "prep_time_minutes": 5, "cook_time_minutes": 10,
        "servings": 2, "difficulty": "beginner", "cuisine": "Asian",
        "dietary_tags": ["dairy_free", "vegetarian"],
        "zero_waste_tips": ["Day-old rice works better than fresh – reduces food waste", "Use any leftover vegetables"],
        "nutrition": {"calories": 420, "protein_g": 14, "carbs_g": 72, "fat_g": 8, "fiber_g": 4},
    },
    {
        "id": "r009", "title": "Shakshuka",
        "description": "Eggs poached in spiced tomato sauce – a Middle Eastern breakfast classic.",
        "ingredients_text": "eggs tomatoes onion garlic bell pepper cumin paprika olive oil feta parsley",
        "ingredients": [
            {"name": "eggs", "quantity": "4", "unit": "large"},
            {"name": "canned tomatoes", "quantity": "400", "unit": "g"},
            {"name": "bell pepper", "quantity": "1", "unit": "medium"},
            {"name": "onion", "quantity": "1", "unit": "medium"},
            {"name": "garlic", "quantity": "3", "unit": "cloves"},
            {"name": "cumin", "quantity": "1.5", "unit": "tsp"},
            {"name": "smoked paprika", "quantity": "1", "unit": "tsp"},
            {"name": "olive oil", "quantity": "2", "unit": "tbsp"},
            {"name": "feta cheese", "quantity": "60", "unit": "g"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Sauté diced onion and pepper in olive oil 5 minutes. Add garlic and spices, cook 1 min.", "duration_minutes": 6},
            {"step_number": 2, "instruction": "Add tomatoes, simmer 10 minutes until sauce thickens.", "duration_minutes": 10},
            {"step_number": 3, "instruction": "Make wells in sauce, crack eggs in. Cover and cook 5-8 min until whites set.", "duration_minutes": 7},
            {"step_number": 4, "instruction": "Top with crumbled feta and fresh parsley. Serve with bread.", "duration_minutes": 1},
        ],
        "total_time_minutes": 30, "prep_time_minutes": 8, "cook_time_minutes": 22,
        "servings": 2, "difficulty": "beginner", "cuisine": "Middle Eastern",
        "dietary_tags": ["vegetarian", "gluten_free"],
        "zero_waste_tips": ["Great for soft tomatoes past prime", "One pan = less washing up"],
        "nutrition": {"calories": 310, "protein_g": 20, "carbs_g": 18, "fat_g": 18, "fiber_g": 4},
    },
    {
        "id": "r010", "title": "Mushroom Risotto",
        "description": "Creamy Italian risotto with earthy mushrooms and parmesan.",
        "ingredients_text": "arborio rice mushrooms onion garlic butter parmesan white wine vegetable stock",
        "ingredients": [
            {"name": "arborio rice", "quantity": "200", "unit": "g"},
            {"name": "mushrooms", "quantity": "250", "unit": "g"},
            {"name": "onion", "quantity": "1", "unit": "medium"},
            {"name": "garlic", "quantity": "2", "unit": "cloves"},
            {"name": "butter", "quantity": "50", "unit": "g"},
            {"name": "parmesan", "quantity": "60", "unit": "g"},
            {"name": "white wine", "quantity": "100", "unit": "ml"},
            {"name": "vegetable stock", "quantity": "900", "unit": "ml"},
        ],
        "instructions": [
            {"step_number": 1, "instruction": "Heat stock in separate pan. Sauté onion in butter until soft, add garlic.", "duration_minutes": 8},
            {"step_number": 2, "instruction": "Add mushrooms, cook until brown. Add rice, toast 1-2 minutes.", "duration_minutes": 5},
            {"step_number": 3, "instruction": "Add wine and stir until absorbed. Add warm stock ladle by ladle, stirring constantly.", "duration_minutes": 20},
            {"step_number": 4, "instruction": "Remove from heat, stir in parmesan and remaining butter. Season and serve.", "duration_minutes": 2},
        ],
        "total_time_minutes": 45, "prep_time_minutes": 10, "cook_time_minutes": 35,
        "servings": 4, "difficulty": "intermediate", "cuisine": "Italian",
        "dietary_tags": ["vegetarian", "gluten_free"],
        "zero_waste_tips": ["Mushroom stems can be used in stock", "Parmesan rind adds depth to the stock"],
        "nutrition": {"calories": 480, "protein_g": 14, "carbs_g": 68, "fat_g": 16, "fiber_g": 3},
    },
]


class RAGService:
    def __init__(self):
        self.index = None
        self.recipes = []
        self.embeddings_model = None
        self.recipe_embeddings = None

    async def initialize(self):
        """Initialize embeddings model and FAISS index."""
        self._load_embedding_model()
        await self._load_or_build_index()

    def _load_embedding_model(self):
        """Load Sentence Transformers model."""
        from sentence_transformers import SentenceTransformer
        logger.info(f"Loading embedding model: {settings.EMBEDDING_MODEL}")
        self.embeddings_model = SentenceTransformer(settings.EMBEDDING_MODEL)
        logger.info("✅ Embedding model loaded")

    async def _load_or_build_index(self):
        """Load existing FAISS index or build new one."""
        index_file = os.path.join(settings.FAISS_INDEX_PATH, "index.faiss")
        metadata_file = os.path.join(settings.FAISS_INDEX_PATH, "metadata.pkl")

        if os.path.exists(index_file) and os.path.exists(metadata_file):
            self._load_index(index_file, metadata_file)
        else:
            await self._build_index()

    def _load_index(self, index_file: str, metadata_file: str):
        """Load pre-built FAISS index."""
        import faiss
        logger.info("Loading existing FAISS index...")
        self.index = faiss.read_index(index_file)
        with open(metadata_file, "rb") as f:
            self.recipes = pickle.load(f)
        logger.info(f"✅ FAISS index loaded with {len(self.recipes)} recipes")

    async def _build_index(self):
        """Build FAISS index from recipe dataset."""
        import faiss

        logger.info("Building FAISS index from recipe data...")

        # Load recipes - use sample if no custom dataset provided
        recipes_path = settings.RECIPES_DATA_PATH
        if os.path.exists(recipes_path):
            with open(recipes_path, "r") as f:
                self.recipes = json.load(f)
            logger.info(f"Loaded {len(self.recipes)} recipes from {recipes_path}")
        else:
            logger.info("No custom recipes found. Using built-in sample recipes.")
            self.recipes = SAMPLE_RECIPES

        # Create embeddings from ingredient+title text
        texts = [
            f"{r['title']} - ingredients: {r['ingredients_text']}"
            for r in self.recipes
        ]

        logger.info(f"Computing embeddings for {len(texts)} recipes...")
        embeddings = self.embeddings_model.encode(texts, show_progress_bar=True, batch_size=32)
        embeddings = embeddings.astype(np.float32)

        # Normalize for cosine similarity
        faiss.normalize_L2(embeddings)

        # Build FAISS index (Inner Product = cosine similarity after normalization)
        self.index = faiss.IndexFlatIP(settings.EMBEDDING_DIM)
        self.index.add(embeddings)

        # Save index
        os.makedirs(settings.FAISS_INDEX_PATH, exist_ok=True)
        faiss.write_index(self.index, os.path.join(settings.FAISS_INDEX_PATH, "index.faiss"))
        with open(os.path.join(settings.FAISS_INDEX_PATH, "metadata.pkl"), "wb") as f:
            pickle.dump(self.recipes, f)

        logger.info(f"✅ FAISS index built and saved with {len(self.recipes)} recipes")

    def retrieve_recipes(
        self,
        ingredients: List[str],
        top_k: int = None,
        preferences=None,
    ) -> List[Dict[str, Any]]:
        """
        Retrieve top-k recipes based on ingredient similarity.
        Applies preference filtering post-retrieval.
        """
        if not ingredients:
            return []

        top_k = top_k or settings.FAISS_TOP_K

        # Build query string from detected ingredients
        query_text = "recipe with ingredients: " + ", ".join(ingredients)
        query_embedding = self.embeddings_model.encode([query_text]).astype(np.float32)

        import faiss
        faiss.normalize_L2(query_embedding)

        # Search FAISS index
        k = min(top_k * 3, len(self.recipes))  # retrieve more, then filter
        scores, indices = self.index.search(query_embedding, k)

        # Build results with relevance scores
        results = []
        for score, idx in zip(scores[0], indices[0]):
            if idx < 0:
                continue
            recipe = dict(self.recipes[idx])
            recipe["relevance_score"] = float(score)

            # Calculate ingredient overlap score
            recipe_ings = set(recipe["ingredients_text"].lower().split())
            query_ings = set(i.lower() for ing in ingredients for i in ing.split())
            overlap = len(recipe_ings & query_ings)
            recipe["ingredient_overlap"] = overlap

            results.append(recipe)

        # Apply preference filters
        if preferences:
            results = self._apply_filters(results, preferences)

        # Sort by combined score (FAISS similarity + ingredient overlap)
        results.sort(
            key=lambda r: r["relevance_score"] * 0.6 + r.get("ingredient_overlap", 0) * 0.04,
            reverse=True
        )

        # Annotate missing ingredients
        ing_set = set(i.lower() for ing in ingredients for i in ing.split())
        for r in results:
            recipe_ing_names = [i["name"].lower() for i in r.get("ingredients", [])]
            r["missing_ingredients"] = [
                i for i in recipe_ing_names
                if not any(word in ing_set for word in i.split())
            ]

        return results[:top_k]

    def _apply_filters(self, recipes: List[Dict], preferences) -> List[Dict]:
        """Filter recipes based on user preferences."""
        filtered = []

        for recipe in recipes:
            dietary_tags = [t.lower() for t in recipe.get("dietary_tags", [])]

            # Check dietary restrictions
            skip = False
            for pref in preferences.dietary:
                if pref == "none":
                    continue
                if pref.value not in dietary_tags:
                    skip = True
                    break

            if skip:
                continue

            # Check cooking time
            total_time = recipe.get("total_time_minutes", 999)
            time_pref = preferences.cooking_time.value
            time_limits = {
                "under_15": 15, "under_30": 30,
                "under_45": 45, "under_60": 60, "any": 9999
            }
            if total_time > time_limits.get(time_pref, 9999):
                continue

            # Check disliked ingredients
            if preferences.disliked_ingredients:
                ing_text = recipe.get("ingredients_text", "").lower()
                if any(d.lower() in ing_text for d in preferences.disliked_ingredients):
                    continue

            filtered.append(recipe)

        return filtered
