"""
PantryChef - Vision Service
Supports: BLIP-2 (recommended), LLaVA-1.5 (GPU required), Mock (dev/testing)
"""
import logging
import re
from typing import Dict, Tuple
from PIL import Image
import io
from app.core.config import settings

logger = logging.getLogger(__name__)


INGREDIENT_PROMPT = """You are a kitchen assistant analyzing a fridge or pantry image.
List ALL visible food items and ingredients you can identify.
Format your response as a comma-separated list of ingredient names only.
Be specific (e.g., 'red bell pepper' not just 'vegetable').
Include condiments, spices, and sauces if visible.
Example: eggs, milk, cheddar cheese, red onion, garlic, olive oil, tomatoes
Your response:"""


class VisionService:
    def __init__(self):
        self.model = None
        self.processor = None
        self.model_type = settings.VISION_MODEL
        self._load_model()

    def _load_model(self):
        if self.model_type == "mock":
            logger.info("🎭 Using MOCK vision model (development mode)")
            return

        if self.model_type == "blip2":
            self._load_blip2()
        elif self.model_type == "llava":
            self._load_llava()
        else:
            logger.warning(f"Unknown vision model '{self.model_type}', falling back to mock")
            self.model_type = "mock"

    def _load_blip2(self):
        """
        BLIP-2 is our recommended default:
        - Runs on CPU (slowly) or GPU
        - ~5.5GB model size (opt-2.7b variant)
        - Good vision-language understanding
        - Practical alternative to full LLaVA on CPU
        """
        try:
            from transformers import Blip2Processor, Blip2ForConditionalGeneration
            import torch
            logger.info(f"Loading BLIP-2 on {settings.DEVICE}...")
            self.processor = Blip2Processor.from_pretrained(settings.VISION_MODEL_NAME)
            self.model = Blip2ForConditionalGeneration.from_pretrained(
                settings.VISION_MODEL_NAME,
                torch_dtype=torch.float16 if settings.DEVICE != "cpu" else torch.float32,
                device_map=settings.DEVICE,
            )
            if settings.DEVICE != "cpu":
                self.model = self.model.to(settings.DEVICE)
            logger.info("✅ BLIP-2 loaded successfully")
        except Exception as e:
            logger.error(f"Failed to load BLIP-2: {e}. Falling back to mock.")
            self.model_type = "mock"

    def _load_llava(self):
        """
        LLaVA-1.5-7B: Best quality, requires ~16GB GPU VRAM
        For production use with GPU infrastructure.
        """
        try:
            from transformers import LlavaNextProcessor, LlavaNextForConditionalGeneration
            import torch
            logger.info(f"Loading LLaVA-1.5 on {settings.DEVICE}...")
            self.processor = LlavaNextProcessor.from_pretrained(settings.LLAVA_MODEL_NAME)
            self.model = LlavaNextForConditionalGeneration.from_pretrained(
                settings.LLAVA_MODEL_NAME,
                torch_dtype=torch.float16,
                low_cpu_mem_usage=True,
                device_map="auto",
            )
            logger.info("✅ LLaVA-1.5 loaded successfully")
        except Exception as e:
            logger.error(f"Failed to load LLaVA: {e}. Falling back to BLIP-2.")
            self.model_type = "blip2"
            self._load_blip2()

    async def detect_ingredients(self, image_bytes: bytes) -> Tuple[list, Dict[str, float], str]:
        """
        Detect ingredients from image bytes.
        Returns: (ingredients_list, confidence_scores, raw_response)
        """
        image = Image.open(io.BytesIO(image_bytes)).convert("RGB")

        if self.model_type == "mock":
            return self._mock_detection(image)
        elif self.model_type == "blip2":
            return await self._blip2_detection(image)
        elif self.model_type == "llava":
            return await self._llava_detection(image)

    def _mock_detection(self, image: Image.Image) -> Tuple[list, Dict[str, float], str]:
        """
        Mock detection for development/testing.
        Returns realistic sample ingredients.
        """
        sample_ingredients = [
            "eggs", "milk", "cheddar cheese", "red onion", "garlic",
            "olive oil", "tomatoes", "spinach", "bell pepper", "butter",
            "pasta", "chicken breast", "lemon", "broccoli"
        ]
        import random
        random.seed(hash(image.size))
        n = random.randint(6, 12)
        ingredients = random.sample(sample_ingredients, n)
        confidence = {ing: round(random.uniform(0.75, 0.99), 3) for ing in ingredients}
        raw = ", ".join(ingredients)
        return ingredients, confidence, raw

    async def _blip2_detection(self, image: Image.Image) -> Tuple[list, Dict[str, float], str]:
        """Run BLIP-2 inference."""
        import torch
        inputs = self.processor(image, INGREDIENT_PROMPT, return_tensors="pt").to(settings.DEVICE)
        with torch.no_grad():
            generated_ids = self.model.generate(
                **inputs,
                max_new_tokens=200,
                num_beams=4,
                early_stopping=True,
            )
        raw_response = self.processor.batch_decode(generated_ids, skip_special_tokens=True)[0]
        ingredients, confidence = self._parse_ingredients(raw_response)
        return ingredients, confidence, raw_response

    async def _llava_detection(self, image: Image.Image) -> Tuple[list, Dict[str, float], str]:
        """Run LLaVA inference."""
        import torch
        conversation = [
            {"role": "user", "content": [
                {"type": "image"},
                {"type": "text", "text": INGREDIENT_PROMPT}
            ]}
        ]
        prompt = self.processor.apply_chat_template(conversation, add_generation_prompt=True)
        inputs = self.processor(images=image, text=prompt, return_tensors="pt").to(settings.DEVICE)
        with torch.no_grad():
            output = self.model.generate(
                **inputs,
                max_new_tokens=300,
                do_sample=False,
            )
        raw_response = self.processor.decode(output[0], skip_special_tokens=True)
        raw_response = raw_response.split("ASSISTANT:")[-1].strip()
        ingredients, confidence = self._parse_ingredients(raw_response)
        return ingredients, confidence, raw_response

    def _parse_ingredients(self, raw_text: str) -> Tuple[list, Dict[str, float]]:
        """Parse comma-separated or newline-separated ingredient list."""
        raw_text = raw_text.strip()
        # Remove common preamble phrases
        for phrase in ["Here are the ingredients:", "I can see:", "Ingredients:", "Foods:"]:
            raw_text = raw_text.replace(phrase, "")

        # Split by comma or newline
        parts = re.split(r"[,\n•\-]", raw_text)
        ingredients = []
        for part in parts:
            cleaned = part.strip().strip(".")
            cleaned = re.sub(r"^\d+[\.\)]\s*", "", cleaned)  # remove numbering
            if cleaned and len(cleaned) > 1 and len(cleaned) < 50:
                ingredients.append(cleaned.lower())

        # Assign mock confidence (no ground-truth available without fine-tuned model)
        confidence = {ing: round(0.85 + hash(ing) % 100 / 1000, 3) for ing in ingredients}
        return ingredients, confidence
