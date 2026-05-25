import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/check_in_service.dart';
import '../theme/harusi_ui.dart';
import '../utils/csv_guest_parser.dart';

enum _CheckInMode { code, qr }

class CheckInPage extends StatefulWidget {
  final String eventId;
  final String eventName;

  const CheckInPage({
    required this.eventId,
    required this.eventName,
    super.key,
  });

  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage> {
  // ── colours ───────────────────────────────────────────────────────────────
  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _surface = Color(0xFFFFFFFF);
  static const _border = Color(0xFFEDE8E3);
  static const _muted = Color(0xFF9A8C84);

  static const _successFg = Color(0xFF27500A);
  static const _successBg = Color(0xFFEAF3DE);
  static const _warnFg = Color(0xFF633806);
  static const _warnBg = Color(0xFFFAEEDA);
  static const _failFg = Color(0xFF791F1F);
  static const _failBg = Color(0xFFFCEBEB);

  // ── services / controllers ────────────────────────────────────────────────
  final _service = CheckInService();
  final _codeCtrl = TextEditingController();
  final _codeFocus = FocusNode();

  // ── state ─────────────────────────────────────────────────────────────────
  _CheckInMode _mode = _CheckInMode.code;
  bool _submitting = false;
  CheckInStats? _stats;
  CheckInResult? _lastResult;
  final List<CheckInResult> _recent = [];

  MobileScannerController? _scanner;
  String? _lastScanRaw;
  DateTime? _lastScanAt;

  // ── lifecycle ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _refreshStats();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _codeFocus.dispose();
    _scanner?.dispose();
    super.dispose();
  }

  // ── logic (untouched) ─────────────────────────────────────────────────────
  Future<void> _refreshStats() async {
    try {
      final stats = await _service.loadStats(widget.eventId);
      if (mounted) setState(() => _stats = stats);
    } catch (_) {}
  }

  void _setMode(_CheckInMode mode) {
    if (_mode == mode) return;
    setState(() {
      _mode = mode;
      _lastResult = null;
    });
    if (mode == _CheckInMode.qr) {
      _scanner ??= MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
      );
    }
  }

  Future<void> _submitCode() async {
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) {
      harusiSnackBar(context, 'Andika kodi ya mgeni.');
      return;
    }
    await _performCheckIn(code);
    if (mounted) {
      _codeCtrl.clear();
      _codeFocus.requestFocus();
    }
  }

  Future<void> _onQrDetected(BarcodeCapture capture) async {
    if (_submitting || _mode != _CheckInMode.qr) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .map((s) => s.trim())
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    if (raw.isEmpty) return;
    final now = DateTime.now();
    if (_lastScanRaw == raw &&
        _lastScanAt != null &&
        now.difference(_lastScanAt!) < const Duration(seconds: 3)) {
      return;
    }
    _lastScanRaw = raw;
    _lastScanAt = now;
    await _performCheckIn(raw);
  }

  Future<void> _performCheckIn(String input) async {
    setState(() {
      _submitting = true;
      _lastResult = null;
    });
    final result = await _service.checkIn(eventId: widget.eventId, input: input);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _lastResult = result;
      if (result.status == CheckInStatus.success ||
          result.status == CheckInStatus.alreadyCheckedIn) {
        _recent.insert(0, result);
        if (_recent.length > 8) _recent.removeLast();
      }
    });
    await _refreshStats();
  }

  // ── status helpers ────────────────────────────────────────────────────────
  ({Color fg, Color bg, IconData icon}) _statusStyle(CheckInStatus status) {
    return switch (status) {
      CheckInStatus.success => (fg: _successFg, bg: _successBg, icon: Icons.check_circle_outline_rounded),
      CheckInStatus.alreadyCheckedIn => (fg: _warnFg, bg: _warnBg, icon: Icons.info_outline_rounded),
      _ => (fg: _failFg, bg: _failBg, icon: Icons.error_outline_rounded),
    };
  }

  // ── build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    _buildStatsRow(),
                    const SizedBox(height: 16),
                    _buildModeToggle(),
                    const SizedBox(height: 16),
                    if (_mode == _CheckInMode.code) _buildCodePanel() else _buildQrPanel(),
                    if (_lastResult != null) ...[
                      const SizedBox(height: 16),
                      _buildResultCard(_lastResult!),
                    ],
                    if (_recent.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      _sectionLabel('Hivi karibuni'),
                      const SizedBox(height: 10),
                      ..._recent.map(_buildRecentTile),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── top bar ───────────────────────────────────────────────────────────────
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Row(
        children: [
          _IconBtn(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.pop(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Check In',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: _dark)),
                const SizedBox(height: 2),
                Text(widget.eventName,
                    style: const TextStyle(fontSize: 12, color: _muted),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          GestureDetector(
            onTap: _refreshStats,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _border, width: 0.5),
              ),
              child: const Icon(Icons.refresh_rounded, size: 16, color: _muted),
            ),
          ),
        ],
      ),
    );
  }

  // ── stats row ─────────────────────────────────────────────────────────────
  Widget _buildStatsRow() {
    final total = _stats?.total ?? 0;
    final checked = _stats?.checkedIn ?? 0;
    final pending = _stats?.pending ?? 0;

    return Row(
      children: [
        _StatCard(label: 'Wote', value: '$total', icon: Icons.people_outline_rounded, fg: _dark, bg: const Color(0xFFF1EDE8)),
        const SizedBox(width: 10),
        _StatCard(label: 'Wameingia', value: '$checked', icon: Icons.check_circle_outline_rounded, fg: _successFg, bg: _successBg),
        const SizedBox(width: 10),
        _StatCard(label: 'Bado', value: '$pending', icon: Icons.pending_actions_rounded, fg: _warnFg, bg: _warnBg),
      ],
    );
  }

  // ── mode toggle ───────────────────────────────────────────────────────────
  Widget _buildModeToggle() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: Row(
        children: [
          _modeTab(_CheckInMode.code, Icons.vpn_key_outlined, 'Kwa Kodi'),
          _modeTab(_CheckInMode.qr, Icons.qr_code_scanner_rounded, 'Kwa QR'),
        ],
      ),
    );
  }

  Widget _modeTab(_CheckInMode mode, IconData icon, String label) {
    final active = _mode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => _setMode(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: active ? _dark : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: active ? Colors.white : _muted),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: active ? Colors.white : _dark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── code panel ────────────────────────────────────────────────────────────
  Widget _buildCodePanel() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Ingiza kodi'),
          const SizedBox(height: 4),
          const Text('Kodi iliyotumwa kwa SMS, mfano: K7M2P',
              style: TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 14),
          TextField(
            controller: _codeCtrl,
            focusNode: _codeFocus,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: 3,
              color: _dark,
            ),
            decoration: InputDecoration(
              hintText: 'K7M2P',
              hintStyle: const TextStyle(
                fontSize: 18,
                letterSpacing: 3,
                color: _muted,
                fontWeight: FontWeight.w400,
              ),
              filled: true,
              fillColor: _cream,
              prefixIcon: const Icon(Icons.vpn_key_outlined, color: _gold, size: 20),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _gold, width: 1.5),
              ),
            ),
            onSubmitted: (_) => _submitting ? null : _submitCode(),
          ),
          const SizedBox(height: 14),
          _SubmitButton(
            label: 'Thibitisha Check In',
            icon: Icons.how_to_reg_rounded,
            loading: _submitting,
            onTap: _submitting ? null : _submitCode,
          ),
        ],
      ),
    );
  }

  // ── qr panel ──────────────────────────────────────────────────────────────
  Widget _buildQrPanel() {
    _scanner ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );

    return _Card(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionLabel('Skani QR'),
                const SizedBox(height: 4),
                const Text('Elekeza kamera kwenye QR iliyotumwa kwa mgeni',
                    style: TextStyle(fontSize: 12, color: _muted)),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(controller: _scanner, onDetect: _onQrDetected),
                  if (_submitting)
                    Container(
                      color: Colors.black54,
                      child: const Center(
                          child: CircularProgressIndicator(color: Colors.white)),
                    ),
                  Center(
                    child: Container(
                      width: 210,
                      height: 210,
                      decoration: BoxDecoration(
                        border: Border.all(color: _gold, width: 2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: const _ScannerOverlay(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _submitting
                ? 'Inathibitisha...'
                : 'Skani moja kwa moja — hakuna kitufe cha bonyeza',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
        ],
      ),
    );
  }

  // ── result card ───────────────────────────────────────────────────────────
  Widget _buildResultCard(CheckInResult result) {
    final guest = result.guest;
    final s = _statusStyle(result.status);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: s.bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: s.fg.withOpacity(0.25), width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: s.fg.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(s.icon, color: s.fg, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  result.message,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: s.fg,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (guest != null) ...[
            const SizedBox(height: 14),
            Divider(color: s.fg.withOpacity(0.15), height: 1),
            const SizedBox(height: 14),
            Text(
              guest['name']?.toString() ?? '—',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: _dark,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _TokenBadge(token: guest['guest_token']?.toString() ?? '—'),
                const SizedBox(width: 8),
                _GoldBadge(label: cardTypeDisplayLabel(guest['card_type']?.toString())),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ── recent tile ───────────────────────────────────────────────────────────
  Widget _buildRecentTile(CheckInResult result) {
    final guest = result.guest;
    if (guest == null) return const SizedBox.shrink();

    final ok = result.status == CheckInStatus.success;
    final accentColor = ok ? _successFg : _warnFg;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 22,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  guest['name']?.toString() ?? '—',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w500, color: _dark),
                ),
                const SizedBox(height: 2),
                Text(
                  cardTypeDisplayLabel(guest['card_type']?.toString()).toUpperCase(),
                  style: const TextStyle(
                      fontSize: 10, color: _muted, fontWeight: FontWeight.w500, letterSpacing: 0.4),
                ),
              ],
            ),
          ),
          _TokenBadge(token: guest['guest_token']?.toString() ?? '—'),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: _muted,
          letterSpacing: 0.7,
        ),
      );
}

// ─── Supporting widgets ────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  const _Card({required this.child, this.padding});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding ?? const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEDE8E3), width: 0.5),
        ),
        child: child,
      );
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _IconBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFEDE8E3), width: 0.5),
          ),
          child: Icon(icon, size: 15, color: const Color(0xFF1A1410)),
        ),
      );
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color fg;
  final Color bg;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.fg,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: fg.withOpacity(0.7)),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: fg,
                    letterSpacing: -0.5),
              ),
              const SizedBox(height: 3),
              Text(label,
                  style: TextStyle(
                      fontSize: 11,
                      color: fg.withOpacity(0.7),
                      fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      );
}

class _SubmitButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final VoidCallback? onTap;

  const _SubmitButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: onTap == null
                ? const Color(0xFF1A1410).withOpacity(0.4)
                : const Color(0xFF1A1410),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(label,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.white)),
                  ],
                ),
        ),
      );
}

class _TokenBadge extends StatelessWidget {
  final String token;
  const _TokenBadge({required this.token});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFFAF7F2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFEDE8E3), width: 0.5),
        ),
        child: Text(
          token,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1A1410),
            letterSpacing: 1,
            fontFamily: 'monospace',
          ),
        ),
      );
}

class _GoldBadge extends StatelessWidget {
  final String label;
  const _GoldBadge({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFC9A96E).withOpacity(0.13),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Color(0xFF854F0B),
            letterSpacing: 0.4,
          ),
        ),
      );
}

// ── scanner overlay (unchanged logic, cleaner paint) ─────────────────────────
class _ScannerOverlay extends StatefulWidget {
  const _ScannerOverlay();

  @override
  State<_ScannerOverlay> createState() => _ScannerOverlayState();
}

class _ScannerOverlayState extends State<_ScannerOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Stack(
        children: [
          Positioned(
            top: 210 * _controller.value,
            left: 0,
            right: 0,
            child: Container(
              height: 2,
              decoration: const BoxDecoration(
                color: Color(0xFFC9A96E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}