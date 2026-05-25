import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  String? _selectedEvent;

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _dark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  static const _gold = Color(0xFFC9A96E);
  static const _dark = Color(0xFF1A1410);
  static const _cream = Color(0xFFFAF7F2);
  static const _muted = Color(0xFF7A6A60);

  // ── Event Types ──
  final List<Map<String, String>> _eventTypes = [
    {'id': 'harusi',    'label': 'Harusi',        'emoji': '💍'},
    {'id': 'sendoff',   'label': 'Send Off',       'emoji': '🎀'},
    {'id': 'kitchen',   'label': 'Kitchen Party',  'emoji': '🍳'},
    {'id': 'reception', 'label': 'Reception',      'emoji': '🥂'},
    {'id': 'engagement','label': 'Engagement',     'emoji': '💎'},
    {'id': 'birthday',  'label': 'Birthday',       'emoji': '🎂'},
    {'id': 'graduation','label': 'Graduation',     'emoji': '🎓'},
    {'id': 'other',     'label': 'Other',          'emoji': '✨'},
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    if (_selectedEvent == null) {
      _showSnack('Tafadhali chagua aina ya tukio lako');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;
    final fullName = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();

    setState(() => _loading = true);
    try {
      final res = await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
        data: {
          'full_name': fullName,
          'phone': phone,
          'event_type': _selectedEvent,
        },
      );
      if (!mounted) return;
      setState(() => _loading = false);

      if (res.session == null && res.user == null) {
        _showSnack('Usajili umefanikiwa. Tafadhali thibitisha email yako kabla ya kuingia.');
        return;
      }

      Navigator.pushReplacementNamed(context, '/create_harusi');
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack(error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: Stack(
        children: [
          // ── Background accent ──
          Positioned(
            top: -60, left: -60,
            child: Container(
              width: 220, height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _gold.withOpacity(0.07),
              ),
            ),
          ),
          Positioned(
            bottom: -80, right: -80,
            child: Container(
              width: 280, height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _gold.withOpacity(0.05),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // ── Back + Title ──
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 40, height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE8DDD5)),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8),
                              ],
                            ),
                            child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: _dark),
                          ),
                        ),
                        const SizedBox(width: 16),
                        const Text(
                          'Create Account',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: _dark,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),
                    const Padding(
                      padding: EdgeInsets.only(left: 56),
                      child: Text(
                        'Jisajili na uanze kupanga tukio lako',
                        style: TextStyle(fontSize: 13, color: _muted),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ════════════════════════════════
                    // ── EVENT TYPE SELECTOR ──
                    // ════════════════════════════════
                    _sectionLabel('Aina ya Tukio Lako *', emoji: '🎉'),
                    const SizedBox(height: 4),
                    const Text(
                      'Chagua moja ili tuweze kukusaidia vizuri',
                      style: TextStyle(fontSize: 12, color: _muted),
                    ),
                    const SizedBox(height: 14),

                    DropdownButtonFormField<String>(
                      initialValue: _selectedEvent,
                      onChanged: (value) => setState(() => _selectedEvent = value),
                      validator: (value) => value == null ? 'Tafadhali chagua aina ya tukio lako' : null,
                      decoration: InputDecoration(
                        hintText: 'Chagua aina ya tukio',
                        hintStyle: const TextStyle(color: _muted, fontSize: 14),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _gold, width: 1.5),
                        ),
                      ),
                      icon: const Icon(Icons.expand_more, color: _muted),
                      items: _eventTypes.map((event) {
                        return DropdownMenuItem(
                          value: event['id'],
                          child: Text('${event['emoji']} ${event['label']}'),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 28),
                    const Divider(color: Color(0xFFE8DDD5)),

                    const SizedBox(height: 20),

                    // ── Full Name ──
                    _sectionLabel('Full Name'),
                    const SizedBox(height: 8),
                    _inputField(
                      controller: _nameCtrl,
                      hint: 'Jina lako kamili',
                      icon: Icons.person_outline_rounded,
                      validator: (v) => (v == null || v.isEmpty) ? 'Ingiza jina lako' : null,
                    ),

                    const SizedBox(height: 16),

                    // ── Email ──
                    _sectionLabel('Email Address'),
                    const SizedBox(height: 8),
                    _inputField(
                      controller: _emailCtrl,
                      hint: 'you@example.com',
                      icon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Ingiza email';
                        if (!v.contains('@')) return 'Email si sahihi';
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // ── Phone ──
                    _sectionLabel('Phone Number'),
                    const SizedBox(height: 8),
                    _inputField(
                      controller: _phoneCtrl,
                      hint: '+255 7XX XXX XXX',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (v) => (v == null || v.isEmpty) ? 'Ingiza nambari yako' : null,
                    ),

                    const SizedBox(height: 16),

                    // ── Password ──
                    _sectionLabel('Password'),
                    const SizedBox(height: 8),
                    _inputField(
                      controller: _passCtrl,
                      hint: '••••••••',
                      icon: Icons.lock_outline_rounded,
                      obscure: _obscurePass,
                      suffix: IconButton(
                        icon: Icon(
                          _obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: _muted, size: 20,
                        ),
                        onPressed: () => setState(() => _obscurePass = !_obscurePass),
                      ),
                      validator: (v) {
                        if (v == null || v.length < 6) return 'Password lazima iwe na herufi 6+';
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // ── Confirm Password ──
                    _sectionLabel('Confirm Password'),
                    const SizedBox(height: 8),
                    _inputField(
                      controller: _confirmPassCtrl,
                      hint: '••••••••',
                      icon: Icons.lock_outline_rounded,
                      obscure: _obscureConfirm,
                      suffix: IconButton(
                        icon: Icon(
                          _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          color: _muted, size: 20,
                        ),
                        onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Thibitisha password yako';
                        if (v != _passCtrl.text) return 'Passwords hazilingani';
                        return null;
                      },
                    ),

                    const SizedBox(height: 32),

                    // ── Signup Button ──
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _loading ? null : _signup,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _dark,
                          foregroundColor: _cream,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: _loading
                            ? const SizedBox(
                                width: 22, height: 22,
                                child: CircularProgressIndicator(color: _gold, strokeWidth: 2),
                              )
                            : const Text(
                                'Create Account',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── Terms ──
                    Center(
                      child: Text(
                        'By signing up, you agree to our Terms & Privacy Policy',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: _muted.withOpacity(0.7)),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── Login link ──
                    Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Una akaunti tayari? ', style: TextStyle(color: _muted, fontSize: 14)),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: const Text(
                              'Ingia Sasa',
                              style: TextStyle(color: _gold, fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text, {String? emoji}) => Row(
        children: [
          if (emoji != null) ...[Text(emoji, style: const TextStyle(fontSize: 14)), const SizedBox(width: 6)],
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _dark,
              letterSpacing: 0.3,
            ),
          ),
        ],
      );

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(fontSize: 15, color: _dark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: _muted, fontSize: 14),
        prefixIcon: Icon(icon, color: _muted, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE8DDD5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _gold, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
      ),
    );
  }
}