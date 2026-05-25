import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/harusi_ui.dart';
import '../utils/sms_template_renderer.dart';
import '../services/sms_invite_service.dart';
import '../widgets/sms_ecard_preview.dart';
import 'send_invite_page.dart';

class SmsEcardPage extends StatefulWidget {
  final String eventId;
  final String eventName;

  const SmsEcardPage({
    this.eventId = '',
    this.eventName = 'Tukio lako',
    super.key,
  });

  @override
  State<SmsEcardPage> createState() => _SmsEcardPageState();
}

class _SmsEcardPageState extends State<SmsEcardPage> {
  final _templateCtrl = TextEditingController();
  final _templateFocus = FocusNode();
  final _inviteService = SmsInviteService();

  InviteChannel _activeTemplateChannel = InviteChannel.sms;
  String _smsTemplateBody = SmsTemplatePlaceholders.defaultTemplate;
  String _whatsappTemplateBody = SmsTemplatePlaceholders.defaultWhatsappTemplate;
  Map<String, dynamic>? _eventData;

  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _templateId;
  Map<String, dynamic> _previewGuest = sampleGuestPreviewData();
  List<Map<String, dynamic>> _guests = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _templateCtrl.dispose();
    _templateFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.eventId.isEmpty) {
      setState(() {
        _error = 'Tukio halikutambulika. Rejea ukurasa wa tukio tena.';
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;

      final eventData = await _inviteService.loadEventData(widget.eventId);
      final templateBodies = await _inviteService.loadTemplateBodies(widget.eventId);

      final guestsResponse = await client
          .from('harusi_guests')
          .select('name, card_type, guest_token')
          .eq('event_id', widget.eventId)
          .order('name')
          .limit(20);

      final guests = List<Map<String, dynamic>>.from(guestsResponse as List);

      if (!mounted) return;
      _templateId = templateBodies['id']?.toString();
      _smsTemplateBody = templateBodies['sms']?.toString() ?? SmsTemplatePlaceholders.defaultTemplate;
      _whatsappTemplateBody = SmsTemplatePlaceholders.defaultWhatsappTemplate;
      _templateCtrl.text = _activeTemplateChannel == InviteChannel.whatsapp
          ? SmsTemplatePlaceholders.defaultWhatsappTemplate
          : _smsTemplateBody;

      setState(() {
        _eventData = eventData;
        _guests = guests;
        _previewGuest = guests.isNotEmpty ? guests.first : sampleGuestPreviewData();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _smsTemplateBody = SmsTemplatePlaceholders.defaultTemplate;
        _whatsappTemplateBody = SmsTemplatePlaceholders.defaultWhatsappTemplate;
        _templateCtrl.text = _activeTemplateChannel == InviteChannel.whatsapp
            ? _whatsappTemplateBody
            : _smsTemplateBody;
        _loading = false;
      });
    }
  }

  void _insertPlaceholder(String token) {
    final text = _templateCtrl.text;
    final selection = _templateCtrl.selection;
    final offset = selection.isValid ? selection.start : text.length;
    final newText = text.replaceRange(
      offset,
      selection.isValid ? selection.end : offset,
      token,
    );

    _templateCtrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: offset + token.length),
    );
    _templateFocus.requestFocus();
    setState(() {});
  }

  void _setActiveTemplateChannel(InviteChannel channel) {
    if (_activeTemplateChannel == channel) return;
    if (_activeTemplateChannel == InviteChannel.sms) {
      _smsTemplateBody = _templateCtrl.text;
    }
    setState(() {
      _activeTemplateChannel = channel;
      _templateCtrl.text = channel == InviteChannel.whatsapp
          ? SmsTemplatePlaceholders.defaultWhatsappTemplate
          : _smsTemplateBody;
    });
  }

  Future<void> _saveTemplate() async {
    if (_activeTemplateChannel == InviteChannel.whatsapp) {
      harusiSnackBar(context, 'WhatsApp template ni hardcoded na haihifadhiwi kwenye DB.');
      return;
    }

    final body = _templateCtrl.text.trim();
    if (body.isEmpty) {
      harusiSnackBar(context, 'Andika template kwanza.');
      return;
    }

    _smsTemplateBody = body;
    setState(() => _saving = true);

    try {
      final payload = {
        'event_id': widget.eventId,
        'template_body': _smsTemplateBody,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (_templateId != null) {
        await Supabase.instance.client
            .from('harusi_sms_templates')
            .update(payload)
            .eq('id', _templateId!);
      } else {
        final inserted = await Supabase.instance.client
            .from('harusi_sms_templates')
            .insert(payload)
            .select()
            .single();
        _templateId = inserted['id']?.toString();
      }

      if (!mounted) return;
      harusiSnackBar(context, 'Template imehifadhiwa.');
    } catch (error) {
      if (!mounted) return;
      harusiSnackBar(context, 'Kosa: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openSendInvite() {
    if (widget.eventId.isEmpty) {
      harusiSnackBar(context, 'Tukio halikutambulika. Huwezi kutuma mwaliko sasa.');
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SendInvitePage(
          eventId: widget.eventId,
          eventName: widget.eventName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rendered = renderTemplate(_templateCtrl.text, _previewGuest, eventData: _eventData);

    return Scaffold(
      backgroundColor: HarusiColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
              child: HarusiPageHeader(
                title: 'SMS E-Card',
                subtitle: 'Unda template ya mwaliko kwa ${widget.eventName}',
                trailing: HarusiPrimaryButton(
                  label: 'Hifadhi',
                  loading: _saving,
                  onPressed: (!_loading && _activeTemplateChannel == InviteChannel.sms)
                      ? _saveTemplate
                      : null,
                  icon: Icons.save_outlined,
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: HarusiColors.gold))
                  : RefreshIndicator(
                      color: HarusiColors.gold,
                      onRefresh: _load,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_error != null) _buildErrorBanner(),
                            SmsEcardPreview(
                              eventName: widget.eventName,
                              guest: _previewGuest,
                              renderedMessage: rendered,
                            ),
                            if (_guests.length > 1) ...[
                              const SizedBox(height: 12),
                              _buildGuestChips(),
                            ],
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('SMS'),
                                    selected: _activeTemplateChannel == InviteChannel.sms,
                                    onSelected: (_) => _setActiveTemplateChannel(InviteChannel.sms),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('WhatsApp'),
                                    selected: _activeTemplateChannel == InviteChannel.whatsapp,
                                    onSelected: (_) => _setActiveTemplateChannel(InviteChannel.whatsapp),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            HarusiCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const HarusiSectionTitle(
                                    title: 'Vipengele vya mgeni',
                                    hint: 'Bonyeza kuingiza kwenye template.',
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: SmsTemplatePlaceholders.all.map((p) {
                                      return ActionChip(
                                        avatar: const Icon(Icons.add, size: 16, color: HarusiColors.dark),
                                        label: Text(p.label),
                                        onPressed: () => _insertPlaceholder(p.token),
                                        backgroundColor: HarusiColors.cream,
                                        side: const BorderSide(color: HarusiColors.border),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            HarusiCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(18, 18, 18, 0),
                                    child: HarusiSectionTitle(title: 'Template ya ${_activeTemplateChannel.label}'),
                                  ),
                                  TextField(
                                    controller: _templateCtrl,
                                    focusNode: _templateFocus,
                                    onChanged: (_) => setState(() {}),
                                    maxLines: 8,
                                    minLines: 6,
                                    style: const TextStyle(fontSize: 14, height: 1.5, color: HarusiColors.dark),
                                    decoration: const InputDecoration(
                                      hintText: 'Andika ujumbe wa SMS hapa...',
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.all(18),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            HarusiCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Ujumbe uliojazwa',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: HarusiColors.dark,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(
                                    rendered,
                                    style: const TextStyle(fontSize: 13, color: HarusiColors.dark, height: 1.5),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      TextButton.icon(
                                        onPressed: () {
                                          Clipboard.setData(ClipboardData(text: rendered));
                                          harusiSnackBar(context, 'Ujumbe umenakiliwa.');
                                        },
                                        icon: const Icon(Icons.copy, size: 16),
                                        label: const Text('Nakili'),
                                      ),
                                      const Spacer(),
                                      TextButton.icon(
                                        onPressed: _openSendInvite,
                                        icon: const Icon(Icons.send_outlined, size: 16),
                                        label: const Text('Tuma mwaliko'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _openSendInvite,
                                icon: const Icon(Icons.sms_outlined),
                                label: const Text('Endelea — Send Invite'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: HarusiColors.dark,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  side: const BorderSide(color: HarusiColors.border),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Text(
        'Hakikisha jedwali harusi_sms_templates lipo kwenye Supabase.\n$_error',
        style: TextStyle(fontSize: 12, color: Colors.red.shade800, height: 1.4),
      ),
    );
  }

  Widget _buildGuestChips() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _guests.length.clamp(0, 12),
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final guest = _guests[index];
          final selected = _previewGuest['guest_token'] == guest['guest_token'];
          return ChoiceChip(
            label: Text(guest['name']?.toString() ?? 'Mgeni'),
            selected: selected,
            onSelected: (_) => setState(() => _previewGuest = guest),
            selectedColor: HarusiColors.gold,
            labelStyle: TextStyle(
              fontSize: 12,
              color: selected ? Colors.white : HarusiColors.dark,
            ),
          );
        },
      ),
    );
  }
}
