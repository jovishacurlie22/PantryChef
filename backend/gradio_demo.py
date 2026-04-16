"""
PantryChef — Gradio Web Demo
==============================
Self-contained: all AI services run directly inside this script.
No separate FastAPI server needed.

Run:
    python gradio_demo.py

Then open:  http://localhost:7860
"""

import asyncio
import base64
import json
import logging
import os
import sys
import tempfile

# ── Make sure the app package is importable ──────────────────────
sys.path.insert(0, os.path.dirname(__file__))

import gradio as gr
from PIL import Image
import numpy as np

logging.basicConfig(level=logging.INFO,
                    format="%(asctime)s [%(levelname)s] %(message)s")
logger = logging.getLogger(__name__)

# ── Lazy-loaded service singletons ───────────────────────────────
_vision = None
_rag    = None
_recipe = None
_tts    = None
_ready  = False


def _init_services():
    global _vision, _rag, _recipe, _tts, _ready
    if _ready:
        return

    os.makedirs("data/faiss_index", exist_ok=True)
    os.makedirs("data/audio",       exist_ok=True)

    from app.services.vision_service  import VisionService
    from app.services.rag_service     import RAGService
    from app.services.recipe_service  import RecipeService
    from app.services.tts_service     import TTSService

    _vision = VisionService()

    _rag = RAGService()
    asyncio.run(_rag.initialize())

    _recipe = RecipeService()
    _tts    = TTSService()
    _ready  = True
    logger.info("✅ All services ready")


# ── Helpers ───────────────────────────────────────────────────────

def _pil_from_gradio(img) -> bytes:
    """Convert Gradio image (numpy array or PIL) to JPEG bytes."""
    if img is None:
        return None
    if isinstance(img, np.ndarray):
        pil = Image.fromarray(img.astype("uint8"))
    elif isinstance(img, Image.Image):
        pil = img
    else:
        return None
    buf = tempfile.SpooledTemporaryFile()
    pil.convert("RGB").save(buf, format="JPEG", quality=90)
    buf.seek(0)
    return buf.read()


def _fmt_time(minutes: int) -> str:
    if minutes < 60:
        return f"{minutes} min"
    h, m = divmod(minutes, 60)
    return f"{h}h {m}m" if m else f"{h}h"


def _audio_to_data_uri(path: str) -> str:
    """Read an mp3 file and return a base64 data URI for inline <audio>."""
    if not path or not os.path.exists(path):
        return ""
    with open(path, "rb") as f:
        data = base64.b64encode(f.read()).decode()
    return f"data:audio/mpeg;base64,{data}"


# ── HTML builder ─────────────────────────────────────────────────

CSS = """
<style>
  .pc-wrap   { font-family: 'Segoe UI', sans-serif; color: #e0e0e0; }
  .pc-header { background: #1b2a1a; border-radius: 12px; padding: 16px 20px;
               margin-bottom: 16px; display: flex; align-items: center; gap: 16px; }
  .pc-ings   { background: #1a2a1a; border-radius: 10px; padding: 12px 16px;
               margin-bottom: 16px; }
  .pc-chip   { display: inline-block; background: rgba(76,175,80,.15);
               border: 1px solid rgba(76,175,80,.3); border-radius: 20px;
               padding: 3px 10px; font-size: 12px; margin: 3px; color: #a5d6a7; }
  .pc-card   { background: #1b2a1a; border-radius: 14px; border: 1px solid #2a3a2a;
               padding: 20px; margin-bottom: 20px; }
  .pc-rnum   { font-size: 11px; color: #555; margin-bottom: 4px;
               font-weight: 700; letter-spacing: 0.8px; }
  .pc-title  { font-size: 20px; font-weight: 700; color: #fff; margin: 0 0 6px; }
  .pc-desc   { color: #888; font-size: 13px; margin-bottom: 14px; line-height: 1.5; }
  .pc-stats  { display: flex; gap: 8px; flex-wrap: wrap; margin-bottom: 12px; }
  .pc-stat   { background: rgba(255,255,255,.05); border-radius: 8px;
               padding: 5px 11px; font-size: 12px; color: #ccc; }
  .pc-tag    { display: inline-block; background: rgba(76,175,80,.1);
               border: 1px solid rgba(76,175,80,.25); border-radius: 16px;
               padding: 2px 10px; font-size: 11px; color: #81c784; margin: 2px; }
  .pc-sec    { font-size: 10px; font-weight: 700; letter-spacing: 1px;
               color: #555; margin: 14px 0 8px; text-transform: uppercase; }
  .pc-ingrow { display: flex; align-items: center; padding: 7px 0;
               border-bottom: 1px solid #2a3a2a; font-size: 13px; }
  .pc-ingrow:last-child { border-bottom: none; }
  .pc-qty    { color: #4CAF50; font-weight: 700; min-width: 90px; }
  .pc-ingname{ color: #ddd; }
  .pc-step   { display: flex; gap: 14px; padding: 10px 0;
               border-bottom: 1px solid #2a3a2a; }
  .pc-step:last-child { border-bottom: none; }
  .pc-stepn  { background: #4CAF50; color: #fff; border-radius: 50%;
               width: 26px; height: 26px; display: flex; align-items: center;
               justify-content: center; font-size: 12px; font-weight: 700;
               flex-shrink: 0; margin-top: 2px; }
  .pc-stept  { color: #ccc; font-size: 13px; line-height: 1.5; }
  .pc-dur    { color: #666; font-size: 11px; margin-top: 3px; }
  .pc-tip    { background: rgba(76,175,80,.06); border-left: 3px solid #4CAF50;
               padding: 8px 12px; margin: 4px 0; font-size: 12px; color: #81c784;
               border-radius: 0 6px 6px 0; }
  .pc-missing{ background: rgba(255,152,0,.07); border: 1px solid rgba(255,152,0,.2);
               border-radius: 8px; padding: 8px 12px; font-size: 12px;
               color: #ffb74d; margin-top: 10px; }
  .pc-nutr   { display: flex; gap: 10px; flex-wrap: wrap; margin-top: 4px; }
  .pc-nitem  { text-align: center; background: rgba(255,255,255,.04);
               border-radius: 8px; padding: 8px 14px; }
  .pc-nval   { font-size: 18px; font-weight: 700; color: #fff; }
  .pc-nlbl   { font-size: 10px; color: #666; margin-top: 2px; }
  .pc-audio  { margin-top: 14px; background: rgba(76,175,80,.07);
               border: 1px solid rgba(76,175,80,.2); border-radius: 10px;
               padding: 12px 14px; }
  .pc-audio-label { font-size: 11px; font-weight: 700; letter-spacing: 0.8px;
                    color: #4CAF50; margin-bottom: 8px; }
  .pc-audio audio { width: 100%; height: 36px; outline: none; }
  .pc-audio audio::-webkit-media-controls-panel { background: #1b2a1a; }
  .divider   { border: none; border-top: 1px solid #2a3a2a; margin: 12px 0; }
</style>
"""


def _build_recipe_html(
    recipes: list,
    audio_paths: list,          # one path per recipe (or None if unavailable)
    detected: list,
    zero_waste_score: float,
    proc_ms: int,
) -> str:
    pct   = int(zero_waste_score * 100)
    color = "#4CAF50" if pct > 70 else "#FF9800" if pct > 40 else "#f44336"

    html = CSS + f"""
    <div class="pc-wrap">

    <!-- Header -->
    <div class="pc-header">
      <div>
        <div style="font-size:26px;font-weight:800;color:{color};">♻️ {pct}%</div>
        <div style="font-size:11px;color:#666;margin-top:2px;">Zero-Waste Score</div>
      </div>
      <div>
        <div style="font-size:14px;font-weight:600;color:#ccc;">
          {"Excellent — using most of your pantry!" if pct > 70
            else "Good — a few extras needed." if pct > 40
            else "You'll need some groceries."}
        </div>
        <div style="font-size:11px;color:#555;margin-top:4px;">
          Processed in {proc_ms}ms &nbsp;·&nbsp; {len(recipes)} recipe{"s" if len(recipes)!=1 else ""} found
        </div>
      </div>
    </div>

    <!-- Detected Ingredients -->
    <div class="pc-ings">
      <div style="font-size:12px;font-weight:700;color:#4CAF50;margin-bottom:8px;">
        🧺 DETECTED INGREDIENTS &nbsp;<span style="color:#555;font-weight:400">({len(detected)} found)</span>
      </div>
      {"".join(f'<span class="pc-chip">{i}</span>' for i in detected)}
    </div>
    """

    # ── One card per recipe ───────────────────────────────────────
    for idx, r in enumerate(recipes):
        n       = r.get("nutrition") or {}
        tags    = r.get("dietary_tags", [])
        tips    = r.get("zero_waste_tips", [])
        missing = r.get("missing_ingredients", [])
        ings    = r.get("ingredients", [])
        steps   = r.get("instructions", [])
        total   = r.get("total_time_minutes", 0)
        prep    = r.get("prep_time_minutes", 0)
        cook    = r.get("cook_time_minutes", 0)

        tag_html = "".join(
            f'<span class="pc-tag">{t.replace("_"," ").title()}</span>'
            for t in tags
        )

        ing_rows = "".join(
            f"""<div class="pc-ingrow">
                  <span class="pc-qty">{i.get("quantity","")}{" "+i.get("unit","") if i.get("unit") else ""}</span>
                  <span class="pc-ingname">{i.get("name","")}</span>
                </div>"""
            for i in ings
        )

        step_rows = "".join(
            f"""<div class="pc-step">
                  <div class="pc-stepn">{s.get("step_number", si+1)}</div>
                  <div>
                    <div class="pc-stept">{s.get("instruction","")}</div>
                    {f'<div class="pc-dur">⏱ ~{s["duration_minutes"]} min</div>'
                      if s.get("duration_minutes") else ""}
                  </div>
                </div>"""
            for si, s in enumerate(steps)
        )

        tip_html = "".join(
            f'<div class="pc-tip">♻️ {t}</div>' for t in tips[:3]
        )

        missing_html = (
            f'<div class="pc-missing">🛒 <b>Also need:</b> {", ".join(missing[:5])}</div>'
            if missing else ""
        )

        nutr_html = ""
        if n:
            items = [
                (n.get("calories"),  "kcal"),
                (n.get("protein_g"), "Protein g"),
                (n.get("carbs_g"),   "Carbs g"),
                (n.get("fat_g"),     "Fat g"),
                (n.get("fiber_g"),   "Fiber g"),
            ]
            nutr_html = (
                '<div class="pc-nutr">'
                + "".join(
                    f'<div class="pc-nitem">'
                    f'<div class="pc-nval">{int(v) if isinstance(v, float) and v == int(v) else v}</div>'
                    f'<div class="pc-nlbl">{lbl}</div></div>'
                    for v, lbl in items if v is not None
                )
                + "</div>"
            )

        # ── Per-recipe audio player ───────────────────────────────
        # Convert the local mp3 file to a base64 data URI so the
        # browser can play it without any extra server endpoint.
        audio_html = ""
        if idx < len(audio_paths) and audio_paths[idx]:
            data_uri = _audio_to_data_uri(audio_paths[idx])
            if data_uri:
                audio_html = f"""
                <div class="pc-audio">
                  <div class="pc-audio-label">🔊 AUDIO NARRATION — RECIPE {idx + 1}</div>
                  <audio controls preload="none">
                    <source src="{data_uri}" type="audio/mpeg">
                    Your browser does not support audio playback.
                  </audio>
                </div>"""

        html += f"""
        <div class="pc-card">
          <div class="pc-rnum">RECIPE {idx + 1} OF {len(recipes)}</div>
          <div class="pc-title">{r.get("title","")}</div>
          <div class="pc-desc">{r.get("description","")}</div>

          <div class="pc-stats">
            <span class="pc-stat">⏱ {_fmt_time(total)}</span>
            <span class="pc-stat">🔪 Prep {_fmt_time(prep)}</span>
            <span class="pc-stat">🔥 Cook {_fmt_time(cook)}</span>
            <span class="pc-stat">👥 {r.get("servings", 2)} servings</span>
            <span class="pc-stat">📊 {r.get("difficulty","").title()}</span>
            <span class="pc-stat">🌍 {r.get("cuisine","")}</span>
          </div>

          {tag_html}

          {audio_html}

          <hr class="divider">
          <div class="pc-sec">Ingredients</div>
          {ing_rows}

          <hr class="divider">
          <div class="pc-sec">Instructions</div>
          {step_rows}

          {f'<hr class="divider"><div class="pc-sec">Zero-Waste Tips</div>{tip_html}' if tips else ""}
          {f'<hr class="divider"><div class="pc-sec">Nutrition (per serving)</div>{nutr_html}' if nutr_html else ""}
          {missing_html}
        </div>
        """

    html += "</div>"
    return html


# ── Main analysis function ────────────────────────────────────────

def analyze(image, dietary, cooking_time, servings, disliked_str, gen_audio):
    """Called by Gradio when user clicks Analyze."""
    _init_services()

    if image is None:
        return (
            "<p style='color:#f44336;padding:20px'>⚠️ Please upload a pantry or fridge image first.</p>",
            "{}",
        )

    image_bytes = _pil_from_gradio(image)
    if not image_bytes:
        return (
            "<p style='color:#f44336;padding:20px'>⚠️ Could not read image.</p>",
            "{}",
        )

    from app.models.schemas import UserPreferences, DietaryPreference, CookingTimePreference
    import uuid, time

    dietary_list = [DietaryPreference(dietary)] if dietary != "none" else [DietaryPreference.NONE]
    disliked     = [d.strip() for d in disliked_str.split(",") if d.strip()]
    prefs = UserPreferences(
        dietary=dietary_list,
        cooking_time=CookingTimePreference(cooking_time),
        servings=int(servings),
        disliked_ingredients=disliked,
    )

    session_id = str(uuid.uuid4())[:8]
    t0 = time.time()

    # Step 1 — Vision
    ingredients, _confidence, _raw = asyncio.run(
        _vision.detect_ingredients(image_bytes)
    )

    # Step 2 — RAG retrieval
    retrieved = _rag.retrieve_recipes(ingredients=ingredients, top_k=9, preferences=prefs)
    if not retrieved:
        retrieved = _rag.retrieve_recipes(ingredients=ingredients, top_k=6)

    # Step 3 — Recipe generation
    recipes = asyncio.run(
        _recipe.generate_recipes(
            retrieved_recipes=retrieved,
            detected_ingredients=ingredients,
            preferences=prefs,
            max_recipes=3,
        )
    )

    proc_ms = int((time.time() - t0) * 1000)

    # Zero-waste score
    if recipes:
        missing_cnt = len(recipes[0].missing_ingredients)
        used        = max(0, len(ingredients) - missing_cnt)
        zw          = round(min(1.0, used / max(len(ingredients), 1)), 3)
    else:
        zw = 0.0

    # Step 4 — TTS for EVERY recipe
    # Each recipe gets its own audio file named by session + recipe index.
    audio_paths = []
    if gen_audio:
        for i, r in enumerate(recipes):
            recipe_text = _recipe.format_recipe_for_tts(r)
            path = asyncio.run(
                _tts.generate_audio(recipe_text, f"{session_id}_r{i}")
            )
            audio_paths.append(path)
            logger.info(f"TTS recipe {i+1}: {path}")
    else:
        audio_paths = [None] * len(recipes)

    # Serialize recipes for HTML builder + JSON output
    recipes_dicts = []
    for r in recipes:
        rd = r.dict()
        rd["dietary_tags"]        = [str(t) for t in rd.get("dietary_tags", [])]
        rd["missing_ingredients"] = rd.get("missing_ingredients", [])
        rd["ingredients"] = [
            {"name": i["name"], "quantity": i["quantity"], "unit": i.get("unit")}
            for i in rd.get("ingredients", [])
        ]
        rd["instructions"] = [
            {
                "step_number":      s["step_number"],
                "instruction":      s["instruction"],
                "duration_minutes": s.get("duration_minutes"),
            }
            for s in rd.get("instructions", [])
        ]
        recipes_dicts.append(rd)

    html_out = _build_recipe_html(
        recipes_dicts, audio_paths, ingredients, zw, proc_ms
    )

    json_data = {
        "session_id":           session_id,
        "detected_ingredients": ingredients,
        "zero_waste_score":     zw,
        "processing_time_ms":   proc_ms,
        "recipes":              recipes_dicts,
    }

    return html_out, json.dumps(json_data, indent=2, default=str)


# ── Evaluation function ───────────────────────────────────────────

def evaluate(pred_str, gt_str, gen_text, ref_text):
    from app.services.evaluation_service import evaluate_system
    pred = [i.strip() for i in pred_str.split(",") if i.strip()]
    gt   = [i.strip() for i in gt_str.split(",")   if i.strip()]
    m    = evaluate_system(pred, gt, gen_text, ref_text)
    return f"""## 📊 Evaluation Results

### 🥕 Ingredient Detection
| Metric | Score |
|--------|-------|
| Precision | **{m.ingredient_precision:.4f}** |
| Recall    | **{m.ingredient_recall:.4f}** |
| F1        | **{m.ingredient_f1:.4f}** |

### 📝 ROUGE (Recipe Text Quality)
| Metric | Score |
|--------|-------|
| ROUGE-1 | **{m.rouge_1:.4f}** |
| ROUGE-2 | **{m.rouge_2:.4f}** |
| ROUGE-L | **{m.rouge_l:.4f}** |

### 🤖 BERTScore (Semantic Similarity)
| Metric | Score |
|--------|-------|
| Precision | **{m.bert_score_precision:.4f}** |
| Recall    | **{m.bert_score_recall:.4f}** |
| F1        | **{m.bert_score_f1:.4f}** |
"""


# ── Gradio UI ─────────────────────────────────────────────────────

DARK_CSS = """
body, .gradio-container { background: #0f1a0e !important; }
.gr-button-primary { background: #4CAF50 !important; border-color: #4CAF50 !important; }
footer { display: none !important; }
"""

with gr.Blocks(
    title="PantryChef 🍳",
    theme=gr.themes.Base(primary_hue="green", neutral_hue="gray"),
    css=DARK_CSS,
) as demo:

    gr.Markdown("""
    # 🍳 PantryChef — Multimodal AI for Zero-Waste Cooking
    Upload a fridge or pantry photo to get personalized recipes with audio narration.
    """)

    with gr.Tab("📸 Analyze Pantry"):
        with gr.Row():

            # ── Left: inputs ──────────────────────────────────────
            with gr.Column(scale=1, min_width=280):
                img_in = gr.Image(
                    label="Pantry / Fridge Photo",
                    type="numpy",
                    height=260,
                )
                with gr.Group():
                    dietary = gr.Dropdown(
                        choices=["none","vegetarian","vegan",
                                 "gluten_free","dairy_free","low_carb","keto"],
                        value="none",
                        label="🥗 Dietary Preference",
                    )
                    cooking_time = gr.Dropdown(
                        choices=["any","under_15","under_30","under_45","under_60"],
                        value="any",
                        label="⏱ Max Cooking Time",
                    )
                    servings = gr.Slider(
                        minimum=1, maximum=8, value=2, step=1,
                        label="👥 Servings",
                    )
                    disliked = gr.Textbox(
                        label="🚫 Disliked Ingredients",
                        placeholder="e.g. mushrooms, celery",
                    )
                    gen_audio = gr.Checkbox(
                        value=True,
                        label="🔊 Generate Audio (one per recipe)",
                    )

                analyze_btn = gr.Button(
                    "🔍 Find Recipes", variant="primary", size="lg"
                )

            # ── Right: outputs ────────────────────────────────────
            with gr.Column(scale=2):
                recipe_html = gr.HTML(
                    value="<p style='color:#555;text-align:center;padding:40px'>"
                          "Upload an image and click <b>Find Recipes</b> to begin.</p>"
                )

        with gr.Accordion("📄 Raw JSON", open=False):
            json_out = gr.Code(language="json", label="API Response")

        # 2 outputs now: html + json  (audio is embedded inside the HTML)
        analyze_btn.click(
            fn=analyze,
            inputs=[img_in, dietary, cooking_time, servings, disliked, gen_audio],
            outputs=[recipe_html, json_out],
            show_progress="full",
        )

    # ── Evaluation Tab ────────────────────────────────────────────
    with gr.Tab("📊 Evaluation Metrics"):
        gr.Markdown("Measure ingredient detection accuracy and recipe text quality.")
        with gr.Row():
            with gr.Column():
                pred_ings = gr.Textbox(
                    label="Predicted Ingredients (comma-separated)",
                    value="eggs, milk, cheese, garlic",
                )
                gt_ings = gr.Textbox(
                    label="Ground Truth Ingredients (comma-separated)",
                    value="eggs, milk, cheese, butter, garlic",
                )
                gen_text = gr.Textbox(
                    label="Generated Recipe Text", lines=3,
                    value="Beat eggs with milk. Add cheese and garlic. Cook in pan until set.",
                )
                ref_text = gr.Textbox(
                    label="Reference Recipe Text", lines=3,
                    value="Whisk eggs and milk together. Season with salt. "
                          "Cook in buttered pan, fold with cheese.",
                )
                eval_btn = gr.Button("📈 Compute Metrics", variant="primary")
            with gr.Column():
                eval_out = gr.Markdown()

        eval_btn.click(
            fn=evaluate,
            inputs=[pred_ings, gt_ings, gen_text, ref_text],
            outputs=eval_out,
        )

    # ── About Tab ─────────────────────────────────────────────────
    with gr.Tab("ℹ️ About"):
        gr.Markdown("""
## How It Works

```
Photo → Vision Model (BLIP-2 / LLaVA / Mock)
              ↓
       Ingredient List
              ↓
   FAISS RAG Retrieval (sentence-transformers)
              ↓
    Recipe Personalization (LLM / rule-based)
              ↓
   TTS Audio generated for EACH recipe (edge-tts / gTTS)
              ↓
   Recipes + embedded audio players shown in browser
```

## Model Backends

| Component | Default | Upgrade |
|-----------|---------|---------|
| Vision | Mock (instant) | Set `VISION_MODEL=blip2` in `.env` |
| Embeddings | all-MiniLM-L6-v2 | Always on |
| Retrieval | FAISS IndexFlatIP | Always on |
| Recipe LLM | Rule-based | Set `LLM_BACKEND=openai` + API key |
| TTS | edge-tts / gTTS | Auto-detected |

## Quick Config (`backend/.env`)

```
VISION_MODEL=mock        # mock | blip2 | llava
LLM_BACKEND=mock         # mock | openai | huggingface
OPENAI_API_KEY=sk-...    # only needed for openai
DEVICE=cpu               # cpu | cuda | mps
```
        """)


if __name__ == "__main__":
    demo.launch(
        server_name="0.0.0.0",
        server_port=7860,
        show_error=True,
        share=False,  # set True for a public gradio.live URL
    )