// PantryChef - Server Settings Screen
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_service.dart';
import '../services/providers.dart';

class ServerSettingsScreen extends ConsumerStatefulWidget {
  const ServerSettingsScreen({super.key});

  @override
  ConsumerState<ServerSettingsScreen> createState() =>
      _ServerSettingsScreenState();
}

class _ServerSettingsScreenState
    extends ConsumerState<ServerSettingsScreen> {
  late TextEditingController _ctrl;
  HealthResult? _lastResult;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: ApiService.serverUrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final raw = _ctrl.text.trim();
    if (raw.isEmpty) return;
    await ApiService.saveUrl(raw);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Server URL saved'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _testConnection() async {
    await _save();
    setState(() { _checking = true; _lastResult = null; });
    final result = await ref.read(apiServiceProvider).checkHealth();
    if (mounted) setState(() { _checking = false; _lastResult = result; });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Server Settings'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: _save,
            child: Text('Save',
                style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [

          // ── Explanation ───────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: theme.colorScheme.primary.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ℹ️  How to find the right address',
                    style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13)),
                const SizedBox(height: 10),
                _Hint(
                  label: 'Android emulator',
                  value: 'http://10.0.2.2:8000',
                  onTap: () => _ctrl.text = 'http://10.0.2.2:8000',
                ),
                const SizedBox(height: 6),
                _Hint(
                  label: 'iOS simulator',
                  value: 'http://localhost:8000',
                  onTap: () => _ctrl.text = 'http://localhost:8000',
                ),
                const SizedBox(height: 6),
                _Hint(
                  label: 'Physical device (WiFi)',
                  value: 'http://192.168.x.x:8000',
                  onTap: null,
                ),
                const SizedBox(height: 10),
                const Text(
                  'For a physical device: run  ipconfig  (Windows) or  '
                  'ifconfig  (Mac/Linux) on the computer running the '
                  'backend. Use its WiFi IP address. '
                  'Both devices must be on the same network.',
                  style: TextStyle(color: Colors.white54, fontSize: 12,
                      height: 1.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ── URL input ─────────────────────────────────────────
          Text('Backend URL',
              style: TextStyle(
                  color: Colors.white60,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8)),
          const SizedBox(height: 8),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.url,
            autocorrect: false,
            style: const TextStyle(color: Colors.white, fontSize: 15),
            decoration: InputDecoration(
              hintText: 'http://10.0.2.2:8000',
              hintStyle: const TextStyle(color: Colors.white24),
              prefixIcon: const Icon(Icons.dns_rounded,
                  color: Colors.white38, size: 20),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear_rounded,
                    color: Colors.white24, size: 18),
                onPressed: () => _ctrl.clear(),
              ),
              filled: true,
              fillColor: Colors.white.withOpacity(0.06),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: Colors.white12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: theme.colorScheme.primary),
              ),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 14),
            ),
            onSubmitted: (_) => _testConnection(),
          ),

          const SizedBox(height: 16),

          // ── Test button ───────────────────────────────────────
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              icon: _checking
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.wifi_find_rounded, size: 20),
              label:
                  Text(_checking ? 'Testing...' : 'Test Connection'),
              onPressed: _checking ? null : _testConnection,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),

          // ── Health result ─────────────────────────────────────
          if (_lastResult != null) ...[
            const SizedBox(height: 16),
            _HealthCard(result: _lastResult!),
          ],

          const SizedBox(height: 32),

          // ── Quick-pick preset buttons ─────────────────────────
          Text('Quick presets',
              style: TextStyle(
                  color: Colors.white38,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Preset(
                label: 'Android emulator',
                url: 'http://10.0.2.2:8000',
                onTap: (url) {
                  _ctrl.text = url;
                  _testConnection();
                },
              ),
              _Preset(
                label: 'iOS simulator',
                url: 'http://localhost:8000',
                onTap: (url) {
                  _ctrl.text = url;
                  _testConnection();
                },
              ),
              _Preset(
                label: 'Local network',
                url: 'http://192.168.',
                onTap: (url) {
                  _ctrl.text = url;
                  _ctrl.selection = TextSelection.fromPosition(
                      TextPosition(offset: url.length));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String label, value;
  final VoidCallback? onTap;
  const _Hint(
      {required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Row(
        children: [
          Text('$label: ',
              style: const TextStyle(
                  color: Colors.white54, fontSize: 12)),
          Text(value,
              style: TextStyle(
                  color: onTap != null
                      ? theme.colorScheme.primary
                      : Colors.white38,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  decoration: onTap != null
                      ? TextDecoration.underline
                      : null,
                  decorationColor: theme.colorScheme.primary)),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.touch_app_rounded,
                size: 13,
                color: theme.colorScheme.primary.withOpacity(0.6)),
          ],
        ],
      ),
    );
  }
}

class _HealthCard extends StatelessWidget {
  final HealthResult result;
  const _HealthCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final color = result.ok ? Colors.greenAccent : Colors.redAccent;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            result.ok
                ? Icons.check_circle_rounded
                : Icons.error_outline_rounded,
            color: color,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.ok
                      ? '✅ Connected to PantryChef v${result.version}'
                      : '❌ Connection failed',
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 13),
                ),
                if (!result.ok && result.error != null) ...[
                  const SizedBox(height: 6),
                  Text(result.error!,
                      style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                          height: 1.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Preset extends StatelessWidget {
  final String label, url;
  final void Function(String) onTap;
  const _Preset(
      {required this.label, required this.url, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => onTap(url),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Text(label,
            style: const TextStyle(
                color: Colors.white60, fontSize: 12)),
      ),
    );
  }
}