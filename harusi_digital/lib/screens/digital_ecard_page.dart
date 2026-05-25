import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class DigitalEcardPage extends StatefulWidget {
  final String eventId;
  final String eventName;

  const DigitalEcardPage({required this.eventId, required this.eventName, super.key});

  @override
  State<DigitalEcardPage> createState() => _DigitalEcardPageState();
}

class _DigitalEcardPageState extends State<DigitalEcardPage> {
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _muted = Color(0xFF7A6A60);

  File? _bgFile;
  String? _bgUrl;
  Uint8List? _bgBytes;
  Size? _bgImageSize;

  // QR position/scale (normalized 0..1 for x/y relative to preview)
  double _qrX = 0.7;
  double _qrY = 0.7;
  double _qrScale = 0.25; // fraction of width

  bool _saving = false;
  bool _loadingGuests = false;
  String? _generatingGuestId;
  List<Map<String, dynamic>> _guests = [];
  Map<String, dynamic> _guestEcardByGuest = {};

  Future<void> _pickBackground() async {
    final res = await FilePicker.pickFiles(type: FileType.image, withData: true);
    if (res == null || res.files.isEmpty) return;
    final filePath = res.files.single.path;
    final bytes = res.files.single.bytes ?? (filePath != null ? await File(filePath).readAsBytes() : null);
    if (bytes == null) return;

    // decode image size
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final ui.Image img = frame.image;
    final imgSize = Size(img.width.toDouble(), img.height.toDouble());

    setState(() {
      _bgFile = filePath != null ? File(filePath) : null;
      _bgUrl = null;
      _bgBytes = bytes;
      _bgImageSize = imgSize;
    });
  }

  Future<void> _saveTemplate() async {
    if (_bgFile == null && (_bgUrl == null || _bgUrl!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chagua picha ya kadi kwanza.')));
      return;
    }

    setState(() => _saving = true);

    try {
      final client = Supabase.instance.client;
      String? imagePath;

      if (_bgFile != null) {
        final bytes = await _bgFile!.readAsBytes();
        final filename = 'ecards/${widget.eventId}_${DateTime.now().millisecondsSinceEpoch}.png';
        final storage = client.storage.from('ecards');
        await storage.uploadBinary(filename, bytes, fileOptions: const FileOptions(contentType: 'image/png'));
        final publicUrl = storage.getPublicUrl(filename);
        imagePath = publicUrl;
      } else if (_bgUrl != null) {
        imagePath = _bgUrl;
      }

      final payload = {
        'event_id': widget.eventId,
        'image_url': imagePath,
        'qr_x': _qrX,
        'qr_y': _qrY,
        'qr_scale': _qrScale,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      await client.from('harusi_ecard_templates').upsert(payload, onConflict: 'event_id');

      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('E-card imehifadhiwa.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kosa: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadTemplate(), _loadGuests()]);
  }

  Future<void> _loadTemplate() async {
    if (widget.eventId.isEmpty) return;
    try {
      final client = Supabase.instance.client;
      final resp = await client.from('harusi_ecard_templates').select().eq('event_id', widget.eventId).maybeSingle();
      if (resp == null) return;
      final row = Map<String, dynamic>.from(resp as Map);

      final imageUrl = row['image_url'] as String?;
      final qrX = row['qr_x'];
      final qrY = row['qr_y'];
      final qrScale = row['qr_scale'];

      if (mounted) setState(() {
        _bgUrl = imageUrl;
        _qrX = qrX != null ? (qrX as num).toDouble() : _qrX;
        _qrY = qrY != null ? (qrY as num).toDouble() : _qrY;
        _qrScale = qrScale != null ? (qrScale as num).toDouble() : _qrScale;
      });

      if (imageUrl != null && imageUrl.isNotEmpty) {
        try {
          final r = await http.get(Uri.parse(imageUrl));
          if (r.statusCode == 200) {
            final bytes = r.bodyBytes;
            final codec = await ui.instantiateImageCodec(bytes);
            final frame = await codec.getNextFrame();
            final ui.Image img = frame.image;
            final imgSize = Size(img.width.toDouble(), img.height.toDouble());
            if (mounted) setState(() {
              _bgBytes = bytes;
              _bgImageSize = imgSize;
              _bgFile = null;
            });
          }
        } catch (e) {
          // ignore image fetch errors
        }
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _loadGuests() async {
    if (widget.eventId.isEmpty) return;
    setState(() => _loadingGuests = true);
    try {
      final client = Supabase.instance.client;
      final guestsResponse = await client
          .from('harusi_guests')
          .select('id, name, guest_token, qr_code')
          .eq('event_id', widget.eventId)
          .order('name');
      final ecardResponse = await client
          .from('harusi_guest_ecards')
          .select('guest_id, storage_path, public_url, generated_at, updated_at')
          .eq('event_id', widget.eventId);

      final guests = List<Map<String, dynamic>>.from(guestsResponse as List);
      final ecards = List<Map<String, dynamic>>.from(ecardResponse as List);
      final guestEcardByGuest = <String, dynamic>{};
      for (final row in ecards) {
        final guestId = row['guest_id']?.toString();
        if (guestId != null && guestId.isNotEmpty) {
          guestEcardByGuest[guestId] = row;
        }
      }

      if (mounted) setState(() {
        _guests = guests;
        _guestEcardByGuest = guestEcardByGuest;
      });
    } catch (e) {
      // ignore
    } finally {
      if (mounted) setState(() => _loadingGuests = false);
    }
  }

  String _buildGuestCardLink(Map<String, dynamic> guest) {
    final guestId = guest['id']?.toString();
    String? publicUrl;
    if (guestId != null && guestId.isNotEmpty) {
      final ecard = _guestEcardByGuest[guestId];
      if (ecard is Map<String, dynamic>) {
        publicUrl = ecard['public_url']?.toString();
      }
    }
    publicUrl ??= guest['public_url']?.toString();
    if (publicUrl != null && publicUrl.trim().isNotEmpty) return publicUrl.trim();

    final rawToken = guest['guest_token']?.toString().trim().isNotEmpty == true
        ? guest['guest_token']?.toString().trim()
        : guest['qr_code']?.toString().trim();
    final raw = rawToken ?? '';
    if (raw.isEmpty) return '';
    if (raw.toLowerCase().startsWith('http')) return raw;
    return 'https://harusi.digital/invite/$raw';
  }

  Future<String> _shortenUrl(String longUrl) async {
    try {
      final uri = Uri.parse('https://tinyurl.com/api-create.php?url=${Uri.encodeComponent(longUrl)}');
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final shortUrl = response.body.trim();
        if (shortUrl.startsWith('http')) {
          return shortUrl;
        }
      }
    } catch (_) {
      // ignore
    }
    return longUrl;
  }

  Future<ui.Image?> _decodeBackgroundImage() async {
    if (_bgBytes == null) {
      if (_bgUrl == null || _bgUrl!.isEmpty) return null;
      try {
        final response = await http.get(Uri.parse(_bgUrl!));
        if (response.statusCode == 200) {
          _bgBytes = response.bodyBytes;
        }
      } catch (_) {
        return null;
      }
    }

    if (_bgBytes == null) return null;
    final codec = await ui.instantiateImageCodec(_bgBytes!);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  Future<Uint8List?> _renderGuestEcardBytes(Map<String, dynamic> guest) async {
    final image = await _decodeBackgroundImage();
    if (image == null) return null;

    final width = image.width.toDouble();
    final height = image.height.toDouble();
    if (width <= 0 || height <= 0) return null;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
    final paint = Paint();
    canvas.drawImage(image, Offset.zero, paint);

    final token = guest['guest_token']?.toString() ?? guest['qr_code']?.toString() ?? '';
    final trimmed = token.trim();
    if (trimmed.isEmpty) return null;
    final qrValue = trimmed.toLowerCase().startsWith('http') ? trimmed : 'https://harusi.digital/invite/$trimmed';

    final qrSize = max(24.0, min(width, width * _qrScale));
    final availableW = max(0.0, width - qrSize);
    final availableH = max(0.0, height - qrSize);
    final qrLeft = (_qrX * availableW).clamp(0.0, availableW);
    final qrTop = (_qrY * availableH).clamp(0.0, availableH);

    canvas.save();
    canvas.translate(qrLeft, qrTop);
    canvas.drawRect(Rect.fromLTWH(0, 0, qrSize, qrSize), Paint()..color = Colors.white);
    final qrPainter = QrPainter(
      data: qrValue,
      version: QrVersions.auto,
      gapless: false,
      color: Colors.black,
      emptyColor: Colors.white,
    );
    qrPainter.paint(canvas, Size(qrSize, qrSize));
    canvas.restore();

    // Do not draw the public URL text on the image - the public_url is saved and used
    // in SMS messages. The QR encodes the invite route for scanning.

    final picture = recorder.endRecording();
    final img = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<void> _generateGuestEcard(Map<String, dynamic> guest) async {
    final guestId = guest['id']?.toString();
    if (guestId == null || guestId.isEmpty) return;
    if (_bgBytes == null && (_bgUrl == null || _bgUrl!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chagua template ya kadi kwanza.')));
      return;
    }

    setState(() => _generatingGuestId = guestId);
    try {
      final bytes = await _renderGuestEcardBytes(guest);
      if (bytes == null) {
        throw Exception('Haikuweza kuunda e-card ya mgeni. Hakikisha picha ya kadi imechaguliwa na guest_token/qr_code zimetolewa.');
      }

      final client = Supabase.instance.client;
      final filename = 'ecards/${widget.eventId}/${guestId}_${DateTime.now().millisecondsSinceEpoch}.png';
      final storage = client.storage.from('ecards');
      await storage.uploadBinary(filename, bytes, fileOptions: const FileOptions(contentType: 'image/png'));
      final publicUrl = storage.getPublicUrl(filename);

      final token = guest['guest_token']?.toString() ?? guest['qr_code']?.toString() ?? '';
      final trimmed = token.trim();
      final qrValue = trimmed.isEmpty ? '' : (trimmed.toLowerCase().startsWith('http') ? trimmed : 'https://harusi.digital/invite/$trimmed');

      final payload = {
        'event_id': widget.eventId,
        'guest_id': guestId,
        'storage_path': filename,
        'public_url': publicUrl,
        'qr_value': qrValue,
        'generated_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      await client.from('harusi_guest_ecards').upsert(payload, onConflict: 'guest_id,event_id');
      await _loadGuests();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('E-card ya mgeni imeundwa.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kosa: $e')));
    } finally {
      if (mounted) setState(() => _generatingGuestId = null);
    }
  }

  Future<void> _generateAllGuestEcards() async {
    if (_guests.isEmpty) return;
    for (final guest in _guests) {
      await _generateGuestEcard(guest);
    }
  }

  Future<void> _showFullScreenPreview() async {
    if (_bgBytes == null && (_bgUrl == null || _bgUrl!.isEmpty)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chagua template ya kadi kwanza.')));
      }
      return;
    }

    await Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => _FullScreenEcardPreview(
        eventId: widget.eventId,
        bgBytes: _bgBytes,
        bgUrl: _bgUrl,
        bgImageSize: _bgImageSize,
        qrX: _qrX,
        qrY: _qrY,
        qrScale: _qrScale,
        onUpdate: (x, y, scale) {
          if (!mounted) return;
          setState(() {
            _qrX = x;
            _qrY = y;
            _qrScale = scale;
          });
        },
      ),
    ));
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
                      children: const [
                        Text(
                          'Digital E-Card',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _dark),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Onyesha mwaliko wa kidijitali kwa wageni.',
                          style: TextStyle(fontSize: 12, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Title
              Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.eventName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _dark)),
              ),
              const SizedBox(height: 12),

              // Preview area
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Digital E-Card Preview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _dark)),
                    const SizedBox(height: 12),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE8DDD5)),
                        ),
                        child: LayoutBuilder(builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final h = constraints.maxHeight;
                          if (w <= 0 || h <= 0) return const SizedBox();
                          final qrSize = max(48.0, min(w, w * _qrScale));
                          final availableW = max(0.0, w - qrSize);
                          final availableH = max(0.0, h - qrSize);
                          final left = (_qrX * availableW).clamp(0.0, availableW);
                          final top = (_qrY * availableH).clamp(0.0, availableH);

                          // If we know the image's intrinsic size, render it centered at correct aspect
                          if (_bgImageSize != null) {
                            final imgW = _bgImageSize!.width;
                            final imgH = _bgImageSize!.height;
                            final imgAspect = imgW / imgH;
                            final containerAspect = w / h;

                            double displayW, displayH;
                            if (imgAspect > containerAspect) {
                              displayW = w;
                              displayH = w / imgAspect;
                            } else {
                              displayH = h;
                              displayW = h * imgAspect;
                            }

                            final imgLeft = ((w - displayW) / 2).clamp(0.0, w);
                            final imgTop = ((h - displayH) / 2).clamp(0.0, h);

                            final qrSizeImg = max(48.0, min(displayW, displayW * _qrScale));
                            final availableDisplayW = max(0.0, displayW - qrSizeImg);
                            final availableDisplayH = max(0.0, displayH - qrSizeImg);
                            final qrLeft = imgLeft + (_qrX * availableDisplayW).clamp(0.0, availableDisplayW);
                            final qrTop = imgTop + (_qrY * availableDisplayH).clamp(0.0, availableDisplayH);

                            return Stack(
                              children: [
                                Positioned(
                                  left: imgLeft,
                                  top: imgTop,
                                  width: displayW,
                                  height: displayH,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: _bgBytes != null
                                ? Image.memory(
                                    _bgBytes!,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                  )
                                : (_bgUrl != null
                                    ? Image.network(
                                        _bgUrl!,
                                        fit: BoxFit.contain,
                                        filterQuality: FilterQuality.high,
                                      )
                                    : const SizedBox()),
                                  ),
                                ),

                                Positioned(
                                  left: qrLeft,
                                  top: qrTop,
                                  width: qrSizeImg,
                                  height: qrSizeImg,
                                  child: GestureDetector(
                                    onPanUpdate: (d) {
                                      setState(() {
                                        final relX = ((qrLeft - imgLeft) + d.delta.dx) / (displayW - qrSizeImg);
                                        final relY = ((qrTop - imgTop) + d.delta.dy) / (displayH - qrSizeImg);
                                        _qrX = relX.clamp(0.0, 1.0);
                                        _qrY = relY.clamp(0.0, 1.0);
                                      });
                                    },
                                    child: Container(
                                      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.white, width: 2), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 6)]),
                                      child: QrImageView(
                                        data: 'https://harusi.digital/invite/${widget.eventId}',
                                        version: QrVersions.auto,
                                        gapless: false,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }

                          // Fallback: use full area when image size unknown
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              if (_bgFile != null)
                                ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.file(_bgFile!, fit: BoxFit.contain, filterQuality: FilterQuality.high))
                              else if (_bgUrl != null)
                                ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(_bgUrl!, fit: BoxFit.contain, filterQuality: FilterQuality.high))
                              else
                                const Center(child: Text('Hakuna picha ya kadi. Chagua picha ili kuanza.', style: TextStyle(color: Colors.black54))),

                              Positioned(
                                left: left,
                                top: top,
                                width: qrSize,
                                height: qrSize,
                                child: GestureDetector(
                                  onPanUpdate: (d) {
                                    setState(() {
                                      _qrX = ((_qrX * (w - qrSize) + d.delta.dx) / (w - qrSize)).clamp(0.0, 1.0);
                                      _qrY = ((_qrY * (h - qrSize) + d.delta.dy) / (h - qrSize)).clamp(0.0, 1.0);
                                    });
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.white, width: 2), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 6)]),
                                    child: QrImageView(
                                      data: 'https://harusi.digital/invite/${widget.eventId}',
                                      version: QrVersions.auto,
                                      gapless: false,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),

                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _showFullScreenPreview,
                        icon: const Icon(Icons.open_in_full_rounded),
                        label: const Text('Full screen preview'),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Guest digital e-card generation
                    if (_loadingGuests)
                      const Center(child: CircularProgressIndicator())
                    else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Guest Digital E-Cards', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _dark)),
                          TextButton(
                            onPressed: _guests.isEmpty ? null : _generateAllGuestEcards,
                            child: const Text('Generate All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_guests.isEmpty)
                        const Text('Hakuna wageni kwa tukio hili.', style: TextStyle(color: Colors.black54))
                      else
                        Container(
                          height: 180,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE8DDD5)),
                          ),
                          child: ListView.separated(
                            itemCount: _guests.length,
                            separatorBuilder: (_, __) => const Divider(height: 16, color: Color(0xFFF1E8DF)),
                            itemBuilder: (context, index) {
                              final guest = _guests[index];
                              final guestId = guest['id']?.toString() ?? '';
                              final ecard = _guestEcardByGuest[guestId];
                              final generated = ecard != null;
                              final label = guest['name']?.toString() ?? 'Mgeni';
                              final statusLabel = generated ? 'Imeundwa' : 'Haijaundwa';
                              return Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 4),
                                        Text(statusLabel, style: TextStyle(fontSize: 12, color: generated ? Colors.green : _muted)),
                                        if (generated)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 4),
                                            child: Text(
                                              _buildGuestCardLink(guest),
                                              style: const TextStyle(fontSize: 11, color: Color(0xFF63594F)),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  ElevatedButton(
                                    onPressed: _generatingGuestId == guestId ? null : () => _generateGuestEcard(guest),
                                    child: _generatingGuestId == guestId
                                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                        : Text(generated ? 'Regenerate' : 'Generate'),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 16),
                    ],

                    // Controls
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: _pickBackground,
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('Pakia picha'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: _bgFile == null && (_bgUrl == null || _bgUrl!.isEmpty) ? null : _saveTemplate,
                          icon: _saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
                          label: const Text('Hifadhi kadi'),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Sliders for X, Y and scale
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('QR horizontal (X)'),
                        Slider(value: _qrX, onChanged: (v) => setState(() => _qrX = v)),
                        const Text('QR vertical (Y)'),
                        Slider(value: _qrY, onChanged: (v) => setState(() => _qrY = v)),
                        const Text('QR scale'),
                        Slider(value: _qrScale, min: 0.08, max: 0.6, onChanged: (v) => setState(() => _qrScale = v)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullScreenEcardPreview extends StatefulWidget {
  final String eventId;
  final Uint8List? bgBytes;
  final String? bgUrl;
  final Size? bgImageSize;
  final double qrX;
  final double qrY;
  final double qrScale;
  final void Function(double x, double y, double scale) onUpdate;

  const _FullScreenEcardPreview({
    required this.eventId,
    required this.bgBytes,
    required this.bgUrl,
    required this.bgImageSize,
    required this.qrX,
    required this.qrY,
    required this.qrScale,
    required this.onUpdate,
    super.key,
  });

  @override
  State<_FullScreenEcardPreview> createState() => _FullScreenEcardPreviewState();
}

class _FullScreenEcardPreviewState extends State<_FullScreenEcardPreview> {
  late double _qrX;
  late double _qrY;
  late double _qrScale;

  @override
  void initState() {
    super.initState();
    _qrX = widget.qrX;
    _qrY = widget.qrY;
    _qrScale = widget.qrScale;
  }

  void _updateValues(double x, double y, double scale) {
    setState(() {
      _qrX = x.clamp(0.0, 1.0);
      _qrY = y.clamp(0.0, 1.0);
      _qrScale = scale.clamp(0.08, 0.6);
    });
    widget.onUpdate(_qrX, _qrY, _qrScale);
  }

  @override
  Widget build(BuildContext context) {
    final bgLoaded = widget.bgBytes != null || (widget.bgUrl != null && widget.bgUrl!.isNotEmpty);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Full screen preview'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Container(
                color: Colors.black12,
                child: LayoutBuilder(builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;
                  if (!bgLoaded || w <= 0 || h <= 0) {
                    return const Center(child: Text('Hakuna picha ya kadi.'));
                  }

                  final qrSize = max(48.0, min(w, w * _qrScale));
                  final availableW = max(0.0, w - qrSize);
                  final availableH = max(0.0, h - qrSize);
                  final qrLeft = (_qrX * availableW).clamp(0.0, availableW);
                  final qrTop = (_qrY * availableH).clamp(0.0, availableH);

                  return Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: widget.bgBytes != null
                              ? Image.memory(
                                  widget.bgBytes!,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                )
                              : Image.network(
                                  widget.bgUrl!,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                ),
                        ),
                      ),
                      Positioned(
                        left: qrLeft,
                        top: qrTop,
                        width: qrSize,
                        height: qrSize,
                        child: GestureDetector(
                          onPanUpdate: (details) {
                            final dx = details.delta.dx;
                            final dy = details.delta.dy;
                            final nextX = availableW > 0 ? ((_qrX * availableW) + dx) / availableW : _qrX;
                            final nextY = availableH > 0 ? ((_qrY * availableH) + dy) / availableH : _qrY;
                            _updateValues(nextX, nextY, _qrScale);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8)],
                            ),
                            child: QrImageView(
                              data: 'https://harusi.digital/invite/${widget.eventId}',
                              version: QrVersions.auto,
                              gapless: false,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Adjust QR position and size', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('Horizontal position'),
                  Slider(value: _qrX, onChanged: (value) => _updateValues(value, _qrY, _qrScale)),
                  const Text('Vertical position'),
                  Slider(value: _qrY, onChanged: (value) => _updateValues(_qrX, value, _qrScale)),
                  const Text('QR size'),
                  Slider(value: _qrScale, min: 0.08, max: 0.6, onChanged: (value) => _updateValues(_qrX, _qrY, value)),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
