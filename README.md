# 🍳 PantryChef — Multimodal AI for Zero-Waste Cooking

> A production-quality, end-to-end AI system that converts pantry/fridge photos into personalized recipes with audio narration.

---

## 📐 System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         MOBILE APP (Flutter)                     │
│  ┌──────────┐  ┌──────────────┐  ┌────────────┐  ┌──────────┐  │
│  │ Camera / │  │  Preferences │  │  Recipe    │  │  Audio   │  │
│  │ Gallery  │  │  Screen      │  │  Display   │  │ Playback │  │
│  └────┬─────┘  └──────────────┘  └────────────┘  └──────────┘  │
└───────┼─────────────────────────────────────────────────────────┘
        │  HTTP Multipart POST /api/v1/analyze
        ▼
┌───────────────────────────────────────────────────────────────┐
│                     FastAPI Backend                            │
│                                                                │
│  ┌──────────────────────────────────────────────────────────┐ │
│  │                   /api/v1/analyze                         │ │
│  └────────┬─────────────────────────────────────────────────┘ │
│           │                                                    │
│     ┌─────▼──────┐   ┌──────────────┐   ┌─────────────────┐  │
│     │  Vision    │   │  FAISS RAG   │   │  Recipe Gen     │  │
│     │  Service   │   │  Service     │   │  Service        │  │
│     │            │   │              │   │                 │  │
│     │ BLIP-2 /   │──▶│ SentTrans   │──▶│ OpenAI /        │  │
│     │ LLaVA-1.5  │   │ Embeddings  │   │ Mistral-7B /    │  │
│     │ (Vision-   │   │ + FAISS     │   │ Rule-based      │  │
│     │  Language) │   │ IndexFlatIP │   │                 │  │
│     └────────────┘   └─────────────┘   └────────┬────────┘  │
│                                                  │           │
│                                         ┌────────▼────────┐  │
│                                         │   TTS Service   │  │
│                                         │   (gTTS /       │  │
│                                         │    pyttsx3)     │  │
│                                         └─────────────────┘  │
└───────────────────────────────────────────────────────────────┘

Data Flow:
Image → Ingredient Detection → Embedding Query → FAISS Retrieval
      → Recipe Personalization → TTS Generation → JSON + Audio URL
```

---

## 📁 Project Structure

```
pantrychef/
├── backend/
│   ├── app/
│   │   ├── main.py                 # FastAPI app entry point
│   │   ├── api/
│   │   │   └── routes.py           # All API endpoints
│   │   ├── core/
│   │   │   ├── config.py           # Settings (pydantic-settings)
│   │   │   ├── startup.py          # Service initialization
│   │   │   └── state.py            # App-level singleton state
│   │   ├── models/
│   │   │   └── schemas.py          # Pydantic request/response models
│   │   └── services/
│   │       ├── vision_service.py   # BLIP-2 / LLaVA / Mock
│   │       ├── rag_service.py      # FAISS + SentenceTransformers
│   │       ├── recipe_service.py   # LLM personalization
│   │       ├── tts_service.py      # gTTS / pyttsx3
│   │       └── evaluation_service.py # P/R/F1, ROUGE, BERTScore
│   ├── tests/
│   │   └── test_pantrychef.py      # Pytest suite
│   ├── gradio_demo.py              # Gradio quick-test UI
│   ├── requirements.txt
│   ├── Dockerfile
│   └── .env.example
├── mobile/
│   ├── lib/
│   │   ├── main.dart               # App entry + theme
│   │   ├── models/
│   │   │   └── models.dart         # Dart data models
│   │   ├── services/
│   │   │   ├── api_service.dart    # HTTP client
│   │   │   └── providers.dart      # Riverpod state
│   │   ├── screens/
│   │   │   ├── home_screen.dart    # Image capture + upload
│   │   │   ├── results_screen.dart # Ingredients + recipes
│   │   │   ├── recipe_detail_screen.dart  # Full recipe view
│   │   │   └── preferences_screen.dart    # User preferences
│   │   └── widgets/
│   │       └── widgets.dart        # Reusable UI components
│   └── pubspec.yaml
├── scripts/
│   └── prepare_data.py             # Dataset preparation
├── docker/
│   └── docker-compose.yml
└── README.md
```

---

## ⚙️ Setup Instructions

### Prerequisites
- Python 3.10+
- Flutter 3.16+ (for mobile app)
- 8GB RAM minimum (16GB recommended for BLIP-2)
- GPU optional but recommended for vision models

---

### Backend Setup

```bash
# 1. Clone and enter project
cd pantrychef/backend

# 2. Create virtual environment
python -m venv venv
source venv/bin/activate   # Windows: venv\Scripts\activate

# 3. Install dependencies
pip install -r requirements.txt

# 4. Configure environment
cp .env.example .env
# Edit .env as needed (defaults work for mock mode)

# 5. Prepare recipe data + FAISS index
python ../scripts/prepare_data.py --source sample

# 6. Start the server
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# API docs: http://localhost:8000/docs
```

#### Backend Configuration Options

| `VISION_MODEL` | Description | Hardware |
|---|---|---|
| `mock` | Random sample data, instant | Any |
| `blip2` | BLIP-2 OPT-2.7B (recommended) | 8GB RAM / GPU |
| `llava` | LLaVA-1.5-7B (best quality) | 16GB GPU VRAM |

| `LLM_BACKEND` | Description |
|---|---|
| `mock` | Rule-based personalization (default) |
| `openai` | GPT-4o-mini (set `OPENAI_API_KEY`) |
| `huggingface` | Mistral-7B-Instruct local |

---

### Flutter App Setup

```bash
cd pantrychef/mobile

# 1. Install Flutter (https://flutter.dev/docs/get-started)
# 2. Verify installation
flutter doctor

# 3. Install dependencies
flutter pub get

# 4. Edit lib/services/api_service.dart
# Change _baseUrl to your backend IP:
#   Android emulator:  http://10.0.2.2:8000/api/v1
#   iOS simulator:     http://localhost:8000/api/v1
#   Physical device:   http://YOUR_IP:8000/api/v1

# 5. Run on emulator/device
flutter run

# Or build APK
flutter build apk --release
```

---

### Gradio Demo (optional, no Flutter needed)

```bash
cd pantrychef/backend
pip install gradio httpx
python gradio_demo.py
# Open http://localhost:7860
```

---

### Docker Setup

```bash
cd pantrychef/docker

# Start with mock mode (fastest)
docker-compose up

# Start with BLIP-2 vision
VISION_MODEL=blip2 docker-compose up

# With OpenAI recipe generation
VISION_MODEL=blip2 LLM_BACKEND=openai OPENAI_API_KEY=sk-... docker-compose up
```

---

## 🔌 API Reference

### `POST /api/v1/analyze`
Main endpoint. Accepts image + preferences, returns recipes + audio.

**Request**: `multipart/form-data`
- `image`: Image file (JPEG/PNG, max 20MB)
- `preferences_json`: JSON string (see UserPreferences schema)
- `max_recipes`: int (1-10, default 3)
- `generate_audio`: bool (default true)

**Response**: `PantryAnalysisResponse`
```json
{
  "session_id": "abc12345",
  "detected_ingredients": {
    "ingredients": ["eggs", "milk", "cheese"],
    "confidence_scores": {"eggs": 0.94, "milk": 0.88},
    "model_used": "blip2"
  },
  "recipes": [...],
  "audio_url": "/api/v1/audio/recipe_abc12345_xyz.mp3",
  "zero_waste_score": 0.82,
  "processing_time_ms": 3240
}
```

### `POST /api/v1/evaluate`
Run evaluation metrics on any text pair.

### `GET /api/v1/audio/{filename}`
Stream TTS audio file.

### `GET /api/v1/recipes/search?q=eggs,cheese`
Search recipes by text.

---

## 🧪 Testing

```bash
cd backend

# Run all tests
pytest tests/ -v

# Run with coverage
pytest tests/ --cov=app --cov-report=html

# Test specific module
pytest tests/test_pantrychef.py::TestRAGService -v

# Test API directly with curl
curl -X POST http://localhost:8000/api/v1/evaluate \
  -H "Content-Type: application/json" \
  -d '{
    "predicted_ingredients": ["eggs", "milk", "cheese"],
    "ground_truth_ingredients": ["eggs", "milk", "butter"],
    "generated_recipe_text": "Beat eggs with milk. Add cheese.",
    "reference_recipe_text": "Whisk eggs and milk. Cook in buttered pan."
  }'
```

---

## 📊 Evaluation Metrics

### Ingredient Detection: Precision / Recall / F1

```python
# TP = correctly detected ingredients (partial match supported)
Precision = TP / |predicted|    # Are detected ingredients correct?
Recall    = TP / |ground_truth| # Did we find all ingredients?
F1        = 2 * P * R / (P + R) # Harmonic mean
```

**Partial matching**: "cherry tomatoes" ↔ "tomatoes" counts as a match.

### Recipe Quality: ROUGE
- **ROUGE-1**: Unigram overlap (word coverage)
- **ROUGE-2**: Bigram overlap (phrase fluency)
- **ROUGE-L**: Longest common subsequence (structure)

### Semantic Similarity: BERTScore
- Uses contextual embeddings (DeBERTa) to compare meaning
- More robust than n-gram overlap for paraphrasing

**Target scores** (good baseline):
| Metric | Acceptable | Good |
|---|---|---|
| Ingredient F1 | > 0.60 | > 0.80 |
| ROUGE-L | > 0.30 | > 0.50 |
| BERTScore F1 | > 0.60 | > 0.80 |

---

## 🚀 Optimization Strategies

### Model Efficiency
- **Quantization**: Load BLIP-2 in INT8 with `load_in_8bit=True` (bitsandbytes)
- **Batching**: Process multiple images in one forward pass
- **Caching**: Vision outputs cached by image hash
- **FAISS**: Use `IndexIVFFlat` for datasets > 100K recipes (faster approximate search)

### Latency
- Async FastAPI endpoints prevent blocking
- TTS audio cached by content hash
- FAISS index pre-loaded in memory at startup
- Gunicorn multi-worker for concurrent requests

### Memory
- Use `torch.float16` on GPU (halves VRAM)
- `low_cpu_mem_usage=True` for large model loading
- Stream large responses with FastAPI `StreamingResponse`

---

## 🎯 Design Decisions

| Component | Chosen | Alternative | Reason |
|---|---|---|---|
| Vision | BLIP-2 OPT-2.7B | LLaVA-1.5-7B | BLIP-2 runs on CPU; LLaVA needs GPU |
| Embeddings | all-MiniLM-L6-v2 | text-embedding-3-small | Free, fast, 384-dim is sufficient |
| Retrieval | FAISS IndexFlatIP | Milvus / Weaviate | No external server needed |
| LLM | GPT-4o-mini / rule-based | Mistral-7B local | Cost-quality tradeoff |
| TTS | gTTS | ElevenLabs | Free, sufficient quality |
| Backend | FastAPI | Flask / Django | Async, auto-docs, Pydantic |
| Mobile | Flutter | React Native | Single codebase, native perf |
| State | Riverpod | Provider / Bloc | Type-safe, testable |

---

## ☁️ Deployment

### Render / Railway / Fly.io (recommended for demo)
```bash
# Render: connect GitHub repo, set environment variables in dashboard
# Set: VISION_MODEL=mock LLM_BACKEND=mock (free tier)
# Or:  VISION_MODEL=blip2 LLM_BACKEND=openai (paid tier)
```

### AWS EC2 / GCP Compute Engine
```bash
# t3.xlarge (16GB RAM) for BLIP-2
# g4dn.xlarge (16GB VRAM) for LLaVA

docker-compose up -d
# Configure Nginx reverse proxy + SSL
```

### Mobile Distribution
- **Android**: `flutter build apk --release` → upload to Play Console
- **iOS**: `flutter build ipa` → upload to App Store Connect

---

## ♻️ Zero-Waste Philosophy

PantryChef maximizes the **Zero-Waste Score** by:
1. Retrieving recipes that use the most available ingredients
2. Suggesting substitutions with pantry items
3. Providing tips to use scraps, peels, and wilting produce
4. Flagging "missing" ingredients so users can choose minimal shopping

---

## 📝 License
MIT License — see LICENSE file.

Built as a portfolio/research prototype demonstrating multimodal AI in production.
