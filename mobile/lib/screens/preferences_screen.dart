// PantryChef - Preferences Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/providers.dart';

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key});

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  final _dislikedController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(preferencesProvider);
    _dislikedController.text = prefs.dislikedIngredients.join(', ');
  }

  @override
  void dispose() {
    _dislikedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final notifier = ref.read(preferencesProvider.notifier);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Preferences'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Done',
                style: TextStyle(
                    color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          _buildSection(
            theme,
            title: '🥗 Dietary Preferences',
            child: _buildDietaryOptions(prefs, notifier, theme),
          ),
          const SizedBox(height: 20),
          _buildSection(
            theme,
            title: '⏱️ Cooking Time',
            child: _buildTimeOptions(prefs, notifier, theme),
          ),
          const SizedBox(height: 20),
          _buildSection(
            theme,
            title: '👥 Servings',
            child: _buildServingsSlider(prefs, notifier, theme),
          ),
          const SizedBox(height: 20),
          _buildSection(
            theme,
            title: '👨‍🍳 Skill Level',
            child: _buildSkillLevel(prefs, notifier, theme),
          ),
          const SizedBox(height: 20),
          _buildSection(
            theme,
            title: '🚫 Disliked Ingredients',
            child: _buildDislikedIngredients(notifier, theme),
          ),
          const SizedBox(height: 32),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reset to Defaults'),
            onPressed: () {
              notifier.updateDietary(['none']);
              notifier.updateCookingTime('any');
              notifier.updateServings(2);
              notifier.updateSkillLevel('intermediate');
              notifier.updateDisliked([]);
              _dislikedController.clear();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.withOpacity(0.7),
              side: BorderSide(color: Colors.red.withOpacity(0.3)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSection(ThemeData theme, {required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'Clash Display',
                color: Colors.white,
                fontWeight: FontWeight.w600,
              )),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildDietaryOptions(prefs, notifier, ThemeData theme) {
    final options = [
      ('none', '🍽️', 'No restriction'),
      ('vegetarian', '🥦', 'Vegetarian'),
      ('vegan', '🌱', 'Vegan'),
      ('gluten_free', '🌾', 'Gluten-Free'),
      ('dairy_free', '🥛', 'Dairy-Free'),
      ('low_carb', '🥩', 'Low-Carb'),
      ('keto', '🥑', 'Keto'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        final selected = prefs.dietary.contains(opt.$1);
        return GestureDetector(
          onTap: () {
            List<String> current = List.from(prefs.dietary);
            if (opt.$1 == 'none') {
              notifier.updateDietary(['none']);
              return;
            }
            if (selected) {
              current.remove(opt.$1);
              if (current.isEmpty) current = ['none'];
            } else {
              current.remove('none');
              current.add(opt.$1);
            }
            notifier.updateDietary(current);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? theme.colorScheme.primary.withOpacity(0.2)
                  : Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : Colors.white12,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(opt.$2, style: const TextStyle(fontSize: 14)),
                const SizedBox(width: 6),
                Text(
                  opt.$3,
                  style: TextStyle(
                    color: selected ? theme.colorScheme.primary : Colors.white60,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTimeOptions(prefs, notifier, ThemeData theme) {
    final options = [
      ('any', 'Any time'),
      ('under_15', '< 15 min'),
      ('under_30', '< 30 min'),
      ('under_45', '< 45 min'),
      ('under_60', '< 1 hour'),
    ];

    return Row(
      children: options.map((opt) {
        final selected = prefs.cookingTime == opt.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => notifier.updateCookingTime(opt.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? theme.colorScheme.primary.withOpacity(0.2)
                    : Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? theme.colorScheme.primary : Colors.white12,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Text(
                opt.$2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? theme.colorScheme.primary : Colors.white38,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildServingsSlider(prefs, notifier, ThemeData theme) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('People', style: theme.textTheme.bodyMedium),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${prefs.servings}',
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        Slider(
          value: prefs.servings.toDouble(),
          min: 1,
          max: 8,
          divisions: 7,
          activeColor: theme.colorScheme.primary,
          inactiveColor: Colors.white12,
          onChanged: (val) => notifier.updateServings(val.round()),
        ),
      ],
    );
  }

  Widget _buildSkillLevel(prefs, notifier, ThemeData theme) {
    final levels = [
      ('beginner', '🌱', 'Beginner'),
      ('intermediate', '🔥', 'Intermediate'),
      ('advanced', '⭐', 'Advanced'),
    ];
    return Row(
      children: levels.map((l) {
        final selected = prefs.skillLevel == l.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => notifier.updateSkillLevel(l.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: selected
                    ? theme.colorScheme.primary.withOpacity(0.2)
                    : Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? theme.colorScheme.primary : Colors.white12,
                ),
              ),
              child: Column(
                children: [
                  Text(l.$2, style: const TextStyle(fontSize: 20)),
                  const SizedBox(height: 4),
                  Text(l.$3,
                      style: TextStyle(
                        color: selected ? theme.colorScheme.primary : Colors.white38,
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                      )),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDislikedIngredients(notifier, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Comma-separated (e.g. mushrooms, celery)',
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12)),
        const SizedBox(height: 8),
        TextField(
          controller: _dislikedController,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'e.g. mushrooms, celery, olives',
            hintStyle: const TextStyle(color: Colors.white24),
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.white12),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.white12),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.colorScheme.primary),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          onChanged: (val) {
            final items = val.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
            notifier.updateDisliked(items);
          },
        ),
      ],
    );
  }
}
