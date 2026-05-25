import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart'; // add intl to pubspec.yaml
import 'package:supabase_flutter/supabase_flutter.dart';

import 'harusi_dashboard.dart';

// If not using intl, replace DateFormat with a manual formatter below

class CreateHarusiPage extends StatefulWidget {
  const CreateHarusiPage({super.key});

  @override
  State<CreateHarusiPage> createState() => _CreateHarusiPageState();
}

class _CreateHarusiPageState extends State<CreateHarusiPage> {
  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _muted = Color(0xFF7A6A60);

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _events = [];

  @override
  void initState() {
    super.initState();
    _fetchEvents();
  }

  Future<void> _fetchEvents() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      setState(() {
        _error = 'Tafadhali ingia kwanza.';
        _loading = false;
      });
      return;
    }

    try {
      final response = await Supabase.instance.client
          .from('harusi_events')
          .select()
          .eq('creator_id', user.id)
          .order('event_date', ascending: true);

      final events = List<Map<String, dynamic>>.from(response as List);
      setState(() {
        _events = events;
        _loading = false;
      });
    } catch (error) {
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _openCreatePage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NewHarusiPage(onCreated: _fetchEvents),
      ),
    );
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Hakuna tarehe';
    if (value is DateTime) return DateFormat('dd MMMM yyyy').format(value);
    final parsed = DateTime.tryParse(value.toString());
    return parsed != null ? DateFormat('dd MMMM yyyy').format(parsed) : value.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'My Harusi',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: _dark,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Tazama tukio ulilounda au ongeza jipya',
                          style: TextStyle(fontSize: 13, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _openCreatePage,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _dark,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.add, color: _gold, size: 28),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 15, color: _dark),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: _fetchEvents,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _dark,
                                    foregroundColor: _cream,
                                  ),
                                  child: const Text('Jaribu tena'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _events.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text(
                                    'Hakuna Harusi bado.',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: _dark,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Tumia kitufe cha + kwenye kona ya juu ili kuunda tukio jipya.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 14, color: _muted),
                                  ),
                                  const SizedBox(height: 24),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 52,
                                    child: ElevatedButton.icon(
                                      onPressed: _openCreatePage,
                                      icon: const Icon(Icons.add),
                                      label: const Text('Unda Harusi'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _dark,
                                        foregroundColor: _cream,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                              itemCount: _events.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 16),
                              itemBuilder: (context, index) {
                                final event = _events[index];
                                final emoji = event['emoji'] ?? '🎉';
                                final name = event['name'] ?? 'Harusi yako';
                                final type = event['event_type'] ?? '';
                                final date = _formatDate(event['event_date']);
                                final assistants = event['assistants_count']?.toString() ?? '0';

                                return GestureDetector(
                                  onTap: () {
                                    final eventId = event['id'] as String;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => HarusiDashboardPage(eventId: eventId),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(color: const Color(0xFFE8DDD5)),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.04),
                                          blurRadius: 14,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 52,
                                          height: 52,
                                          decoration: BoxDecoration(
                                            color: _gold.withOpacity(0.16),
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          child: Center(
                                            child: Text(emoji, style: const TextStyle(fontSize: 28)),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                  color: _dark,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Text(
                                                    type,
                                                    style: const TextStyle(fontSize: 13, color: _muted),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    date,
                                                    style: const TextStyle(fontSize: 13, color: _muted),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              Row(
                                                children: [
                                                  const Icon(Icons.groups, size: 14, color: _gold),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    '$assistants waombaji',
                                                    style: const TextStyle(fontSize: 12, color: _muted),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(Icons.chevron_right_rounded, color: _muted),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class NewHarusiPage extends StatefulWidget {
  final VoidCallback? onCreated;

  const NewHarusiPage({this.onCreated, super.key});

  @override
  State<NewHarusiPage> createState() => _NewHarusiPageState();
}

class _NewHarusiPageState extends State<NewHarusiPage> {
  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _muted = Color(0xFF7A6A60);

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  DateTime? _selectedDate;
  String? _selectedEventId;
  bool _loading = false;

  final List<Map<String, String>> _eventTypes = [
    {'id': 'harusi',     'label': 'Harusi',        'emoji': '💍'},
    {'id': 'sendoff',    'label': 'Send Off',       'emoji': '🎀'},
    {'id': 'kitchen',    'label': 'Kitchen Party',  'emoji': '🍳'},
    {'id': 'reception',  'label': 'Reception',      'emoji': '🥂'},
    {'id': 'engagement', 'label': 'Engagement',     'emoji': '💎'},
    {'id': 'birthday',   'label': 'Birthday',       'emoji': '🎂'},
    {'id': 'graduation', 'label': 'Graduation',     'emoji': '🎓'},
    {'id': 'other',      'label': 'Other',          'emoji': '✨'},
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: DateTime(now.year + 5),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _dark,
              onPrimary: Colors.white,
              secondary: _gold,
              onSecondary: Colors.white,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(foregroundColor: _dark),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<String> _generateQrToken() async {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(32, (_) => chars[Random.secure().nextInt(chars.length)]).join();
  }

  Future<void> _create() async {
    if (_selectedEventId == null) {
      _showSnack('Chagua aina ya tukio kwanza');
      return;
    }
    if (_selectedDate == null) {
      _showSnack('Chagua tarehe ya tukio lako');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _showSnack('Tafadhali ingia kwanza ili kuunda tukio');
      return;
    }

    setState(() => _loading = true);

    try {
      final selectedEvent = _eventTypes.firstWhere((e) => e['id'] == _selectedEventId);
      final qrToken = await _generateQrToken();
      final qrValue = 'https://harusi.digital/invite/$qrToken';
      final payload = {
        'type': 'harusi_event',
        'event_name': _nameCtrl.text.trim(),
        'event_type': selectedEvent['id'],
        'emoji': selectedEvent['emoji'],
        'event_date': _selectedDate!.toIso8601String().split('T').first,
        'timezone': 'UTC',
        'qr_url': qrValue,
        'qr_value': qrValue,
      };

      final inserted = await Supabase.instance.client
          .from('harusi_events')
          .insert({
            'creator_id': user.id,
            'name': _nameCtrl.text.trim(),
            'event_type': selectedEvent['id'],
            'emoji': selectedEvent['emoji'],
            'event_date': _selectedDate!.toIso8601String().split('T').first,
            'timezone': 'UTC',
            'qr_token': qrToken,
            'qr_payload': payload,
            'metadata': {},
            'assistants_count': 0,
          })
          .select()
          .single();

      setState(() => _loading = false);

      final event = Map<String, dynamic>.from(inserted);
      final eventId = event['id'] as String;
      widget.onCreated?.call();
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HarusiDashboardPage(eventId: eventId),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        _showSnack('Kosa: ${error.toString()}');
      }
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: _dark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _formatDate(DateTime d) {
    try {
      return DateFormat('dd MMMM yyyy').format(d);
    } catch (_) {
      return '${d.day}/${d.month}/${d.year}';
    }
  }

  int get _daysLeft => _selectedDate != null
      ? _selectedDate!.difference(DateTime.now()).inDays
      : 0;

  @override
  Widget build(BuildContext context) {
    final selectedEvent = _selectedEventId != null
        ? _eventTypes.firstWhere((e) => e['id'] == _selectedEventId)
        : null;

    return Scaffold(
      backgroundColor: _cream,
      body: Stack(
        children: [
          Positioned(
            top: -70,
            right: -50,
            child: Container(
              width: 200, height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _gold.withOpacity(0.07),
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            left: -60,
            child: Container(
              width: 180, height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _gold.withOpacity(0.05),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 42, height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: _dark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Unda Tukio Jipya',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: _dark,
                              ),
                            ),
                            Text(
                              'Jaza taarifa za tukio lako',
                              style: TextStyle(fontSize: 12, color: _muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _stepLabel('1', 'Aina ya Tukio'),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedEventId,
                            onChanged: (value) => setState(() => _selectedEventId = value),
                            validator: (value) => value == null ? 'Chagua aina ya tukio' : null,
                            decoration: InputDecoration(
                              hintText: 'Chagua aina ya tukio',
                              hintStyle: const TextStyle(color: _muted, fontSize: 14),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: _gold, width: 1.5),
                              ),
                            ),
                            icon: const Icon(Icons.expand_more, color: _muted),
                            items: _eventTypes.map((ev) {
                              return DropdownMenuItem(
                                value: ev['id'],
                                child: Row(
                                  children: [
                                    Text(ev['emoji']!, style: const TextStyle(fontSize: 18)),
                                    const SizedBox(width: 8),
                                    Text(ev['label']!),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 28),
                          _stepLabel('2', 'Jina la Tukio'),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            style: const TextStyle(
                              fontSize: 15,
                              color: _dark,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              hintText: selectedEvent != null
                                  ? '${selectedEvent['label']} ya ...'
                                  : 'Mfano: Harusi ya Amina & Hassan',
                              hintStyle: const TextStyle(color: _muted, fontSize: 14),
                              prefixIcon: selectedEvent != null
                                  ? Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(
                                        selectedEvent['emoji']!,
                                        style: const TextStyle(fontSize: 20),
                                      ),
                                    )
                                  : const Icon(Icons.celebration_rounded,
                                      color: _muted, size: 20),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: _gold, width: 1.5),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Colors.redAccent),
                              ),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Ingiza jina la tukio lako'
                                : null,
                          ),
                          const SizedBox(height: 28),
                          _stepLabel('3', 'Tarehe ya Tukio'),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: _pickDate,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _selectedDate != null ? _gold : const Color(0xFFE8DDD5),
                                  width: _selectedDate != null ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: _selectedDate != null ? _dark : const Color(0xFFF0EAE4),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.calendar_month_rounded,
                                      color: _selectedDate != null ? _gold : _muted,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _selectedDate != null
                                              ? _formatDate(_selectedDate!)
                                              : 'Bonyeza kuchagua tarehe',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: _selectedDate != null
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            color: _selectedDate != null ? _dark : _muted,
                                          ),
                                        ),
                                        if (_selectedDate != null)
                                          const SizedBox(height: 4),
                                        if (_selectedDate != null)
                                          Text(
                                            'Siku $_daysLeft zimebaki',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: _gold,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: _selectedDate != null ? _gold : _muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          if (_nameCtrl.text.isNotEmpty || selectedEvent != null || _selectedDate != null)
                            _PreviewCard(
                              name: _nameCtrl.text.isNotEmpty
                                  ? _nameCtrl.text
                                  : '${selectedEvent?['label'] ?? 'Tukio'} lako',
                              emoji: selectedEvent?['emoji'] ?? '🎉',
                              type: selectedEvent?['label'] ?? '',
                              date: _selectedDate != null ? _formatDate(_selectedDate!) : '—',
                              daysLeft: _daysLeft,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).padding.bottom + 16),
              decoration: BoxDecoration(
                color: _cream,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _loading ? null : _create,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _dark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(color: _gold, strokeWidth: 2),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.celebration_rounded, color: _gold, size: 20),
                            SizedBox(width: 10),
                            Text(
                              'Unda Tukio',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepLabel(String step, String label) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: _dark,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              step,
              style: const TextStyle(
                color: _gold,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _dark,
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════
// ── Live Preview Card ──
// ══════════════════════════════════════
class _PreviewCard extends StatelessWidget {
  final String name;
  final String emoji;
  final String type;
  final String date;
  final int daysLeft;

  const _PreviewCard({
    required this.name,
    required this.emoji,
    required this.type,
    required this.date,
    required this.daysLeft,
  });

  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _muted = Color(0xFF7A6A60);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _dark,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _dark.withOpacity(0.2),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.remove_red_eye_outlined,
                  color: _gold, size: 14),
              const SizedBox(width: 6),
              const Text(
                'Preview',
                style: TextStyle(
                  fontSize: 11,
                  color: _gold,
                  letterSpacing: 0.15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 36)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    if (type.isNotEmpty)
                      Text(
                        type,
                        style: const TextStyle(
                            fontSize: 12, color: _gold),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: Color(0xFF2C201A)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 12, color: _muted),
                  const SizedBox(width: 6),
                  Text(date,
                      style: const TextStyle(
                          fontSize: 12, color: _muted)),
                ],
              ),
              if (daysLeft > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _gold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$daysLeft days to go',
                    style: const TextStyle(
                      fontSize: 11,
                      color: _gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}