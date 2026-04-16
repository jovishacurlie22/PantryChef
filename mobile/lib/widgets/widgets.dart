// PantryChef - Reusable Widgets

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
// ─── Gradient Button ───────────────────────────────────────────
class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;

  const GradientButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onPressed != null && !isLoading;

    return GestureDetector(
      onTap: enabled ? onPressed : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 56,
        decoration: BoxDecoration(
          gradient: enabled
              ? LinearGradient(
                  colors: [
                    theme.colorScheme.primary,
                    theme.colorScheme.primary.withGreen(180),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
              : null,
          color: enabled ? null : Colors.white12,
          borderRadius: BorderRadius.circular(16),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: theme.colorScheme.primary.withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: enabled ? Colors.white : Colors.white38, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        color: enabled ? Colors.white : Colors.white38,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

// ─── Ingredient Chips ──────────────────────────────────────────
class IngredientChips extends StatefulWidget {
  final List<String> ingredients;
  final Map<String, double> confidenceScores;

  const IngredientChips({
    super.key,
    required this.ingredients,
    required this.confidenceScores,
  });

  @override
  State<IngredientChips> createState() => _IngredientChipsState();
}

class _IngredientChipsState extends State<IngredientChips> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _showAll
        ? widget.ingredients
        : widget.ingredients.take(12).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: items.map((ing) {
            final conf = widget.confidenceScores[ing] ?? 0.85;
            final isHighConf = conf > 0.85;
            return _IngredientChip(
              name: ing,
              confidence: conf,
              isHighConf: isHighConf,
            );
          }).toList(),
        ),
        if (widget.ingredients.length > 12) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => setState(() => _showAll = !_showAll),
            child: Row(
              children: [
                Text(
                  _showAll
                      ? 'Show less'
                      : '+ ${widget.ingredients.length - 12} more',
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Icon(
                  _showAll ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _IngredientChip extends StatelessWidget {
  final String name;
  final double confidence;
  final bool isHighConf;

  const _IngredientChip({
    required this.name,
    required this.confidence,
    required this.isHighConf,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isHighConf
            ? theme.colorScheme.primary.withOpacity(0.12)
            : Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isHighConf
              ? theme.colorScheme.primary.withOpacity(0.3)
              : Colors.white12,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            style: TextStyle(
              color: isHighConf ? Colors.white : Colors.white60,
              fontSize: 12,
              fontWeight: isHighConf ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
          if (isHighConf) ...[
            const SizedBox(width: 4),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Audio Player Widget ────────────────────────────────────────
// Uses just_audio for real playback. Add to pubspec.yaml:
//   just_audio: ^0.9.40
//
// Android: add to android/app/src/main/AndroidManifest.xml inside <application>:
//   <uses-permission android:name="android.permission.INTERNET"/>
//
// iOS: add to ios/Runner/Info.plist:
//   <key>NSAppTransportSecurity</key>
//   <dict><key>NSAllowsArbitraryLoads</key><true/></dict>

class AudioPlayerWidget extends StatefulWidget {
  /// Relative or absolute URL to the .mp3 file.
  /// Pass null to show a "no audio" placeholder (e.g. non-first recipes).
  final String? audioUrl;
  final String recipeTitle;

  const AudioPlayerWidget({
    super.key,
    required this.audioUrl,
    required this.recipeTitle,
  });

  @override
  State<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<AudioPlayerWidget> {
  late final AudioPlayer _player;
  bool _isLoading = false;
  bool _hasError = false;

  String get _fullUrl {
    final url = widget.audioUrl ?? '';
    if (url.startsWith('http')) return url;
    return 'http://10.0.2.2:8000$url';
  }

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    if (widget.audioUrl != null) _initAudio();
  }

  Future<void> _initAudio() async {
    if (!mounted) return;
    setState(() { _isLoading = true; _hasError = false; });
    try {
      await _player.setUrl(_fullUrl);
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1a3a2a), Color(0xFF0f1a0e)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.greenAccent.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // ── Mic icon ──────────────────────────────────────
              Container(
                width: 44, height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: theme.colorScheme.primary.withOpacity(0.4)),
                ),
                child: Icon(Icons.record_voice_over_rounded,
                    color: theme.colorScheme.primary, size: 22),
              ),
              const SizedBox(width: 12),

              // ── Labels ────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.audioUrl != null
                          ? 'Audio Narration'
                          : 'No Audio',
                      style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.audioUrl != null
                          ? (_hasError
                              ? '⚠️ Could not load — tap ↺ to retry'
                              : widget.recipeTitle)
                          : 'Audio is generated for recipe 1 only',
                      style: TextStyle(
                          color: _hasError
                              ? Colors.orangeAccent
                              : Colors.white38,
                          fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // ── Play / Pause / Retry button ───────────────────
              if (widget.audioUrl == null)
                // No audio available — show disabled circle
                Container(
                  width: 48, height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.music_off_rounded,
                      color: Colors.white24, size: 22),
                )
              else
                StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (_, snap) {
                    final ps = snap.data;
                    final playing = ps?.playing ?? false;
                    final proc = ps?.processingState;
                    final loading = _isLoading ||
                        proc == ProcessingState.loading ||
                        proc == ProcessingState.buffering;

                    return GestureDetector(
                      onTap: _hasError
                          ? _initAudio
                          : (playing ? _player.pause : _player.play),
                      child: Container(
                        width: 48, height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _hasError
                              ? Colors.orange
                              : theme.colorScheme.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: theme.colorScheme.primary
                                  .withOpacity(0.4),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: loading
                            ? const SizedBox(
                                width: 22, height: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white),
                              )
                            : Icon(
                                _hasError
                                    ? Icons.refresh_rounded
                                    : playing
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 26),
                      ),
                    );
                  },
                ),
            ],
          ),

          // ── Seek bar (only when audio available) ─────────────
          if (widget.audioUrl != null) ...[
            const SizedBox(height: 8),
            StreamBuilder<Duration?>(
              stream: _player.durationStream,
              builder: (_, durSnap) {
                final total = durSnap.data ?? Duration.zero;
                return StreamBuilder<Duration>(
                  stream: _player.positionStream,
                  builder: (_, posSnap) {
                    final pos = posSnap.data ?? Duration.zero;
                    final progress = total.inMilliseconds > 0
                        ? (pos.inMilliseconds / total.inMilliseconds)
                            .clamp(0.0, 1.0)
                        : 0.0;

                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6),
                            overlayShape:
                                const RoundSliderOverlayShape(
                                    overlayRadius: 12),
                            trackHeight: 3,
                            activeTrackColor:
                                theme.colorScheme.primary,
                            inactiveTrackColor: Colors.white12,
                            thumbColor: theme.colorScheme.primary,
                          ),
                          child: Slider(
                            value: progress,
                            onChanged: total.inMilliseconds > 0
                                ? (v) => _player.seek(Duration(
                                    milliseconds: (v *
                                            total.inMilliseconds)
                                        .round()))
                                : null,
                          ),
                        ),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_fmt(pos),
                                  style: const TextStyle(
                                      color: Colors.white30,
                                      fontSize: 10)),
                              Text(_fmt(total),
                                  style: const TextStyle(
                                      color: Colors.white30,
                                      fontSize: 10)),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Zero Waste Badge ──────────────────────────────────────────
class ZeroWasteBadge extends StatelessWidget {
  final double score;
  const ZeroWasteBadge({super.key, required this.score});

  @override
  Widget build(BuildContext context) {
    final pct = (score * 100).round();
    final color = score > 0.7
        ? Colors.greenAccent
        : score > 0.4
            ? Colors.orangeAccent
            : Colors.redAccent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('♻️', style: const TextStyle(fontSize: 12)),
          const SizedBox(width: 4),
          Text(
            '$pct% zero-waste',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}