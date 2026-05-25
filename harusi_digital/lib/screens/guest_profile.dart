import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/sms_invite_service.dart';
import '../utils/csv_guest_parser.dart';
import '../utils/guest_check_in_parser.dart';

class GuestProfilePage extends StatefulWidget {
  final String guestId;
  final String eventId;
  final String baseQrUrl;

  const GuestProfilePage({
    required this.guestId,
    required this.eventId,
    required this.baseQrUrl,
    super.key,
  });

  @override
  State<GuestProfilePage> createState() => _GuestProfilePageState();
}

class _GuestProfilePageState extends State<GuestProfilePage> {
  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _muted = Color(0xFF7A6A60);

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = true;
  bool _submitting = false;
  bool _sendingSms = false;
  String? _error;
  String _cardType = 'single';
  Map<String, dynamic>? _guest;
  final _inviteService = SmsInviteService();

  @override
  void initState() {
    super.initState();
    _loadGuest();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGuest() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await Supabase.instance.client
          .from('harusi_guests')
          .select('*, harusi_sms_invite_logs(provider_status, error_message, created_at)')
          .eq('id', widget.guestId)
          .single();

      final guest = Map<String, dynamic>.from(response);
      _nameCtrl.text = guest['name']?.toString() ?? '';
      _phoneCtrl.text = guest['phone']?.toString() ?? '';
      _emailCtrl.text = guest['email']?.toString() ?? '';
      _cardType = guest['card_type']?.toString() ?? 'single';

      setState(() {
        _guest = guest;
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

  String _getInviteStatusText(Map<String, dynamic> guest) {
    final status = _getInviteStatus(guest);
    final latestLog = _getLatestInviteLog(guest);
    if (status == 'sent') {
      return 'Umetumwa ✓';
    } else if (status == 'failed') {
      return 'Imefeli ✗${latestLog?['error_message'] != null ? ' (${latestLog!['error_message']})' : ''}';
    } else {
      return 'Haijatumwa';
    }
  }

  Future<void> _saveGuest(BuildContext dialogContext) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    final messenger = ScaffoldMessenger.of(context);
    final email = _emailCtrl.text.trim();

    try {
      await Supabase.instance.client.from('harusi_guests').update({
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'email': email.isEmpty ? null : email,
        'card_type': _cardType,
      }).eq('id', widget.guestId);

      if (!mounted) return;
      Navigator.pop(dialogContext);
      await _loadGuest();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Kosa: ${error.toString()}'), backgroundColor: _dark),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<InviteChannel?> _pickChannel() async {
    return showDialog<InviteChannel>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chagua channel'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: InviteChannel.values.map((channel) {
            return ListTile(
              title: Text(channel.label),
              onTap: () => Navigator.pop(context, channel),
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<String?> _pickSenderId(List<SmsSenderOption> senders) async {
    if (senders.isEmpty) return null;
    if (senders.length == 1) return senders.first.senderId;

    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chagua Sender ID'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: senders.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final sender = senders[index];
              return ListTile(
                title: Text(sender.displayLabel),
                onTap: () => Navigator.pop(context, sender.senderId),
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ghairi')),
        ],
      ),
    );
  }

  Future<void> _sendSmsInvite() async {
    final guest = _guest;
    if (guest == null) return;

    setState(() => _sendingSms = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final channel = await _pickChannel();
      if (channel == null || !mounted) return;

      final senders = await _inviteService.loadSenderIds(channel);
      final template = await _inviteService.loadTemplateBody(widget.eventId, channel);

      if (senders.isEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Hakuna Sender ID ya ${channel.label} kwenye database.'),
            backgroundColor: _dark,
          ),
        );
        return;
      }

      final senderId = await _pickSenderId(senders);
      if (senderId == null || !mounted) return;

      if (template == null || template.trim().isEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Unda template ya ${channel.label} kwenye SMS E-Card kwanza.'),
            backgroundColor: _dark,
          ),
        );
        return;
      }

      final senderLabel = senders
          .firstWhere((s) => s.senderId == senderId, orElse: () => SmsSenderOption(id: '', senderId: senderId, channel: channel))
          .label;

      final result = await _inviteService.sendInviteToGuest(
        eventId: widget.eventId,
        guest: guest,
        channel: channel,
        senderId: senderId,
        senderLabel: senderLabel,
        templateBody: template,
        whatsappTemplateName: channel == InviteChannel.whatsapp ? senderLabel : null,
      );

      if (!mounted) return;

      if (result.success) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('SMS imetumwa. ID: ${result.messageId}'),
            backgroundColor: _dark,
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text('Imeshindwa: ${result.error}'), backgroundColor: _dark),
        );
      }
      await _loadGuest();
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Kosa: $error'), backgroundColor: _dark),
      );
    } finally {
      if (mounted) setState(() => _sendingSms = false);
    }
  }

  Future<void> _deleteGuest() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Futa mgeni?'),
        content: const Text('Hatua hii haiwezi kutenduliwa.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ghairi')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Futa'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await Supabase.instance.client.from('harusi_guests').delete().eq('id', widget.guestId);
      if (!mounted) return;
      navigator.pop(true);
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Kosa kuondoa mgeni: ${error.toString()}'), backgroundColor: _dark),
      );
    }
  }

  Future<void> _showEditForm() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hariri Mgeni'),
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
                    if (value == null || value.trim().isEmpty) return 'Andika jina';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Simu (anza 255)'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return 'Weka nambari ya simu';
                    final phone = value.trim();
                    if (!phone.startsWith('255')) return 'Simu inapaswa kuanza na 255';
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
                    DropdownMenuItem(value: 'single', child: Text('Single (S)')),
                    DropdownMenuItem(value: 'double', child: Text('Double (D)')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _cardType = value);
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Funga')),
          ElevatedButton(
            onPressed: _submitting ? null : () => _saveGuest(dialogContext),
            style: ElevatedButton.styleFrom(backgroundColor: _dark),
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Hifadhi'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guest = _guest;
    final cardLabel = cardTypeDisplayLabel(guest?['card_type']?.toString());
    final qrCode = guest?['qr_code']?.toString() ?? '';

    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10),
                        ],
                      ),
                      child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: _dark),
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'Wasifu wa Mgeni',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _dark),
                    ),
                  ),
                  if (guest != null)
                    Text(
                      cardLabel,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _gold),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                        : guest == null
                            ? const Center(child: Text('Mgeni hapatikani.'))
                            : SingleChildScrollView(
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: const Color(0xFFE8DDD5)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        guest['name']?.toString() ?? '-',
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                          color: _dark,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _infoRow('Simu', guest['phone']?.toString() ?? '-'),
                                      if (guest['email'] != null && guest['email'].toString().isNotEmpty)
                                        _infoRow('Email', guest['email'].toString()),
                                      _infoRow('Kadi', cardLabel),
                                      _infoRow(
                                        'Check In',
                                        guestIsCheckedIn(guest) ? 'Amecheck-in ✓' : 'Bado hajaingia',
                                      ),
                                      _infoRow('Mwaliko', _getInviteStatusText(guest)),
                                      if (guest['guest_token'] != null)
                                        _infoRow('Kodi', guest['guest_token'].toString()),
                                      const SizedBox(height: 20),
                                      if (qrCode.isNotEmpty)
                                        Center(
                                          child: QrImageView(
                                            data: qrCode,
                                            version: QrVersions.auto,
                                            size: 180,
                                            gapless: false,
                                            eyeStyle: const QrEyeStyle(
                                              eyeShape: QrEyeShape.square,
                                              color: _dark,
                                            ),
                                            dataModuleStyle: const QrDataModuleStyle(
                                              dataModuleShape: QrDataModuleShape.square,
                                              color: _dark,
                                            ),
                                          ),
                                        )
                                      else
                                        const Text(
                                          'Hakuna QR code.',
                                          style: TextStyle(fontSize: 12, color: _muted),
                                        ),
                                      const SizedBox(height: 24),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton.icon(
                                          onPressed: _sendingSms ? null : _sendSmsInvite,
                                          icon: _sendingSms
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const Icon(Icons.sms_outlined, size: 18),
                                          label: Text(_sendingSms
                                              ? 'Inatuma...'
                                              : (_getInviteStatus(guest) != 'unsent'
                                                  ? 'Tuma tena mwaliko'
                                                  : 'Tuma mwaliko')),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: _dark,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(vertical: 12),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: _showEditForm,
                                              icon: const Icon(Icons.edit_outlined, size: 18),
                                              label: const Text('Hariri'),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: _deleteGuest,
                                              icon: const Icon(Icons.delete_outline, size: 18),
                                              label: const Text('Futa'),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: Colors.redAccent,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(label, style: const TextStyle(fontSize: 13, color: _muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _dark),
            ),
          ),
        ],
      ),
    );
  }
}
