import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/csv_guest_parser.dart';
import '../utils/guest_check_in_parser.dart';
import 'guest_profile.dart';

/// Supabase table schema for guest management:
///
/// CREATE TABLE public.harusi_guests (
///   id uuid DEFAULT uuid_generate_v4() PRIMARY KEY,
///   event_id uuid REFERENCES public.harusi_events(id) NOT NULL,
///   name text NOT NULL,
///   phone text NOT NULL,
///   email text,
///   card_type text NOT NULL DEFAULT 'single',
///   guest_token text NOT NULL UNIQUE,
///   qr_code text NOT NULL UNIQUE,
///   created_at timestamptz DEFAULT now()
/// );
///
/// CREATE INDEX ON public.harusi_guests (event_id);

class GuestsPage extends StatefulWidget {
  final String eventId;
  final String eventName;
  final String baseQrUrl;

  const GuestsPage({
    required this.eventId,
    required this.eventName,
    required this.baseQrUrl,
    super.key,
  });

  @override
  State<GuestsPage> createState() => _GuestsPageState();
}

class _GuestsPageState extends State<GuestsPage> {
  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _muted = Color(0xFF7A6A60);

  final _searchCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  bool _loading = true;
  bool _submitting = false;
  String _cardType = 'single';
  String _filterType = 'all';
  String _inviteFilter = 'all'; // 'all', 'unsent', 'sent', 'failed'
  String? _error;
  Map<String, dynamic>? _editingGuest;

  List<Map<String, dynamic>> _guests = [];
  List<Map<String, dynamic>> _filteredGuests = [];

  @override
  void initState() {
    super.initState();
    _loadGuests();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGuests() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await Supabase.instance.client
          .from('harusi_guests')
          .select('*, harusi_sms_invite_logs(provider_status, error_message, created_at)')
          .eq('event_id', widget.eventId)
          .order('created_at', ascending: false);

      final rows = List<Map<String, dynamic>>.from(response as List<dynamic>);
      setState(() {
        _guests = rows;
        _applyFilters();
        _loading = false;
      });
    } catch (error) {
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Map<String, dynamic>? _getLatestInviteLog(Map<String, dynamic> guest) {
    final logsList = guest['harusi_sms_invite_logs'];
    if (logsList == null || logsList is! List || logsList.isEmpty) {
      return null;
    }
    final list = List<Map<String, dynamic>>.from(logsList);
    list.sort((a, b) {
      final aTime = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
      final bTime = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
      return bTime.compareTo(aTime);
    });
    return list.first;
  }

  String _getInviteStatus(Map<String, dynamic> guest) {
    final latestLog = _getLatestInviteLog(guest);
    if (latestLog == null) return 'unsent';
    if (latestLog['error_message'] != null && latestLog['error_message'].toString().isNotEmpty) {
      return 'failed';
    }
    return 'sent';
  }

  void _applyFilters() {
    final query = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      _filteredGuests = _guests.where((guest) {
        final name = (guest['name'] ?? '').toString().toLowerCase();
        final phone = (guest['phone'] ?? '').toString().toLowerCase();
        final cardType = (guest['card_type'] ?? '').toString().toLowerCase();
        final matchesSearch = query.isEmpty || name.contains(query) || phone.contains(query);
        final matchesFilter = _filterType == 'all' || cardType == _filterType;

        if (!matchesSearch || !matchesFilter) return false;

        if (_inviteFilter == 'all') return true;
        final status = _getInviteStatus(guest);
        return status == _inviteFilter;
      }).toList();
    });
  }

  String _generateGuestToken() {
    const letters = 'ABCDEFGHJKMNPQRSTUVWXYZ';
    const digits = '23456789';
    const allChars = '$letters$digits';
    final rand = Random.secure();
    while (true) {
      final token = List.generate(5, (_) => allChars[rand.nextInt(allChars.length)]).join();
      final hasLetter = token.contains(RegExp(r'[A-Z]'));
      final hasDigit = token.contains(RegExp(r'[0-9]'));
      if (hasLetter && hasDigit) {
        return token;
      }
    }
  }

  String _buildQrCode(String token) {
    final separator = widget.baseQrUrl.contains('?') ? '&' : '?';
    return '${widget.baseQrUrl}${separator}guest=$token';
  }

  Future<void> _showGuestForm([Map<String, dynamic>? guest]) async {
    _editingGuest = guest;
    _nameCtrl.text = guest?['name'] ?? '';
    _phoneCtrl.text = guest?['phone'] ?? '';
    _emailCtrl.text = guest?['email'] ?? '';
    _cardType = guest?['card_type'] ?? 'single';

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(guest == null ? 'Ongeza Mgeni' : 'Hariri Mgeni'),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Jina'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Andika jina';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Simu (anza 255)'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Weka nambari ya simu';
                    }
                    final phone = value.trim();
                    if (!phone.startsWith('255')) {
                      return 'Simu inapaswa kuanza na 255';
                    }
                    if (!RegExp(r'^255[0-9]{9}$').hasMatch(phone)) {
                      return 'Simu lazima iwe muundo sahihi wa 255...';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email (hiari)'),
                  validator: (value) {
                    if (value != null && value.trim().isNotEmpty) {
                      final clean = value.trim();
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(clean)) {
                        return 'Email si sahihi';
                      }
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _cardType,
                  decoration: const InputDecoration(labelText: 'Card Type'),
                  items: const [
                    DropdownMenuItem(value: 'single', child: Text('Single')),
                    DropdownMenuItem(value: 'double', child: Text('Double')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _cardType = value);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text('Funga'),
          ),
          ElevatedButton(
            onPressed: _submitting ? null : _saveGuest,
            style: ElevatedButton.styleFrom(backgroundColor: _dark),
            child: _submitting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(guest == null ? 'Ongeza' : 'Hifadhi'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveGuest() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final cardType = _cardType;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      if (_editingGuest == null) {
        final token = _generateGuestToken();
        final qrCode = _buildQrCode(token);
        await Supabase.instance.client.from('harusi_guests').insert({
          'event_id': widget.eventId,
          'name': name,
          'phone': phone,
          'email': email.isEmpty ? null : email,
          'card_type': cardType,
          'guest_token': token,
          'qr_code': qrCode,
        });
      } else {
        await Supabase.instance.client.from('harusi_guests').update({
          'name': name,
          'phone': phone,
          'email': email.isEmpty ? null : email,
          'card_type': cardType,
        }).eq('id', _editingGuest!['id']);
      }

      if (!mounted) return;
      navigator.pop();
      await _loadGuests();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Kosa: ${error.toString()}'), backgroundColor: _dark),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _openGuestProfile(Map<String, dynamic> guest) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => GuestProfilePage(
          guestId: guest['id'] as String,
          eventId: widget.eventId,
          baseQrUrl: widget.baseQrUrl,
        ),
      ),
    );

    if (mounted) await _loadGuests();
  }

  Future<void> _importGuestsFromCsv() async {
    final messenger = ScaffoldMessenger.of(context);

    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
      withData: true,
    );

    if (picked == null || picked.files.isEmpty) return;

    final bytes = picked.files.single.bytes;
    if (bytes == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Imeshindwa kusoma faili la CSV.'), backgroundColor: _dark),
      );
      return;
    }

    final contents = String.fromCharCodes(bytes);
    final parsed = parseGuestsCsv(contents);

    if (parsed.rows.isEmpty) {
      final message = parsed.errors.isEmpty
          ? 'Faili halina wageni.'
          : parsed.errors.take(3).join('\n');
      messenger.showSnackBar(SnackBar(content: Text(message), backgroundColor: _dark));
      return;
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thibitisha CSV'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Wageni ${parsed.rows.length} wataongezwa.'),
              if (parsed.errors.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Mistari ${parsed.errors.length} imepuuzwa:',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: _dark),
                ),
                const SizedBox(height: 6),
                ...parsed.errors.take(4).map(
                  (error) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(error, style: const TextStyle(fontSize: 12, color: _muted)),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: _dark),
            child: const Text('Ongeza'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _submitting = true);
    var added = 0;

    try {
      for (final row in parsed.rows) {
        final token = _generateGuestToken();
        final qrCode = _buildQrCode(token);
        await Supabase.instance.client.from('harusi_guests').insert({
          'event_id': widget.eventId,
          'name': row.name,
          'phone': row.phone,
          'email': row.email,
          'card_type': row.cardType,
          'guest_token': token,
          'qr_code': qrCode,
        });
        added++;
      }

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Wageni $added wameongezwa.'), backgroundColor: _dark),
      );
      await _loadGuests();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Kosa la CSV: ${error.toString()}'), backgroundColor: _dark),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showAddGuestOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person_add, color: _dark),
                title: const Text('Ongeza mgeni mmoja'),
                onTap: () {
                  Navigator.pop(context);
                  _showGuestForm();
                },
              ),
              ListTile(
                leading: const Icon(Icons.upload_file, color: _dark),
                title: const Text('Pakia CSV'),
                subtitle: const Text('Jina, simu, email (hiari), S au D — bila header'),
                onTap: () {
                  Navigator.pop(context);
                  _importGuestsFromCsv();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: _dark),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Guests',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _dark),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ongeza, hariri, tafuta na chuja wageni wa ${widget.eventName}.',
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _submitting ? null : _showAddGuestOptions,
                    icon: const Icon(Icons.person_add, size: 18),
                    label: const Text('Ongeza'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _dark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => _applyFilters(),
                decoration: InputDecoration(
                  hintText: 'Tafuta kwa jina au simu',
                  fillColor: Colors.white,
                  filled: true,
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildFilterChip('all', 'Yote'),
                  const SizedBox(width: 10),
                  _buildFilterChip('single', 'Single'),
                  const SizedBox(width: 10),
                  _buildFilterChip('double', 'Double'),
                ],
              ),
              const SizedBox(height: 10),
              _buildInviteFilterChips(),
              const SizedBox(height: 18),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                        : _filteredGuests.isEmpty
                            ? const Center(child: Text('Hakuna wageni waliokuwepo. Ongeza mgeni sasa.'))
                            : ListView.separated(
                                itemCount: _filteredGuests.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final guest = _filteredGuests[index];
                                  return _buildGuestListTile(guest);
                                },
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _filterType == value,
      onSelected: (_) {
        setState(() {
          _filterType = value;
          _applyFilters();
        });
      },
      selectedColor: _gold,
      labelStyle: TextStyle(color: _filterType == value ? Colors.white : _dark),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  Widget _buildInviteFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildInviteFilterChip('all', 'Mwaliko: Yote'),
          const SizedBox(width: 8),
          _buildInviteFilterChip('unsent', 'Haijatumwa'),
          const SizedBox(width: 8),
          _buildInviteFilterChip('sent', 'Imetumwa'),
          const SizedBox(width: 8),
          _buildInviteFilterChip('failed', 'Imefeli'),
        ],
      ),
    );
  }

  Widget _buildInviteFilterChip(String value, String label) {
    final selected = _inviteFilter == value;
    Color selectedColor;
    switch (value) {
      case 'sent':
        selectedColor = const Color(0xFF2E7D4F); // green
        break;
      case 'failed':
        selectedColor = const Color(0xFFC62828); // red
        break;
      case 'unsent':
        selectedColor = const Color(0xFFE65100); // orange
        break;
      case 'all':
      default:
        selectedColor = _gold;
        break;
    }

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() {
          _inviteFilter = value;
          _applyFilters();
        });
      },
      selectedColor: selectedColor,
      labelStyle: TextStyle(
        color: selected ? Colors.white : _dark,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? selectedColor : const Color(0xFFE8DDD5)),
      ),
    );
  }

  Widget _buildGuestListTile(Map<String, dynamic> guest) {
    final cardLabel = cardTypeDisplayLabel(guest['card_type']?.toString());
    final checkedIn = guestIsCheckedIn(guest);
    final inviteStatus = _getInviteStatus(guest);

    Color inviteStatusColor;
    String inviteStatusText;
    if (inviteStatus == 'sent') {
      inviteStatusColor = const Color(0xFF2E7D4F); // green
      inviteStatusText = 'Mwaliko: Umetumwa';
    } else if (inviteStatus == 'failed') {
      inviteStatusColor = const Color(0xFFC62828); // red
      inviteStatusText = 'Mwaliko: Imefeli';
    } else {
      inviteStatusColor = const Color(0xFFE65100); // orange
      inviteStatusText = 'Mwaliko: Haijatumwa';
    }

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openGuestProfile(guest),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE8DDD5)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guest['name']?.toString() ?? '-',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _dark),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (checkedIn) ...[
                          const Text(
                            'Amecheck-in',
                            style: TextStyle(fontSize: 11, color: Color(0xFF2E7D4F), fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 8),
                          const Text('|', style: TextStyle(fontSize: 11, color: Color(0xFFE8DDD5))),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          inviteStatusText,
                          style: TextStyle(fontSize: 11, color: inviteStatusColor, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (checkedIn) const Icon(Icons.check_circle, size: 20, color: Color(0xFF2E7D4F)),
              const SizedBox(width: 6),
              Text(
                cardLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: checkedIn ? _muted : _gold,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 20, color: _muted),
            ],
          ),
        ),
      ),
    );
  }
}
