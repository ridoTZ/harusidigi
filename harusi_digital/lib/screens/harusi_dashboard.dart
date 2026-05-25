import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'check_in_page.dart';
import 'digital_ecard_page.dart';
import 'guests_page.dart';
import 'send_invite_page.dart';
import 'sms_ecard_page.dart';

class HarusiDashboardPage extends StatefulWidget {
  final String eventId;

  const HarusiDashboardPage({required this.eventId, super.key});

  @override
  State<HarusiDashboardPage> createState() => _HarusiDashboardPageState();
}

class _HarusiDashboardPageState extends State<HarusiDashboardPage> {
  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _surface = Color(0xFFFFFFFF);
  static const _border = Color(0xFFEDE8E3);
  static const _muted = Color(0xFF9A8C84);
  static const _textSub = Color(0xFF7A6A60);

  bool _loading = true;
  Map<String, dynamic>? _event;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadEvent();
  }

  Future<void> _loadEvent() async {
    try {
      final response = await Supabase.instance.client
          .from('harusi_events')
          .select()
          .eq('id', widget.eventId)
          .single();
      setState(() {
        _event = Map<String, dynamic>.from(response);
        _loading = false;
      });
    } catch (error) {
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return '—';
    final date = value is DateTime
        ? value
        : DateTime.tryParse(value.toString()) ?? DateTime.now();
    return DateFormat('dd MMMM yyyy').format(date);
  }

  String _eventQrValue() {
    final payload = _event?['qr_payload'];
    if (payload is Map &&
        payload['qr_url'] is String &&
        (payload['qr_url'] as String).isNotEmpty) {
      return payload['qr_url'] as String;
    }
    if (_event?['qr_value'] is String &&
        (_event!['qr_value'] as String).isNotEmpty) {
      return _event!['qr_value'] as String;
    }
    if (_event?['qr_token'] is String &&
        (_event!['qr_token'] as String).isNotEmpty) {
      return 'https://harusi.digital/invite/${_event!['qr_token']}';
    }
    return '';
  }

  Widget _buildQrWidget() {
    final qrValue = _eventQrValue();
    if (qrValue.isEmpty) {
      return const _EmptyQr();
    }

    if (qrValue.startsWith('data:image/')) {
      final commaIndex = qrValue.indexOf(',');
      if (commaIndex >= 0) {
        try {
          final bytes = base64Decode(qrValue.substring(commaIndex + 1));
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(bytes, width: 160, height: 160, fit: BoxFit.contain),
          );
        } catch (_) {}
      }
    }

    final uri = Uri.tryParse(qrValue);
    final isImageUrl = uri != null &&
        uri.isAbsolute &&
        (qrValue.toLowerCase().endsWith('.png') ||
            qrValue.toLowerCase().endsWith('.jpg') ||
            qrValue.toLowerCase().endsWith('.jpeg'));

    if (isImageUrl) {
      return Image.network(
        qrValue,
        width: 160,
        height: 160,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _generatedQr(qrValue),
      );
    }

    return _generatedQr(qrValue);
  }

  Widget _generatedQr(String data) => QrImageView(
        data: data,
        version: QrVersions.auto,
        size: 160,
        gapless: false,
        foregroundColor: _dark,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _buildError()
                : _buildContent(),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 48, color: Colors.redAccent),
            const SizedBox(height: 16),
            const Text(
              'Kosa kuchukua taarifa',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: _dark),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(fontSize: 13, color: _muted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            _PillButton(
              label: 'Jaribu tena',
              onTap: _loadEvent,
              filled: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final e = _event!;

    return Column(
      children: [
        _buildTopBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                _buildEventCard(e),
                const SizedBox(height: 24),
                _sectionLabel('Zana za harusi'),
                const SizedBox(height: 12),
                _buildToolsGrid(e),
                const SizedBox(height: 24),
                _sectionLabel('Maelezo'),
                const SizedBox(height: 12),
                _buildInfoCard(e),
                const SizedBox(height: 24),
                _sectionLabel('QR Code'),
                const SizedBox(height: 12),
                _buildQrCard(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          _IconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 14),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard ya harusi',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: _dark,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Simamia tukio lako',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Map<String, dynamic> e) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _dark,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(e['emoji'] ?? '🎉', style: const TextStyle(fontSize: 38)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e['name'] ?? 'Tukio lako',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      e['event_type'] ?? '',
                      style: const TextStyle(fontSize: 12, color: _gold),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.calendar_today_rounded, color: _textSub, size: 13),
              const SizedBox(width: 6),
              Text(
                _formatDate(e['event_date']),
                style: const TextStyle(fontSize: 13, color: _textSub),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToolsGrid(Map<String, dynamic> e) {
    final tools = [
      _ToolItem(
        title: 'SMS E-Card',
        subtitle: 'Tuma kadi kwa wageni',
        icon: Icons.sms_outlined,
        destination: SmsEcardPage(
          eventId: e['id'] as String,
          eventName: e['name'] ?? 'Tukio lako',
        ),
      ),
      _ToolItem(
        title: 'Digital E-Card',
        subtitle: 'Kadi ya kidijitali',
        icon: Icons.credit_card_outlined,
        destination: DigitalEcardPage(eventId: e['id'] as String, eventName: e['name'] ?? 'Tukio lako'),
      ),
      _ToolItem(
        title: 'Wageni',
        subtitle: 'Dhibiti orodha yako',
        icon: Icons.group_outlined,
        destination: GuestsPage(
          eventId: e['id'] as String,
          eventName: e['name'] ?? 'Tukio lako',
          baseQrUrl: e['qr_payload']?['qr_url'] as String? ??
              'https://harusi.digital/invite/${e['qr_token']}',
        ),
      ),
      _ToolItem(
        title: 'Tuma mwaliko',
        subtitle: 'Mwaliko mpya',
        icon: Icons.send_outlined,
        destination: SendInvitePage(
          eventId: e['id'] as String,
          eventName: e['name'] ?? 'Tukio lako',
        ),
      ),
    ];

    final checkIn = _ToolItem(
      title: 'Check In',
      subtitle: 'Thibitisha wageni kwa QR au namba',
      icon: Icons.how_to_reg_outlined,
      destination: CheckInPage(
        eventId: e['id'] as String,
        eventName: e['name'] ?? 'Tukio lako',
      ),
    );

    final cardWidth = (MediaQuery.of(context).size.width - 52) / 2;

    return Column(
      children: [
        Row(
          children: [
            _toolCard(tools[0], cardWidth),
            const SizedBox(width: 12),
            _toolCard(tools[1], cardWidth),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _toolCard(tools[2], cardWidth),
            const SizedBox(width: 12),
            _toolCard(tools[3], cardWidth),
          ],
        ),
        const SizedBox(height: 12),
        _toolCardWide(checkIn),
      ],
    );
  }

  Widget _toolCard(_ToolItem item, double width) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => item.destination),
      ),
      child: Container(
        width: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _border, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _gold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(item.icon, color: _gold, size: 18),
            ),
            const SizedBox(height: 12),
            Text(
              item.title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _dark,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              item.subtitle,
              style: const TextStyle(fontSize: 12, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 10),
            Row(
              children: const [
                Text(
                  'Fungua',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _gold),
                ),
                SizedBox(width: 3),
                Icon(Icons.arrow_forward_ios_rounded, size: 10, color: _gold),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolCardWide(_ToolItem item) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => item.destination),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _border, width: 0.5),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _gold.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(item.icon, color: _gold, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _dark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: _gold),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(Map<String, dynamic> e) {
    final rows = [
      _InfoEntry('Aina', e['event_type'] ?? '—'),
      _InfoEntry('Tarehe', _formatDate(e['event_date'])),
      _InfoEntry('Wageni', '${e['assistants_count'] ?? 0} waliohifadhiwa'),
      _InfoEntry('QR Token', e['qr_token'] ?? '—', mono: true),
    ];

    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: Column(
        children: rows.asMap().entries.map((entry) {
          final isLast = entry.key == rows.length - 1;
          final row = entry.value;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              border: isLast
                  ? null
                  : const Border(bottom: BorderSide(color: _border, width: 0.5)),
            ),
            child: Row(
              children: [
                Text(
                  row.label,
                  style: const TextStyle(fontSize: 13, color: _muted),
                ),
                const Spacer(),
                Text(
                  row.value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: _dark,
                    fontFamily: row.mono ? 'monospace' : null,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildQrCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: Column(
        children: [
          _buildQrWidget(),
          const SizedBox(height: 12),
          const Text(
            'Skana kuona mwaliko wako',
            style: TextStyle(fontSize: 12, color: _muted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: _muted,
        letterSpacing: 0.7,
      ),
    );
  }
}

// ─── Supporting widgets ────────────────────────────────────────────────────

class _IconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _IconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFEDE8E3), width: 0.5),
        ),
        child: Icon(icon, size: 15, color: const Color(0xFF1A1410)),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool filled;

  const _PillButton({required this.label, required this.onTap, this.filled = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          color: filled ? const Color(0xFF1A1410) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF1A1410)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: filled ? Colors.white : const Color(0xFF1A1410),
          ),
        ),
      ),
    );
  }
}

class _EmptyQr extends StatelessWidget {
  const _EmptyQr();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      height: 160,
      decoration: BoxDecoration(
        color: const Color(0xFFF5F0EB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.qr_code_2_rounded, size: 64, color: Color(0xFF9A8C84)),
    );
  }
}

// ─── Data models ───────────────────────────────────────────────────────────

class _ToolItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget destination;

  const _ToolItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.destination,
  });
}

class _InfoEntry {
  final String label;
  final String value;
  final bool mono;

  const _InfoEntry(this.label, this.value, {this.mono = false});
}