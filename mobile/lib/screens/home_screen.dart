// PantryChef - Home Screen
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../services/providers.dart';
import '../widgets/gradient_button.dart';
import '../widgets/zero_waste_badge.dart';
import 'results_screen.dart';
import 'preferences_screen.dart';
import 'server_settings_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  final _picker = ImagePicker();
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (picked != null && mounted) {
        ref.read(analysisProvider.notifier).setImage(File(picked.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not access camera/gallery: $e')),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ImageSourceSheet(onSelect: _pickImage),
    );
  }

  @override
  Widget build(BuildContext context) {
    final analysisState = ref.watch(analysisProvider);
    final theme = Theme.of(context);

    // Navigate to results when ready
    ref.listen(analysisProvider, (prev, next) {
      if (next.status == AnalysisStatus.success && next.result != null) {
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (_, anim, __) => const ResultsScreen(),
            transitionsBuilder: (_, anim, __, child) => SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1.0, 0.0),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
              child: child,
            ),
          ),
        );
      }
    });

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _buildAppBar(theme),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 8),
                _buildHeroSection(theme),
                const SizedBox(height: 32),
                _buildImageUploadSection(analysisState, theme),
                const SizedBox(height: 24),
                _buildActionButtons(analysisState, theme),
                const SizedBox(height: 16),
                _buildPreferencesButton(theme),
                const SizedBox(height: 32),
                _buildHowItWorks(theme),
                const SizedBox(height: 32),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(ThemeData theme) {
    return SliverAppBar(
      expandedHeight: 0,
      pinned: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('🍳', style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 10),
          Text('PantryChef',
              style: theme.textTheme.titleLarge?.copyWith(
                fontFamily: 'Clash Display',
                fontWeight: FontWeight.w700,
              )),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.wifi_rounded),
          tooltip: 'Server Settings',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ServerSettingsScreen()),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.tune_rounded),
          tooltip: 'Preferences',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PreferencesScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: theme.colorScheme.secondary.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.secondary.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.eco_rounded, size: 14, color: theme.colorScheme.secondary),
              const SizedBox(width: 6),
              Text(
                'Zero-Waste Cooking AI',
                style: TextStyle(
                  color: theme.colorScheme.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Cook Smart\nWaste Nothing',
          style: theme.textTheme.displaySmall?.copyWith(
            fontFamily: 'Clash Display',
            fontWeight: FontWeight.w700,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Snap your fridge or pantry — get personalized recipes with zero waste in seconds.',
          style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
        ),
      ],
    );
  }

  Widget _buildImageUploadSection(AnalysisState state, ThemeData theme) {
    return GestureDetector(
      onTap: state.isLoading ? null : _showImageSourceDialog,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 260,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: state.selectedImage != null
                ? theme.colorScheme.primary
                : theme.colorScheme.primary.withOpacity(0.3),
            width: state.selectedImage != null ? 2 : 1.5,
          ),
          color: theme.cardColor,
        ),
        clipBehavior: Clip.antiAlias,
        child: state.isLoading
            ? _buildLoadingState(state, theme)
            : state.selectedImage != null
                ? _buildImagePreview(state.selectedImage!, theme)
                : _buildEmptyState(theme),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (_, child) => Transform.scale(
            scale: _pulseAnimation.value,
            child: child,
          ),
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primary.withOpacity(0.1),
              border: Border.all(
                color: theme.colorScheme.primary.withOpacity(0.4),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.camera_alt_rounded,
              size: 36,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Tap to add a photo',
          style: theme.textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Camera · Gallery · Or drag & drop',
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildImagePreview(File image, ThemeData theme) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(image, fit: BoxFit.cover),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withOpacity(0.5)],
            ),
          ),
        ),
        Positioned(
          bottom: 16,
          left: 16,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 16),
                    const SizedBox(width: 6),
                    const Text('Ready to analyze', style: TextStyle(color: Colors.white, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: GestureDetector(
            onTap: _showImageSourceDialog,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState(AnalysisState state, ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 56,
          height: 56,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          state.loadingStep ?? '🧠 Processing...',
          style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'This may take 10–30 seconds',
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildActionButtons(AnalysisState state, ThemeData theme) {
    if (state.hasError) {
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.red.withOpacity(0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: Colors.redAccent, size: 20),
                    const SizedBox(width: 8),
                    const Text('Connection Error',
                        style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.w700,
                            fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  state.errorMessage ?? 'An error occurred',
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12, height: 1.5),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.wifi_rounded, size: 16),
                        label: const Text('Fix Server Address'),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ServerSettingsScreen()),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.orangeAccent,
                          side: BorderSide(
                              color: Colors.orangeAccent.withOpacity(0.4)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          padding:
                              const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Retry'),
                        onPressed: () =>
                            ref.read(analysisProvider.notifier).analyze(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white54,
                          side: BorderSide(color: Colors.white12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          padding:
                              const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    return GradientButton(
      label: state.isLoading
          ? 'Analyzing...'
          : state.selectedImage == null
              ? 'Add a Photo First'
              : '🔍 Find Recipes',
      icon: state.isLoading ? null : Icons.search_rounded,
      isLoading: state.isLoading,
      onPressed: state.isLoading || state.selectedImage == null
          ? null
          : () => ref.read(analysisProvider.notifier).analyze(),
    );
  }

  Widget _buildPreferencesButton(ThemeData theme) {
    final prefs = ref.watch(preferencesProvider);
    final hasPrefs = prefs.dietary.first != 'none' || prefs.cookingTime != 'any';

    return OutlinedButton.icon(
      icon: Icon(Icons.tune_rounded, size: 18,
          color: hasPrefs ? theme.colorScheme.primary : Colors.white54),
      label: Text(
        hasPrefs ? 'Preferences Set ✓' : 'Set Dietary Preferences',
        style: TextStyle(
          color: hasPrefs ? theme.colorScheme.primary : Colors.white54,
          fontWeight: FontWeight.w500,
        ),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        side: BorderSide(
          color: hasPrefs
              ? theme.colorScheme.primary.withOpacity(0.5)
              : Colors.white24,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PreferencesScreen()),
      ),
    );
  }

  Widget _buildHowItWorks(ThemeData theme) {
    final steps = [
      ('📸', 'Snap', 'Photo of your fridge or pantry'),
      ('🧠', 'Detect', 'AI identifies all ingredients'),
      ('🍳', 'Generate', 'Recipes tailored to you'),
      ('♻️', 'Zero Waste', 'Use what you already have'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('How it works', style: theme.textTheme.titleMedium?.copyWith(fontFamily: 'Clash Display')),
        const SizedBox(height: 16),
        Row(
          children: steps.asMap().entries.map((e) {
            final i = e.key;
            final step = e.value;
            return Expanded(
              child: Row(
                children: [
                  _HowItWorksStep(emoji: step.$1, label: step.$2, subtitle: step.$3),
                  if (i < steps.length - 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Icon(Icons.arrow_forward_ios_rounded,
                          size: 10, color: Colors.white24),
                    ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _HowItWorksStep extends StatelessWidget {
  final String emoji, label, subtitle;
  const _HowItWorksStep({required this.emoji, required this.label, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center),
          Text(subtitle,
              style: const TextStyle(color: Colors.white38, fontSize: 9),
              textAlign: TextAlign.center,
              maxLines: 2),
        ],
      ),
    );
  }
}

class _ImageSourceSheet extends StatelessWidget {
  final Function(ImageSource) onSelect;
  const _ImageSourceSheet({required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2A1A),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Choose Image Source',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontFamily: 'Clash Display',
                    fontWeight: FontWeight.w600,
                  )),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _SourceOption(
                  icon: Icons.camera_alt_rounded,
                  label: 'Camera',
                  onTap: () {
                    Navigator.pop(context);
                    onSelect(ImageSource.camera);
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _SourceOption(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  onTap: () {
                    Navigator.pop(context);
                    onSelect(ImageSource.gallery);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _SourceOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SourceOption({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.colorScheme.primary.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}