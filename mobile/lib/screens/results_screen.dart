// PantryChef - Results Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/providers.dart';
import '../models/models.dart';
import '../widgets/widgets.dart';
import 'recipe_detail_screen.dart';

class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(analysisProvider);
    final result = state.result;
    if (result == null) return const SizedBox();

    final theme = Theme.of(context);
    final selectedIdx = ref.watch(selectedRecipeIndexProvider);
    final selectedRecipe =
        result.recipes.isNotEmpty ? result.recipes[selectedIdx] : null;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(context, theme, result),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([

                // ── Zero-Waste Score ──────────────────────────────
                _ZeroWasteCard(score: result.zeroWasteScore),
                const SizedBox(height: 18),

                // ── Detected Ingredients ─────────────────────────
                _SectionHeader(
                  emoji: '🧺',
                  title: 'Detected Ingredients',
                  badge: '${result.detectedIngredients.ingredients.length} found',
                ),
                const SizedBox(height: 10),
                _IngredientChipsRow(detection: result.detectedIngredients),
                const SizedBox(height: 22),

                // ── Recipe Tabs ───────────────────────────────────
                _SectionHeader(
                  emoji: '🍳',
                  title: '${result.recipes.length} Recipes Found',
                ),
                const SizedBox(height: 12),
                _RecipeTabBar(
                  recipes: result.recipes,
                  selectedIdx: selectedIdx,
                  onSelect: (i) =>
                      ref.read(selectedRecipeIndexProvider.notifier).state = i,
                ),
                const SizedBox(height: 16),

                // ── Audio Player (per selected recipe) ───────────
                // ValueKey forces the widget to rebuild + reload audio
                // each time the selected recipe tab changes.
                if (selectedRecipe != null)
                  AudioPlayerWidget(
                    key: ValueKey('audio_$selectedIdx'),
                    audioUrl: selectedIdx == 0 ? result.audioUrl : null,
                    recipeTitle: selectedRecipe.title,
                  ),
                const SizedBox(height: 16),

                // ── Recipe Card ───────────────────────────────────
                if (selectedRecipe != null)
                  _RecipeCard(recipe: selectedRecipe),

              ]),
            ),
          ),
        ],
      ),
    );
  }

  SliverAppBar _buildAppBar(
      BuildContext context, ThemeData theme, PantryAnalysisResponse result) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text('Your Recipes',
          style: theme.textTheme.titleLarge
              ?.copyWith(fontFamily: 'Clash Display')),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 14),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text('${result.processingTimeMs}ms',
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ),
      ],
    );
  }
}

// ── Zero Waste Card ─────────────────────────────────────────────
class _ZeroWasteCard extends StatelessWidget {
  final double score;
  const _ZeroWasteCard({required this.score});

  @override
  Widget build(BuildContext context) {
    final pct = (score * 100).round();
    final color = score > 0.7
        ? Colors.greenAccent
        : score > 0.4
            ? Colors.orangeAccent
            : Colors.redAccent;
    final label = pct > 70
        ? 'Excellent! Using most of your pantry.'
        : pct > 40
            ? 'Good — a few extra items needed.'
            : 'You\'ll need some groceries.';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: score,
                  strokeWidth: 4.5,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
                Text('$pct%',
                    style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('♻️  Zero-Waste Score',
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 13)),
                const SizedBox(height: 3),
                Text(label,
                    style: const TextStyle(
                        color: Colors.white60, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Section Header ──────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String emoji, title;
  final String? badge;
  const _SectionHeader(
      {required this.emoji, required this.title, this.badge});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text('$emoji  $title',
            style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'Clash Display',
                fontWeight: FontWeight.w700,
                color: Colors.white)),
        if (badge != null) ...[
          const Spacer(),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(badge!,
                style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ],
    );
  }
}

// ── Ingredient Chips ────────────────────────────────────────────
class _IngredientChipsRow extends StatefulWidget {
  final IngredientDetectionResult detection;
  const _IngredientChipsRow({required this.detection});

  @override
  State<_IngredientChipsRow> createState() => _IngredientChipsRowState();
}

class _IngredientChipsRowState extends State<_IngredientChipsRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = widget.detection.ingredients;
    final shown = _expanded ? all : all.take(10).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: shown.map((ing) {
            final conf =
                widget.detection.confidenceScores[ing] ?? 0.8;
            final high = conf >= 0.85;
            return Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: high
                    ? theme.colorScheme.primary.withOpacity(0.13)
                    : Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: high
                        ? theme.colorScheme.primary.withOpacity(0.35)
                        : Colors.white12),
              ),
              child: Text(ing,
                  style: TextStyle(
                      color: high ? Colors.white : Colors.white54,
                      fontSize: 12,
                      fontWeight: high
                          ? FontWeight.w500
                          : FontWeight.normal)),
            );
          }).toList(),
        ),
        if (all.length > 10) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Text(
              _expanded ? 'Show less ▲' : '+ ${all.length - 10} more ▼',
              style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Recipe Tab Bar ──────────────────────────────────────────────
class _RecipeTabBar extends StatelessWidget {
  final List<Recipe> recipes;
  final int selectedIdx;
  final ValueChanged<int> onSelect;
  const _RecipeTabBar(
      {required this.recipes,
      required this.selectedIdx,
      required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: recipes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final selected = i == selectedIdx;
          // Show first 2 words of recipe title as tab label
          final label =
              recipes[i].title.split(' ').take(2).join(' ');
          return GestureDetector(
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: selected
                        ? theme.colorScheme.primary
                        : Colors.white12),
              ),
              alignment: Alignment.center,
              child: Text(label,
                  style: TextStyle(
                      color: selected
                          ? Colors.white
                          : Colors.white38,
                      fontSize: 12,
                      fontWeight: selected
                          ? FontWeight.w700
                          : FontWeight.normal)),
            ),
          );
        },
      ),
    );
  }
}

// ── Recipe Card ─────────────────────────────────────────────────
class _RecipeCard extends StatelessWidget {
  final Recipe recipe;
  const _RecipeCard({required this.recipe});

  String _fmtTag(String t) => t
      .replaceAll('_', ' ')
      .split(' ')
      .map((w) =>
          w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
      .join(' ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => RecipeDetailScreen(recipe: recipe))),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── Title ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(recipe.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                            fontFamily: 'Clash Display',
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                            height: 1.25)),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.open_in_new_rounded,
                      size: 15, color: Colors.white30),
                ],
              ),
            ),

            // ── Description ────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: Text(
                recipe.description,
                style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 13,
                    height: 1.45),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            const _Divider(),

            // ── Stats Row ──────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 18, vertical: 13),
              child: Row(
                children: [
                  _StatItem(
                      icon: Icons.timer_outlined,
                      label: recipe.timeDisplay),
                  _Dot(),
                  _StatItem(
                      icon: Icons.people_outline_rounded,
                      label: '${recipe.servings} srv'),
                  _Dot(),
                  _StatItem(
                      icon: Icons.bar_chart_rounded,
                      label: recipe.difficulty),
                  _Dot(),
                  _StatItem(
                      icon: Icons.public_rounded,
                      label: recipe.cuisine),
                ],
              ),
            ),

            const _Divider(),

            // ── Dietary Tags ───────────────────────────────────
            if (recipe.dietaryTags.isNotEmpty) ...[
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: recipe.dietaryTags
                      .map((tag) => _Pill(
                          label: _fmtTag(tag),
                          color: theme.colorScheme.primary))
                      .toList(),
                ),
              ),
            ],

            // ── Missing Ingredients ────────────────────────────
            if (recipe.missingIngredients.isNotEmpty)
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('🛒 ',
                        style: TextStyle(fontSize: 13)),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(fontSize: 12),
                          children: [
                            const TextSpan(
                                text: 'Also need: ',
                                style: TextStyle(
                                    color: Colors.orangeAccent,
                                    fontWeight: FontWeight.w600)),
                            TextSpan(
                                text: recipe.missingIngredients
                                    .take(4)
                                    .join(', '),
                                style: const TextStyle(
                                    color: Colors.white54)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // ── Zero-Waste Tip ─────────────────────────────────
            if (recipe.zeroWasteTips.isNotEmpty)
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('♻️ ',
                        style: TextStyle(fontSize: 13)),
                    Expanded(
                      child: Text(
                        recipe.zeroWasteTips.first,
                        style: TextStyle(
                            color:
                                Colors.greenAccent.withOpacity(0.75),
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            height: 1.4),
                        maxLines: 2,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 14),
            const _Divider(),

            // ── Ingredient Preview Chips ───────────────────────
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(18, 12, 18, 4),
              child: Text('INGREDIENTS',
                  style: TextStyle(
                      color: Colors.white30,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2)),
            ),
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(18, 6, 18, 18),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...recipe.ingredients.take(8).map((ing) {
                    final unit =
                        ing.unit != null ? ' ${ing.unit}' : '';
                    return _Pill(
                      label: '${ing.quantity}$unit ${ing.name}',
                      color: Colors.white,
                      borderColor: Colors.white12,
                      bgColor: Colors.white.withOpacity(0.05),
                      fontSize: 11,
                    );
                  }),
                  if (recipe.ingredients.length > 8)
                    _Pill(
                      label:
                          '+${recipe.ingredients.length - 8} more',
                      color: Colors.white24,
                      borderColor: Colors.white10,
                      bgColor: Colors.transparent,
                      fontSize: 11,
                    ),
                ],
              ),
            ),

            // ── CTA Button ─────────────────────────────────────
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.menu_book_rounded,
                      size: 17),
                  label: const Text('View Full Recipe & Steps'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            RecipeDetailScreen(recipe: recipe)),
                  ),
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Micro helpers ───────────────────────────────────────────────
class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) =>
      const Divider(color: Colors.white10, height: 1, thickness: 1);
}

class _Dot extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 5),
        child: Text('·',
            style: TextStyle(color: Colors.white70, fontSize: 18)),
      );
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  const _StatItem({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white30),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  style: const TextStyle(
                      color: Colors.white60, fontSize: 11),
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      );
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  final Color? borderColor;
  final Color? bgColor;
  final double fontSize;

  const _Pill({
    required this.label,
    required this.color,
    this.borderColor,
    this.bgColor,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor ?? color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: borderColor ?? color.withOpacity(0.3)),
        ),
        child: Text(label,
            style: TextStyle(
                color: color,
                fontSize: fontSize,
                fontWeight: FontWeight.w500)),
      );
}