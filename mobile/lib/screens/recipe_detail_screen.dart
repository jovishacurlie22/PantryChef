// PantryChef - Recipe Detail Screen
import 'package:flutter/material.dart';
import '../models/models.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;
  const RecipeDetailScreen({super.key, required this.recipe});

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _completedSteps = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Recipe get recipe => widget.recipe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            expandedHeight: 120,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 60, bottom: 16),
              title: Text(
                recipe.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: 'Clash Display',
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary.withOpacity(0.4),
                      theme.scaffoldBackgroundColor,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: TabBar(
                controller: _tabController,
                indicatorColor: theme.colorScheme.primary,
                labelColor: theme.colorScheme.primary,
                unselectedLabelColor: Colors.white38,
                tabs: const [
                  Tab(text: 'Overview'),
                  Tab(text: 'Ingredients'),
                  Tab(text: 'Steps'),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildOverviewTab(theme),
            _buildIngredientsTab(theme),
            _buildStepsTab(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Description
        Text(recipe.description,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.5, color: Colors.white70)),
        const SizedBox(height: 24),

        // Quick Stats Grid
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 2.2,
          children: [
            _StatCard(label: 'Total Time', value: recipe.timeDisplay, emoji: '⏱️'),
            _StatCard(label: 'Prep Time', value: '${recipe.prepTimeMinutes} min', emoji: '🔪'),
            _StatCard(label: 'Cook Time', value: '${recipe.cookTimeMinutes} min', emoji: '🔥'),
            _StatCard(label: 'Servings', value: '${recipe.servings}', emoji: '👥'),
          ],
        ),
        const SizedBox(height: 24),

        // Nutrition
        if (recipe.nutrition != null) ...[
          Text('Nutrition (per serving)',
              style: theme.textTheme.titleMedium?.copyWith(fontFamily: 'Clash Display', color: Colors.white)),
          const SizedBox(height: 12),
          _buildNutritionBar(theme),
          const SizedBox(height: 24),
        ],

        // Zero Waste Tips
        if (recipe.zeroWasteTips.isNotEmpty) ...[
          Text('♻️ Zero-Waste Tips',
              style: theme.textTheme.titleMedium?.copyWith(fontFamily: 'Clash Display', color: Colors.white)),
          const SizedBox(height: 12),
          ...recipe.zeroWasteTips.map((tip) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 3),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.greenAccent.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.recycling_rounded, size: 12, color: Colors.greenAccent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(tip,
                          style: theme.textTheme.bodyMedium?.copyWith(height: 1.4, color: Colors.white60)),
                    ),
                  ],
                ),
              )),
        ],
      ],
    );
  }

  Widget _buildNutritionBar(ThemeData theme) {
    final n = recipe.nutrition!;
    final total = (n.carbsG ?? 0) + (n.proteinG ?? 0) + (n.fatG ?? 0);
    if (total == 0) return const SizedBox();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          if (n.calories != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${n.calories}', style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 4),
                  Text('kcal', style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          _NutrientRow(label: 'Carbs', value: n.carbsG ?? 0, total: total, color: Colors.blueAccent),
          const SizedBox(height: 8),
          _NutrientRow(label: 'Protein', value: n.proteinG ?? 0, total: total, color: Colors.orangeAccent),
          const SizedBox(height: 8),
          _NutrientRow(label: 'Fat', value: n.fatG ?? 0, total: total, color: Colors.purpleAccent),
          if (n.fiberG != null) ...[
            const SizedBox(height: 8),
            _NutrientRow(label: 'Fiber', value: n.fiberG!, total: total, color: Colors.greenAccent),
          ],
        ],
      ),
    );
  }

  Widget _buildIngredientsTab(ThemeData theme) {
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: recipe.ingredients.length + 1,
      separatorBuilder: (_, __) => Divider(color: Colors.white10, height: 1),
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Text('${recipe.ingredients.length} ingredients',
                    style: theme.textTheme.bodyMedium),
                const Spacer(),
                if (recipe.missingIngredients.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orangeAccent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${recipe.missingIngredients.length} to buy',
                      style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
                    ),
                  ),
              ],
            ),
          );
        }
        final ing = recipe.ingredients[i - 1];
        final isMissing = recipe.missingIngredients.contains(ing.name.toLowerCase());
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isMissing
                      ? Colors.orangeAccent.withOpacity(0.1)
                      : theme.colorScheme.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isMissing ? Icons.shopping_cart_outlined : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: isMissing ? Colors.orangeAccent : theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ing.name,
                      style: TextStyle(
                        color: isMissing ? Colors.orangeAccent : Colors.white,
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    if (isMissing)
                      Text('Need to buy', style: TextStyle(color: Colors.orangeAccent.withOpacity(0.7), fontSize: 11)),
                  ],
                ),
              ),
              Text(
                ing.displayString.split(' ').first,
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              if (ing.unit != null)
                Text(' ${ing.unit}', style: TextStyle(color: Colors.white38, fontSize: 13)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStepsTab(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Progress
        Row(
          children: [
            Text('$_completedSteps / ${recipe.instructions.length} steps',
                style: theme.textTheme.bodyMedium),
            const Spacer(),
            if (_completedSteps > 0)
              TextButton(
                onPressed: () => setState(() => _completedSteps = 0),
                child: Text('Reset', style: TextStyle(color: Colors.white38, fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: recipe.instructions.isEmpty
                ? 0
                : _completedSteps / recipe.instructions.length,
            backgroundColor: Colors.white10,
            valueColor: AlwaysStoppedAnimation(theme.colorScheme.primary),
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 20),

        ...recipe.instructions.asMap().entries.map((e) {
          final i = e.key;
          final step = e.value;
          final isCompleted = i < _completedSteps;
          final isCurrent = i == _completedSteps;

          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: GestureDetector(
              onTap: () => setState(() {
                if (isCompleted) {
                  _completedSteps = i;
                } else if (isCurrent) {
                  _completedSteps = i + 1;
                }
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isCompleted
                      ? theme.colorScheme.primary.withOpacity(0.08)
                      : isCurrent
                          ? theme.cardColor
                          : Colors.white.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isCurrent
                        ? theme.colorScheme.primary.withOpacity(0.5)
                        : isCompleted
                            ? theme.colorScheme.primary.withOpacity(0.2)
                            : Colors.white10,
                    width: isCurrent ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isCompleted
                            ? theme.colorScheme.primary
                            : isCurrent
                                ? theme.colorScheme.primary.withOpacity(0.2)
                                : Colors.white10,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: isCompleted
                            ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                            : Text(
                                '${step.stepNumber}',
                                style: TextStyle(
                                  color: isCurrent ? theme.colorScheme.primary : Colors.white38,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            step.instruction,
                            style: TextStyle(
                              color: isCompleted ? Colors.white38 : Colors.white,
                              height: 1.4,
                              decoration: isCompleted ? TextDecoration.lineThrough : null,
                              decorationColor: Colors.white38,
                            ),
                          ),
                          if (step.durationMinutes != null) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Icons.timer_outlined,
                                    size: 12,
                                    color: isCurrent
                                        ? theme.colorScheme.secondary
                                        : Colors.white24),
                                const SizedBox(width: 4),
                                Text(
                                  '~${step.durationMinutes} min',
                                  style: TextStyle(
                                    color: isCurrent ? theme.colorScheme.secondary : Colors.white24,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (step.tips != null) ...[
                            const SizedBox(height: 6),
                            Text('💡 ${step.tips}',
                                style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        if (_completedSteps == recipe.instructions.length)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary.withOpacity(0.2),
                  theme.colorScheme.secondary.withOpacity(0.1),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.colorScheme.primary.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                const Text('🎉', style: TextStyle(fontSize: 40)),
                const SizedBox(height: 8),
                Text('Dish Complete!',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFamily: 'Clash Display',
                      color: Colors.white,
                    )),
                Text('Enjoy your zero-waste meal!',
                    style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value, emoji;
  const _StatCard({required this.label, required this.value, required this.emoji});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(value,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NutrientRow extends StatelessWidget {
  final String label;
  final double value, total;
  final Color color;
  const _NutrientRow({required this.label, required this.value, required this.total, required this.color});

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? value / total : 0.0;
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: pct,
              backgroundColor: Colors.white10,
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 8,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 45,
          child: Text(
            '${value.round()}g',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
