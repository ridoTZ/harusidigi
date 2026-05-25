import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/sms_invite_service.dart';
import '../theme/harusi_ui.dart';
import '../utils/sms_template_renderer.dart';
import '../widgets/sms_ecard_preview.dart';
import 'sms_ecard_page.dart';
import '../utils/csv_guest_parser.dart';

class SendInvitePage extends StatefulWidget {
  final String eventId;
  final String eventName;

  const SendInvitePage({
    required this.eventId,
    required this.eventName,
    super.key,
  });

  @override
  State<SendInvitePage> createState() => _SendInvitePageState();
}

class _SendInvitePageState extends State<SendInvitePage> {
  // ── colours ──────────────────────────────────────────────────────────────
  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _surface = Color(0xFFFFFFFF);
  static const _border = Color(0xFFEDE8E3);
  static const _muted = Color(0xFF9A8C84);

  // status palette
  static const _sentBg = Color(0xFFEAF3DE);
  static const _sentFg = Color(0xFF27500A);
  static const _unsentBg = Color(0xFFFAEEDA);
  static const _unsentFg = Color(0xFF633806);
  static const _failedBg = Color(0xFFFCEBEB);
  static const _failedFg = Color(0xFF791F1F);

  // ── services / controllers ────────────────────────────────────────────────
  final _inviteService = SmsInviteService();
  final _searchCtrl = TextEditingController();
  final _whatsappNameCtrl = TextEditingController();
  final _whatsappDateCtrl = TextEditingController();
  final _whatsappStadiumCtrl = TextEditingController();

  // ── state ─────────────────────────────────────────────────────────────────
  bool _loading = true;
  bool _sending = false;
  int _sendProgress = 0;
  int _sendTotal = 0;
  String? _error;
  String? _templateBody;
  Map<String, dynamic>? _eventData;
  InviteChannel _channel = InviteChannel.sms;
  String? _selectedSenderId;
  List<SmsSenderOption> _senders = [];
  List<Map<String, dynamic>> _guests = [];

  SmsSenderOption? get _selectedSender {
    if (_selectedSenderId == null) return null;
    for (final sender in _senders) {
      if (sender.senderId == _selectedSenderId) return sender;
    }
    return null;
  }
  final Set<String> _selectedGuestIds = {};
  String _statusFilter = 'all';

  // ── derived ───────────────────────────────────────────────────────────────
  List<Map<String, dynamic>> get _filteredGuests {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _guests.where((g) {
      final name = (g['name'] ?? '').toString().toLowerCase();
      final phone = (g['phone'] ?? '').toString().toLowerCase();
      final matchesSearch = q.isEmpty || name.contains(q) || phone.contains(q);
      if (!matchesSearch) return false;
      if (_statusFilter == 'all') return true;
      return _getInviteStatus(g) == _statusFilter;
    }).toList();
  }

  List<Map<String, dynamic>> get _selectedGuests =>
      _guests.where((g) => _selectedGuestIds.contains(g['id'].toString())).toList();

  Map<String, dynamic>? get _previewGuest {
    if (_selectedGuests.isNotEmpty) return _selectedGuests.first;
    if (_guests.isNotEmpty) return _guests.first;
    return null;
  }

  // ── lifecycle ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _whatsappNameCtrl.dispose();
    _whatsappDateCtrl.dispose();
    _whatsappStadiumCtrl.dispose();
    super.dispose();
  }

  // ── data ──────────────────────────────────────────────────────────────────
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final senders = await _inviteService.loadSenderIds(_channel);
      final template = await _inviteService.loadTemplateBody(widget.eventId, _channel);
      final eventData = await _inviteService.loadEventData(widget.eventId);
      final guestsResponse = await Supabase.instance.client
          .from('harusi_guests')
          .select(
              'id, name, phone, card_type, guest_token, harusi_sms_invite_logs(provider_status, error_message, created_at)')
          .eq('event_id', widget.eventId)
          .order('name');
      final guests = List<Map<String, dynamic>>.from(guestsResponse as List);
      if (!mounted) return;
      final stillValid = _selectedSenderId != null &&
          senders.any((s) => s.senderId == _selectedSenderId);
      setState(() {
        _senders = senders;
        _templateBody = template;
        _eventData = eventData;
        _guests = guests;
        _selectedSenderId = stillValid
            ? _selectedSenderId
            : (senders.isNotEmpty ? senders.first.senderId : null);
        if (_selectedGuestIds.isEmpty && guests.isNotEmpty) {
          for (final g in guests) {
            final status = _getInviteStatus(g);
            if (status == 'unsent' || status == 'failed') {
              _selectedGuestIds.add(g['id'].toString());
            }
          }
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _onChannelChanged(InviteChannel channel) async {
    if (_channel == channel) return;
    setState(() {
      _channel = channel;
      _selectedSenderId = null;
    });
    await _load();
  }

  void _openSmsEcard() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SmsEcardPage(
          eventId: widget.eventId,
          eventName: widget.eventName,
        ),
      ),
    ).then((_) => _load());
  }

  Future<void> _sendInvites() async {
    final senderId = _selectedSenderId;
    final template = _templateBody?.trim() ?? '';
    if (senderId == null || senderId.isEmpty) {
      harusiSnackBar(context, 'Chagua Sender ID ya ${_channel.label}.');
      return;
    }
    if (template.isEmpty) {
      harusiSnackBar(context, 'Unda template ya ${_channel.label} kwenye SMS E-Card kwanza.');
      return;
    }
    if (_selectedGuests.isEmpty) {
      harusiSnackBar(context, 'Chagua angalau mgeni mmoja.');
      return;
    }

    final selectedSender = _selectedSender;
    final senderLabel = selectedSender?.label;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Tuma ${_channel.label}?',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _dark)),
        content: Text(
          'Wageni: ${_selectedGuests.length}\nChannel: ${_channel.label}\nSender: $senderId${_channel == InviteChannel.whatsapp && senderLabel?.trim().isNotEmpty == true ? '\nTemplate: ${senderLabel!.trim()}' : ''}',
          style: const TextStyle(fontSize: 13, color: _muted, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ghairi', style: TextStyle(color: _muted)),
          ),
          _FilledButton(
            label: 'Tuma',
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _sending = true;
      _sendProgress = 0;
      _sendTotal = _selectedGuests.length;
    });
    var sent = 0;
    var failed = 0;
    try {
      if (_channel == InviteChannel.whatsapp && senderLabel?.trim().isEmpty == true) {
        harusiSnackBar(context,
            'Label ya Sender ID hii inahitaji template ya WhatsApp. Weka label katika harusi_sms_sender_ids.');
        setState(() {
          _sending = false;
        });
        return;
      }

      final results = await _inviteService.sendInvitesToGuests(
        eventId: widget.eventId,
        guests: _selectedGuests,
        channel: _channel,
        senderId: senderId,
        senderLabel: senderLabel,
        templateBody: template,
        whatsappTemplateName: senderLabel,
        whatsappSharedName: _channel == InviteChannel.whatsapp ? _whatsappNameCtrl.text.trim() : null,
        whatsappSharedDate: _channel == InviteChannel.whatsapp ? _whatsappDateCtrl.text.trim() : null,
        whatsappSharedStadium: _channel == InviteChannel.whatsapp ? _whatsappStadiumCtrl.text.trim() : null,
        onProgress: (done, total) {
          if (mounted) setState(() {
            _sendProgress = done;
            _sendTotal = total;
          });
        },
      );
      for (final r in results) {
        if (r.success) sent++; else failed++;
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Matokeo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _dark)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ResultRow(
                icon: Icons.check_circle_outline_rounded,
                color: _sentFg,
                label: 'Imefanikiwa: $sent',
              ),
              const SizedBox(height: 6),
              _ResultRow(
                icon: Icons.error_outline_rounded,
                color: _failedFg,
                label: 'Imeshindwa: $failed',
              ),
              if (failed > 0) ...[
                const SizedBox(height: 12),
                ...results.where((r) => !r.success).take(4).map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${r.guestName}: ${r.error}',
                        style: const TextStyle(fontSize: 12, color: _muted)),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Funga', style: TextStyle(color: _muted)),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      harusiSnackBar(context, 'Kosa: $error');
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _sendProgress = 0;
          _sendTotal = 0;
        });
        await _load();
      }
    }
  }

  // ── helpers ───────────────────────────────────────────────────────────────
  Map<String, dynamic>? _getLatestInviteLog(Map<String, dynamic> guest) {
    final logsList = guest['harusi_sms_invite_logs'];
    if (logsList == null || logsList is! List || logsList.isEmpty) return null;
    final list = List<Map<String, dynamic>>.from(logsList);
    list.sort((a, b) {
      final aTime = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
      final bTime = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
      return bTime.compareTo(aTime);
    });
    return list.first;
  }

  String _getInviteStatus(Map<String, dynamic> guest) {
    final log = _getLatestInviteLog(guest);
    if (log == null) return 'unsent';
    if (log['error_message'] != null && log['error_message'].toString().isNotEmpty) return 'failed';
    return 'sent';
  }

  // ── build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final template = _templateBody?.trim() ?? '';
    final previewGuest = _previewGuest ?? sampleGuestPreviewData();
    final overrides = _channel == InviteChannel.whatsapp
        ? {
            if (_whatsappNameCtrl.text.trim().isNotEmpty) 'name': _whatsappNameCtrl.text.trim(),
            if (_whatsappDateCtrl.text.trim().isNotEmpty) 'date': _whatsappDateCtrl.text.trim(),
            if (_whatsappStadiumCtrl.text.trim().isNotEmpty) 'stadium': _whatsappStadiumCtrl.text.trim(),
          }
        : null;

    final rendered = template.isEmpty
        ? ''
        : renderTemplate(
            template,
            previewGuest,
            eventData: _eventData,
            overrides: overrides,
          );

    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            if (_sending && _sendTotal > 0) _buildProgressBar(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: _gold))
                  : RefreshIndicator(
                      color: _gold,
                      onRefresh: _load,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                        children: [
                          if (_error != null) _buildError(),
                          const SizedBox(height: 16),
                          _buildChannelToggle(),
                          const SizedBox(height: 12),
                          _buildSenderCard(),
                          const SizedBox(height: 16),
                          if (_channel == InviteChannel.whatsapp) ...[
                            _buildWhatsappTemplateNameCard(),
                            const SizedBox(height: 16),
                            _buildWhatsappSharedFieldsCard(),
                            const SizedBox(height: 16),
                          ],
                          if (template.isEmpty)
                            _buildNoTemplateCard()
                          else ...[
                            _buildPreviewCard(rendered),
                            const SizedBox(height: 16),
                          ],
                          _buildGuestsHeader(),
                          const SizedBox(height: 10),
                          _buildSearchBar(),
                          const SizedBox(height: 10),
                          _buildFilterChips(),
                          const SizedBox(height: 12),
                          if (_filteredGuests.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Center(
                                child: Text('Hakuna wageni.',
                                    style: TextStyle(fontSize: 13, color: _muted)),
                              ),
                            )
                          else
                            ..._filteredGuests.map(_buildGuestTile),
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
          _IconBtn(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tuma mwaliko',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: _dark)),
                const SizedBox(height: 2),
                Text(widget.eventName,
                    style: const TextStyle(fontSize: 12, color: _muted),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _SendButton(loading: _sending, onTap: _loading ? null : _sendInvites),
        ],
      ),
    );
  }

  // ── progress bar ──────────────────────────────────────────────────────────
  Widget _buildProgressBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _sendTotal > 0 ? _sendProgress / _sendTotal : 0,
              minHeight: 5,
              backgroundColor: _border,
              valueColor: const AlwaysStoppedAnimation(_gold),
            ),
          ),
          const SizedBox(height: 5),
          Text('Inatuma $_sendProgress / $_sendTotal',
              style: const TextStyle(fontSize: 11, color: _muted)),
        ],
      ),
    );
  }

  // ── error ─────────────────────────────────────────────────────────────────
  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: _failedBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(_error!, style: const TextStyle(fontSize: 12, color: _failedFg)),
    );
  }

  // ── channel toggle ────────────────────────────────────────────────────────
  Widget _buildChannelToggle() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: Row(
        children: InviteChannel.values.map((ch) {
          final active = _channel == ch;
          final icon = ch == InviteChannel.sms ? Icons.sms_outlined : Icons.chat_outlined;
          return Expanded(
            child: GestureDetector(
              onTap: () => _onChannelChanged(ch),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: active ? _dark : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 15, color: active ? Colors.white : _dark),
                    const SizedBox(width: 6),
                    Text(
                      ch.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : _dark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── sender card ───────────────────────────────────────────────────────────
  Widget _buildSenderCard() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel('Sender ID'),
          const SizedBox(height: 10),
          if (_senders.isEmpty)
            Text(
              'Hakuna Sender ID ya ${_channel.label}. Ongeza kwenye Supabase.',
              style: const TextStyle(fontSize: 12, color: Colors.orange, height: 1.5),
            )
          else
            DropdownButtonFormField<String>(
              key: ValueKey('${_channel.dbValue}_$_selectedSenderId'),
              initialValue: _selectedSenderId,
              decoration: InputDecoration(
                filled: true,
                fillColor: _cream,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _border, width: 0.5),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _border, width: 0.5),
                ),
              ),
              style: const TextStyle(fontSize: 13, color: _dark),
              isExpanded: true,
              items: _senders
                  .map(
                    (s) => DropdownMenuItem(
                      value: s.senderId,
                      child: Text(_channel == InviteChannel.whatsapp ? s.senderId : s.displayLabel),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _selectedSenderId = v),
            ),
        ],
      ),
    );
  }

  Widget _buildWhatsappTemplateNameCard() {
    final templateName = _selectedSender?.label?.trim();
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel('WhatsApp Template'),
          const SizedBox(height: 10),
          Text(
            templateName?.isNotEmpty == true
                ? templateName!
                : 'Label ya WhatsApp sender hii inahifadhi template name. Weka label kwenye harusi_sms_sender_ids.',
            style: TextStyle(
              fontSize: 13,
              color: templateName?.isNotEmpty == true ? _dark : _muted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWhatsappSharedFieldsCard() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel('WhatsApp Shared Data'),
          const SizedBox(height: 10),
          TextField(
            controller: _whatsappNameCtrl,
            decoration: InputDecoration(
              hintText: 'Andika jina litakaloonekana kwa ujumbe wa WhatsApp',
              filled: true,
              fillColor: _cream,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
            ),
            style: const TextStyle(fontSize: 13, color: _dark),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _whatsappDateCtrl,
            decoration: InputDecoration(
              hintText: 'Andika tarehe ya tukio kwa ujumbe wa WhatsApp',
              filled: true,
              fillColor: _cream,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
            ),
            style: const TextStyle(fontSize: 13, color: _dark),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _whatsappStadiumCtrl,
            decoration: InputDecoration(
              hintText: 'Andika ukumbi wa tukio kwa ujumbe wa WhatsApp',
              filled: true,
              fillColor: _cream,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border, width: 0.5),
              ),
            ),
            style: const TextStyle(fontSize: 13, color: _dark),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  // ── no template card ──────────────────────────────────────────────────────
  Widget _buildNoTemplateCard() {
    return _Card(
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _gold.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.description_outlined, size: 24, color: _gold),
          ),
          const SizedBox(height: 14),
          Text('Hakuna template ya ${_channel.label}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _dark)),
          const SizedBox(height: 8),
          const Text(
            'Unda template kwenye SMS E-Card kisha urudi hapa kutuma.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: _FilledButton(label: 'Fungua SMS E-Card', onTap: _openSmsEcard),
          ),
        ],
      ),
    );
  }

  // ── preview card ──────────────────────────────────────────────────────────
  Widget _buildPreviewCard(String rendered) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _dark,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel('Mfano wa ujumbe', light: true),
          const SizedBox(height: 10),
          Text(rendered,
              style: const TextStyle(fontSize: 13, color: Colors.white, height: 1.6)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _openSmsEcard,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.edit_outlined, size: 13, color: _gold),
                SizedBox(width: 5),
                Text('Hariri template',
                    style: TextStyle(fontSize: 12, color: _gold, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── guests header ─────────────────────────────────────────────────────────
  Widget _buildGuestsHeader() {
    return Row(
      children: [
        Text(
          'Chagua wageni',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _dark),
        ),
        const SizedBox(width: 6),
        Text('${_selectedGuestIds.length} wamechaguliwa',
            style: const TextStyle(fontSize: 12, color: _muted)),
        const Spacer(),
        _TextBtn(
          label: 'Wote',
          onTap: () => setState(() {
            _selectedGuestIds.addAll(_filteredGuests.map((g) => g['id'].toString()));
          }),
        ),
        _TextBtn(
          label: 'Ondoa',
          onTap: () => setState(() {
            for (final g in _filteredGuests) {
              _selectedGuestIds.remove(g['id'].toString());
            }
          }),
        ),
      ],
    );
  }

  // ── search bar ────────────────────────────────────────────────────────────
  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border, width: 0.5),
      ),
      child: Row(
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 12),
            child: Icon(Icons.search_rounded, size: 18, color: _muted),
          ),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 13, color: _dark),
              decoration: const InputDecoration(
                hintText: 'Tafuta kwa jina au simu',
                hintStyle: TextStyle(fontSize: 13, color: _muted),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── filter chips ──────────────────────────────────────────────────────────
  Widget _buildFilterChips() {
    final filters = [
      ('all', 'Yote', _dark, _surface, _border),
      ('unsent', 'Haijatumwa', _unsentFg, _unsentBg, _unsentBg),
      ('sent', 'Imetumwa', _sentFg, _sentBg, _sentBg),
      ('failed', 'Imefeli', _failedFg, _failedBg, _failedBg),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.asMap().entries.map((entry) {
          final (value, label, fg, bg, border) = entry.value;
          final selected = _statusFilter == value;
          return Padding(
            padding: EdgeInsets.only(right: entry.key < filters.length - 1 ? 8 : 0),
            child: GestureDetector(
              onTap: () => setState(() => _statusFilter = value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: selected ? (value == 'all' ? _dark : bg) : _surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? (value == 'all' ? _dark : border) : _border,
                    width: 0.5,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: selected
                        ? (value == 'all' ? Colors.white : fg)
                        : _muted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── guest tile ────────────────────────────────────────────────────────────
  Widget _buildGuestTile(Map<String, dynamic> guest) {
    final id = guest['id'].toString();
    final selected = _selectedGuestIds.contains(id);
    final status = _getInviteStatus(guest);
    final latestLog = _getLatestInviteLog(guest);
    final cardLabel = cardTypeDisplayLabel(guest['card_type']?.toString());

    final (statusBg, statusFg, statusIcon, statusText) = switch (status) {
      'sent' => (_sentBg, _sentFg, Icons.check_circle_outline_rounded, 'Imetumwa'),
      'failed' => (_failedBg, _failedFg, Icons.error_outline_rounded, 'Imefeli'),
      _ => (_unsentBg, _unsentFg, Icons.access_time_rounded, 'Haijatumwa'),
    };

    return GestureDetector(
      onTap: () => setState(() {
        if (selected) {
          _selectedGuestIds.remove(id);
        } else {
          _selectedGuestIds.add(id);
        }
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _gold : _border,
            width: selected ? 1.5 : 0.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // checkbox
            Container(
              width: 18,
              height: 18,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: selected ? _dark : Colors.transparent,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: selected ? _dark : _border,
                  width: 1.5,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded, size: 12, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          guest['name']?.toString() ?? '—',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w500, color: _dark),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _StatusBadge(
                        label: statusText,
                        icon: statusIcon,
                        fg: statusFg,
                        bg: statusBg,
                      ),
                      const SizedBox(width: 6),
                      _GoldBadge(label: cardLabel),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    guest['phone']?.toString() ?? '—',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  if (status == 'failed' &&
                      latestLog != null &&
                      latestLog['error_message'] != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      latestLog['error_message'].toString(),
                      style: const TextStyle(
                          fontSize: 11, color: _failedFg, fontWeight: FontWeight.w500),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Shared small widgets ──────────────────────────────────────────────────

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEDE8E3), width: 0.5),
        ),
        child: child,
      );
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final bool light;
  const _SectionLabel(this.text, {this.light = false});

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: light ? const Color(0xFFC9A96E) : const Color(0xFF9A8C84),
          letterSpacing: 0.7,
        ),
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
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFEDE8E3), width: 0.5),
          ),
          child: Icon(icon, size: 15, color: const Color(0xFF1A1410)),
        ),
      );
}

class _SendButton extends StatelessWidget {
  final bool loading;
  final VoidCallback? onTap;
  const _SendButton({required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: onTap == null
                ? const Color(0xFF1A1410).withOpacity(0.4)
                : const Color(0xFF1A1410),
            borderRadius: BorderRadius.circular(10),
          ),
          child: loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.send_rounded, size: 14, color: Colors.white),
                    SizedBox(width: 6),
                    Text('Tuma',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.white)),
                  ],
                ),
        ),
      );
}

class _FilledButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _FilledButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1410),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white)),
        ),
      );
}

class _TextBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _TextBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFFC9A96E))),
        ),
      );
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color fg;
  final Color bg;
  const _StatusBadge(
      {required this.label, required this.icon, required this.fg, required this.bg});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 10, color: fg),
            const SizedBox(width: 3),
            Text(label,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: fg)),
          ],
        ),
      );
}

class _GoldBadge extends StatelessWidget {
  final String label;
  const _GoldBadge({required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFC9A96E).withOpacity(0.13),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: Color(0xFF854F0B)),
        ),
      );
}

class _ResultRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  const _ResultRow({required this.icon, required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: color)),
        ],
      );
}