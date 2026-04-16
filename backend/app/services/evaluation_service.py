"""
PantryChef - Evaluation Metrics Service
Implements: Ingredient P/R/F1, ROUGE, BERTScore
"""
import logging
from typing import List, Dict, Tuple
from app.models.schemas import EvaluationMetrics

logger = logging.getLogger(__name__)


def compute_ingredient_metrics(
    predicted: List[str],
    ground_truth: List[str]
) -> Tuple[float, float, float]:
    """
    Compute Precision, Recall, F1 for ingredient detection.

    Precision = |predicted ∩ ground_truth| / |predicted|
    Recall    = |predicted ∩ ground_truth| / |ground_truth|
    F1        = 2 * (P * R) / (P + R)

    Uses partial matching (e.g., "cherry tomatoes" matches "tomatoes")
    """
    pred_set = set(i.lower().strip() for i in predicted)
    gt_set = set(i.lower().strip() for i in ground_truth)

    if not pred_set and not gt_set:
        return 1.0, 1.0, 1.0
    if not pred_set or not gt_set:
        return 0.0, 0.0, 0.0

    # Exact match
    exact_matches = pred_set & gt_set

    # Partial match (substring)
    partial_matches = set()
    for p in pred_set:
        for g in gt_set:
            if p in g or g in p:
                partial_matches.add(p)
                break

    # Combined matches
    all_matches = exact_matches | partial_matches
    true_positives = len(all_matches)

    precision = true_positives / len(pred_set) if pred_set else 0.0
    recall = true_positives / len(gt_set) if gt_set else 0.0

    if precision + recall == 0:
        f1 = 0.0
    else:
        f1 = 2 * precision * recall / (precision + recall)

    return round(precision, 4), round(recall, 4), round(f1, 4)


def compute_rouge_scores(hypothesis: str, reference: str) -> Dict[str, float]:
    """
    Compute ROUGE-1, ROUGE-2, ROUGE-L scores.
    Falls back to manual implementation if rouge_score not installed.
    """
    try:
        from rouge_score import rouge_scorer
        scorer = rouge_scorer.RougeScorer(["rouge1", "rouge2", "rougeL"], use_stemmer=True)
        scores = scorer.score(reference, hypothesis)
        return {
            "rouge_1": round(scores["rouge1"].fmeasure, 4),
            "rouge_2": round(scores["rouge2"].fmeasure, 4),
            "rouge_l": round(scores["rougeL"].fmeasure, 4),
        }
    except ImportError:
        logger.warning("rouge_score not installed, using manual ROUGE implementation")
        return _manual_rouge(hypothesis, reference)


def _manual_rouge(hypothesis: str, reference: str) -> Dict[str, float]:
    """Manual ROUGE implementation as fallback."""
    def tokenize(text):
        return text.lower().split()

    def ngrams(tokens, n):
        return [tuple(tokens[i:i+n]) for i in range(len(tokens) - n + 1)]

    def rouge_n(hyp_tokens, ref_tokens, n):
        hyp_ngrams = ngrams(hyp_tokens, n)
        ref_ngrams = ngrams(ref_tokens, n)
        if not hyp_ngrams or not ref_ngrams:
            return 0.0
        from collections import Counter
        hyp_count = Counter(hyp_ngrams)
        ref_count = Counter(ref_ngrams)
        overlap = sum(min(hyp_count[ng], ref_count[ng]) for ng in hyp_count)
        precision = overlap / len(hyp_ngrams)
        recall = overlap / len(ref_ngrams)
        if precision + recall == 0:
            return 0.0
        return 2 * precision * recall / (precision + recall)

    def lcs_length(x, y):
        m, n = len(x), len(y)
        dp = [[0] * (n + 1) for _ in range(m + 1)]
        for i in range(1, m + 1):
            for j in range(1, n + 1):
                if x[i-1] == y[j-1]:
                    dp[i][j] = dp[i-1][j-1] + 1
                else:
                    dp[i][j] = max(dp[i-1][j], dp[i][j-1])
        return dp[m][n]

    hyp_tokens = tokenize(hypothesis)
    ref_tokens = tokenize(reference)

    r1 = rouge_n(hyp_tokens, ref_tokens, 1)
    r2 = rouge_n(hyp_tokens, ref_tokens, 2)

    # ROUGE-L using LCS
    lcs = lcs_length(hyp_tokens, ref_tokens)
    if not hyp_tokens or not ref_tokens:
        rl = 0.0
    else:
        p = lcs / len(hyp_tokens)
        r = lcs / len(ref_tokens)
        rl = 2 * p * r / (p + r) if (p + r) > 0 else 0.0

    return {
        "rouge_1": round(r1, 4),
        "rouge_2": round(r2, 4),
        "rouge_l": round(rl, 4),
    }


def compute_bert_score(hypothesis: str, reference: str) -> Dict[str, float]:
    """
    Compute BERTScore using microsoft/deberta or falls back to TF-IDF cosine similarity.
    BERTScore measures semantic similarity using contextual embeddings.
    """
    try:
        from bert_score import score as bert_score
        P, R, F1 = bert_score(
            [hypothesis], [reference],
            lang="en",
            rescale_with_baseline=True,
            verbose=False,
        )
        return {
            "bert_score_precision": round(P.mean().item(), 4),
            "bert_score_recall": round(R.mean().item(), 4),
            "bert_score_f1": round(F1.mean().item(), 4),
        }
    except ImportError:
        logger.warning("bert_score not installed, using TF-IDF cosine similarity as proxy")
        return _tfidf_similarity(hypothesis, reference)


def _tfidf_similarity(hypothesis: str, reference: str) -> Dict[str, float]:
    """TF-IDF cosine similarity as BERTScore proxy."""
    try:
        from sklearn.feature_extraction.text import TfidfVectorizer
        from sklearn.metrics.pairwise import cosine_similarity
        vectorizer = TfidfVectorizer()
        tfidf = vectorizer.fit_transform([hypothesis, reference])
        sim = cosine_similarity(tfidf[0:1], tfidf[1:2])[0][0]
        return {
            "bert_score_precision": round(float(sim), 4),
            "bert_score_recall": round(float(sim), 4),
            "bert_score_f1": round(float(sim), 4),
        }
    except Exception:
        return {
            "bert_score_precision": 0.0,
            "bert_score_recall": 0.0,
            "bert_score_f1": 0.0,
        }


def evaluate_system(
    predicted_ingredients: List[str],
    ground_truth_ingredients: List[str],
    generated_recipe_text: str,
    reference_recipe_text: str,
) -> EvaluationMetrics:
    """
    Full evaluation pipeline.
    Returns all metrics in a single EvaluationMetrics object.
    """
    precision, recall, f1 = compute_ingredient_metrics(
        predicted_ingredients, ground_truth_ingredients
    )

    rouge = compute_rouge_scores(generated_recipe_text, reference_recipe_text)
    bert = compute_bert_score(generated_recipe_text, reference_recipe_text)

    return EvaluationMetrics(
        ingredient_precision=precision,
        ingredient_recall=recall,
        ingredient_f1=f1,
        rouge_1=rouge["rouge_1"],
        rouge_2=rouge["rouge_2"],
        rouge_l=rouge["rouge_l"],
        bert_score_precision=bert["bert_score_precision"],
        bert_score_recall=bert["bert_score_recall"],
        bert_score_f1=bert["bert_score_f1"],
    )
