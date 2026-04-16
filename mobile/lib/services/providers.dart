// PantryChef - State Providers (Riverpod)
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../services/api_service.dart';

// ─── API Service ───────────────────────────────────────────────
final apiServiceProvider = Provider<ApiService>((ref) => ApiService());

// Load persisted server URL once at app start
final serverUrlInitProvider = FutureProvider<void>((ref) async {
  await ApiService.loadSavedUrl();
});

// ─── Preferences State ─────────────────────────────────────────
class PreferencesNotifier extends StateNotifier<UserPreferences> {
  PreferencesNotifier() : super(const UserPreferences());

  void updateDietary(List<String> dietary) =>
      state = UserPreferences(
        dietary: dietary,
        cookingTime: state.cookingTime,
        servings: state.servings,
        dislikedIngredients: state.dislikedIngredients,
        skillLevel: state.skillLevel,
      );

  void updateCookingTime(String cookingTime) =>
      state = UserPreferences(
        dietary: state.dietary,
        cookingTime: cookingTime,
        servings: state.servings,
        dislikedIngredients: state.dislikedIngredients,
        skillLevel: state.skillLevel,
      );

  void updateServings(int servings) =>
      state = UserPreferences(
        dietary: state.dietary,
        cookingTime: state.cookingTime,
        servings: servings,
        dislikedIngredients: state.dislikedIngredients,
        skillLevel: state.skillLevel,
      );

  void updateDisliked(List<String> disliked) =>
      state = UserPreferences(
        dietary: state.dietary,
        cookingTime: state.cookingTime,
        servings: state.servings,
        dislikedIngredients: disliked,
        skillLevel: state.skillLevel,
      );

  void updateSkillLevel(String level) =>
      state = UserPreferences(
        dietary: state.dietary,
        cookingTime: state.cookingTime,
        servings: state.servings,
        dislikedIngredients: state.dislikedIngredients,
        skillLevel: level,
      );
}

final preferencesProvider =
    StateNotifierProvider<PreferencesNotifier, UserPreferences>(
  (ref) => PreferencesNotifier(),
);

// ─── Analysis State ────────────────────────────────────────────
enum AnalysisStatus { idle, analyzing, success, error }

class AnalysisState {
  final AnalysisStatus status;
  final File? selectedImage;
  final PantryAnalysisResponse? result;
  final String? errorMessage;
  final String? loadingStep;

  const AnalysisState({
    this.status = AnalysisStatus.idle,
    this.selectedImage,
    this.result,
    this.errorMessage,
    this.loadingStep,
  });

  AnalysisState copyWith({
    AnalysisStatus? status,
    File? selectedImage,
    PantryAnalysisResponse? result,
    String? errorMessage,
    String? loadingStep,
  }) =>
      AnalysisState(
        status: status ?? this.status,
        selectedImage: selectedImage ?? this.selectedImage,
        result: result ?? this.result,
        errorMessage: errorMessage ?? this.errorMessage,
        loadingStep: loadingStep ?? this.loadingStep,
      );

  bool get isLoading => status == AnalysisStatus.analyzing;
  bool get hasResult => status == AnalysisStatus.success && result != null;
  bool get hasError => status == AnalysisStatus.error;
}

class AnalysisNotifier extends StateNotifier<AnalysisState> {
  final ApiService _api;
  final Ref _ref;

  AnalysisNotifier(this._api, this._ref) : super(const AnalysisState());

  void setImage(File image) {
    state = state.copyWith(
      selectedImage: image,
      status: AnalysisStatus.idle,
      result: null,
      errorMessage: null,
    );
  }

  Future<void> analyze() async {
    final image = state.selectedImage;
    if (image == null) return;

    final preferences = _ref.read(preferencesProvider);

    state = state.copyWith(
      status: AnalysisStatus.analyzing,
      loadingStep: '🔌 Connecting to server...',
      errorMessage: null,
    );

    // Health check first — gives a clear error immediately instead of
    // waiting 120s for the analysis request to time out.
    final health = await _api.checkHealth();
    if (!health.ok) {
      state = state.copyWith(
        status: AnalysisStatus.error,
        errorMessage: health.error ??
            'Could not reach the server. Tap ⚙ to check the address.',
        loadingStep: null,
      );
      return;
    }

    state = state.copyWith(loadingStep: '🔍 Detecting ingredients...');

    try {
      await Future.delayed(const Duration(milliseconds: 200));
      state = state.copyWith(loadingStep: '🧠 Analyzing with AI vision...');

      final result = await _api.analyzePantry(
        imageFile: image,
        preferences: preferences,
        maxRecipes: 3,
        generateAudio: true,
      );

      state = state.copyWith(loadingStep: '🍳 Generating recipes...');
      await Future.delayed(const Duration(milliseconds: 200));

      state = state.copyWith(
        status: AnalysisStatus.success,
        result: result,
        loadingStep: null,
      );
    } on ApiException catch (e) {
      state = state.copyWith(
        status: AnalysisStatus.error,
        errorMessage: e.message,
        loadingStep: null,
      );
    } catch (e) {
      state = state.copyWith(
        status: AnalysisStatus.error,
        errorMessage: 'Unexpected error: $e',
        loadingStep: null,
      );
    }
  }

  void reset() {
    state = const AnalysisState();
  }
}

final analysisProvider =
    StateNotifierProvider<AnalysisNotifier, AnalysisState>((ref) {
  final api = ref.watch(apiServiceProvider);
  return AnalysisNotifier(api, ref);
});

// ─── Selected Recipe ───────────────────────────────────────────
final selectedRecipeIndexProvider = StateProvider<int>((ref) => 0);

final selectedRecipeProvider = Provider<Recipe?>((ref) {
  final state = ref.watch(analysisProvider);
  if (!state.hasResult) return null;
  final idx = ref.watch(selectedRecipeIndexProvider);
  final recipes = state.result!.recipes;
  if (idx >= recipes.length) return null;
  return recipes[idx];
});

// ─── Audio State ───────────────────────────────────────────────
enum AudioStatus { idle, loading, playing, paused, stopped, error }

class AudioState {
  final AudioStatus status;
  final String? audioUrl;
  final Duration position;
  final Duration duration;

  const AudioState({
    this.status = AudioStatus.idle,
    this.audioUrl,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  AudioState copyWith({
    AudioStatus? status,
    String? audioUrl,
    Duration? position,
    Duration? duration,
  }) =>
      AudioState(
        status: status ?? this.status,
        audioUrl: audioUrl ?? this.audioUrl,
        position: position ?? this.position,
        duration: duration ?? this.duration,
      );

  bool get isPlaying => status == AudioStatus.playing;
  bool get isLoading => status == AudioStatus.loading;

  double get progress =>
      duration.inMilliseconds > 0
          ? position.inMilliseconds / duration.inMilliseconds
          : 0.0;
}

final audioStateProvider = StateProvider<AudioState>((ref) => const AudioState());