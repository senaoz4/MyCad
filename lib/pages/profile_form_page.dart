import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mycadd/services/auth_service.dart';
import 'package:mycadd/services/diseases_service.dart';

class ProfileFormPage extends StatefulWidget {
  final bool isNewUser;
  final Map<String, dynamic>? existingData;

  const ProfileFormPage({
    super.key,
    required this.isNewUser,
    this.existingData,
  });

  @override
  State<ProfileFormPage> createState() => _ProfileFormPageState();
}

class _ProfileFormPageState extends State<ProfileFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  final _hastalikSrv = HastalikService();

  bool _isLoading = false;
  bool _isLoadingHastaliklar = false;

  // Controllers
  final _yasCtrl = TextEditingController();
  final _kalpCtrl = TextEditingController();
  final _ilkTaniCtrl = TextEditingController();
  final _anjiyografiCtrl = TextEditingController();
  final _stentCtrl = TextEditingController();
  final _acilAdCtrl = TextEditingController();
  final _acilTelCtrl = TextEditingController();

  String? _cinsiyet;
  String? _kategori;
  Map<String, dynamic>? _seciliHastalik;

  List<String> _kategoriler = [];
  List<Map<String, dynamic>> _hastaliklar = [];

  // Adım takibi (kaydırmalı değil ama görsel odak için)
  int _aktifBolum = 0; // 0=kişisel, 1=tıbbi, 2=acil

  @override
  void initState() {
    super.initState();
    _loadKategoriler();
    _loadMevcutVeri();
  }

  @override
  void dispose() {
    for (final c in [
      _yasCtrl,
      _kalpCtrl,
      _ilkTaniCtrl,
      _anjiyografiCtrl,
      _stentCtrl,
      _acilAdCtrl,
      _acilTelCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Veri ──────────────────────────────────────────────────────────────────

  Future<void> _loadKategoriler() async {
    final k = await _hastalikSrv.getKategoriler();
    if (!mounted) return;
    setState(() => _kategoriler = k);
  }

  Future<void> _loadHastaliklarByKategori(String kat) async {
    setState(() {
      _isLoadingHastaliklar = true;
      _hastaliklar = [];
    });
    final h = await _hastalikSrv.getHastaliklarByKategori(kat);
    if (!mounted) return;
    setState(() {
      _hastaliklar = h;
      _isLoadingHastaliklar = false;
    });
  }

  void _loadMevcutVeri() {
    final p = widget.existingData;
    if (p == null) return;
    _yasCtrl.text = p['yas']?.toString() ?? '';
    _cinsiyet = p['cinsiyet'];
    _ilkTaniCtrl.text = p['ilkTaniZamani'] ?? '';
    _anjiyografiCtrl.text = p['anjiyografiTarihi'] ?? '';
    _stentCtrl.text = p['stentBalonTarihi'] ?? '';
    if (p['acilDurumKisi'] != null) {
      _acilAdCtrl.text = p['acilDurumKisi']['adSoyad'] ?? '';
      _acilTelCtrl.text = p['acilDurumKisi']['telefon'] ?? '';
    }
    if (p['kalpHastaligi'] != null) {
      _kalpCtrl.text = p['kalpHastaligi'];
      _kategori = p['kalpHastaligiKategori'];
      _seciliHastalik = {
        'ad': p['kalpHastaligi'],
        'nedir': p['kalpHastaligiAciklama'] ?? '',
      };
      if (_kategori != null) _loadHastaliklarByKategori(_kategori!);
    }
  }

  Future<void> _kaydet() async {
    if (!_formKey.currentState!.validate()) {
      _snack('Lütfen zorunlu alanları doldurun', isError: true);
      return;
    }
    if (_seciliHastalik == null) {
      _snack('Lütfen kalp hastalığınızı seçin', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;

      await _authService.updateUserProfile(uid, {
        'yas': int.tryParse(_yasCtrl.text) ?? 0,
        'cinsiyet': _cinsiyet,
        'kalpHastaligi': _seciliHastalik!['ad'],
        'kalpHastaligiKategori': _kategori,
        'kalpHastaligiAciklama': _seciliHastalik!['nedir'],
        'ilkTaniZamani': _ilkTaniCtrl.text.trim(),
        'anjiyografiTarihi': _anjiyografiCtrl.text.trim(),
        'stentBalonTarihi': _stentCtrl.text.trim(),
        'aktiflikDuzeyi': null,
        'acilDurumKisi': {
          'adSoyad': _formatIsim(_acilAdCtrl.text.trim()),
          'telefon': _acilTelCtrl.text.trim(),
        },
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Hata: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatIsim(String t) {
    return t
        .split(' ')
        .map(
          (w) => w.isEmpty
              ? ''
              : w[0].toUpperCase() + w.substring(1).toLowerCase(),
        )
        .join(' ');
  }

  void _snack(String m, {bool isError = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(m),
          backgroundColor: isError
              ? Colors.red.shade600
              : const Color(0xFF4DB8A0),
          behavior: SnackBarBehavior.floating,
        ),
      );

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F4F7),
        appBar: _appBar(),
        body: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // İlerleme göstergesi
                _ilerlemeGostergesi(),
                const SizedBox(height: 24),

                // ── Bölüm 1: Kişisel Bilgiler ──────────────────────────────
                _bolumBaslik(
                  0,
                  'Kişisel Bilgiler',
                  Icons.person_outline_rounded,
                ),
                const SizedBox(height: 12),
                _card(
                  children: [
                    _inputAlan(
                      ctrl: _yasCtrl,
                      label: 'Yaş',
                      hint: 'ör. 52',
                      icon: Icons.cake_outlined,
                      keyboard: TextInputType.number,
                      formatter: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Yaş zorunludur' : null,
                      zorunlu: true,
                    ),
                    _ayrac(),
                    _cinsiyetSecici(),
                  ],
                ),

                const SizedBox(height: 20),

                // ── Bölüm 2: Tıbbi Bilgiler ────────────────────────────────
                _bolumBaslik(
                  1,
                  'Tıbbi Bilgiler',
                  Icons.medical_information_outlined,
                ),
                const SizedBox(height: 12),

                // Kategori + Hastalık Seçimi
                _card(
                  children: [
                    _kategoriSecici(),
                    if (_kategori != null) ...[_ayrac(), _hastalikSecici()],
                  ],
                ),

                const SizedBox(height: 12),
                _card(
                  children: [
                    _inputAlan(
                      ctrl: _ilkTaniCtrl,
                      label: 'İlk Tanı Yılı',
                      hint: 'ör. 2020',
                      icon: Icons.schedule_outlined,
                    ),
                    _ayrac(),
                    _inputAlan(
                      ctrl: _anjiyografiCtrl,
                      label: 'Anjiyografi Tarihi',
                      hint: 'ör. 15.03.2021',
                      icon: Icons.medical_information_outlined,
                    ),
                    _ayrac(),
                    _inputAlan(
                      ctrl: _stentCtrl,
                      label: 'Stent / Balon Tarihi',
                      hint: 'ör. 20.04.2021',
                      icon: Icons.vaccines_outlined,
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // ── Bölüm 3: Acil Durum ────────────────────────────────────
                _bolumBaslik(
                  2,
                  'Acil Durum İletişimi',
                  Icons.emergency_outlined,
                  isEmergency: true,
                ),
                const SizedBox(height: 12),
                _card(
                  isEmergency: true,
                  children: [
                    _inputAlan(
                      ctrl: _acilAdCtrl,
                      label: 'Ad Soyad',
                      hint: 'Yakınınızın adı',
                      icon: Icons.person_outline_rounded,
                      capitalization: TextCapitalization.words,
                      formatter: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r"[a-zA-ZçÇğĞıİiöÖşŞüÜ\s]"),
                        ),
                      ],
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Ad zorunludur' : null,
                      zorunlu: true,
                    ),
                    _ayrac(isEmergency: true),
                    _inputAlan(
                      ctrl: _acilTelCtrl,
                      label: 'Telefon Numarası',
                      hint: '5XX XXX XX XX',
                      icon: Icons.phone_outlined,
                      keyboard: TextInputType.phone,
                      formatter: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Telefon zorunludur'
                          : null,
                      zorunlu: true,
                    ),
                  ],
                ),

                const SizedBox(height: 30),

                // ── Kaydet Butonu ──────────────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _kaydet,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4DB8A0),
                      disabledBackgroundColor: const Color(
                        0xFF4DB8A0,
                      ).withOpacity(0.5),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Text(
                            'Profili Kaydet',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────

  PreferredSizeWidget _appBar() => AppBar(
    backgroundColor: Colors.white,
    elevation: 0,
    leading: GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        margin: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F4F7),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 16,
          color: Color(0xFF374151),
        ),
      ),
    ),
    title: Text(
      widget.isNewUser ? 'Profil Oluştur' : 'Profilimi Düzenle',
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Color(0xFF1A2B3C),
      ),
    ),
    centerTitle: false,
    actions: [
      if (!widget.isNewUser)
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Center(
            child: GestureDetector(
              onTap: _kaydet,
              child: Text(
                'Kaydet',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _isLoading ? Colors.grey : const Color(0xFF4DB8A0),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  // ── İlerleme Göstergesi ────────────────────────────────────────────────────

  Widget _ilerlemeGostergesi() {
    final bolumler = ['Kişisel', 'Tıbbi', 'Acil'];
    return Row(
      children: List.generate(bolumler.length, (i) {
        final aktif = i == _aktifBolum;
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: i <= _aktifBolum
                            ? const Color(0xFF4DB8A0)
                            : const Color(0xFFE5E7EB),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      bolumler[i],
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: aktif ? FontWeight.w700 : FontWeight.w400,
                        color: aktif
                            ? const Color(0xFF4DB8A0)
                            : const Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
              ),
              if (i < bolumler.length - 1) const SizedBox(width: 8),
            ],
          ),
        );
      }),
    );
  }

  // ── Bölüm Başlığı ─────────────────────────────────────────────────────────

  Widget _bolumBaslik(
    int idx,
    String title,
    IconData icon, {
    bool isEmergency = false,
  }) {
    final renk = isEmergency ? Colors.red.shade600 : const Color(0xFF4DB8A0);
    return GestureDetector(
      onTap: () => setState(() => _aktifBolum = idx),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: renk.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: renk),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1A2B3C),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: renk.withOpacity(0.08),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              '${idx + 1}/3',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: renk,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Kart ──────────────────────────────────────────────────────────────────

  Widget _card({required List<Widget> children, bool isEmergency = false}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: isEmergency
            ? Border.all(color: Colors.red.shade100, width: 1.2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _ayrac({bool isEmergency = false}) =>
      const Divider(height: 0, color: Color(0xFFF5F5F5), indent: 52);

  // ── Input Alanı ───────────────────────────────────────────────────────────

  Widget _inputAlan({
    required TextEditingController ctrl,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboard = TextInputType.text,
    List<TextInputFormatter>? formatter,
    TextCapitalization capitalization = TextCapitalization.none,
    String? Function(String?)? validator,
    bool zorunlu = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextFormField(
        controller: ctrl,
        keyboardType: keyboard,
        inputFormatters: formatter,
        textCapitalization: capitalization,
        validator: validator,
        style: const TextStyle(fontSize: 14, color: Color(0xFF1A2B3C)),
        decoration: InputDecoration(
          labelText: zorunlu ? '$label *' : label,
          labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13, color: Color(0xFFD1D5DB)),
          prefixIcon: Icon(icon, size: 17, color: const Color(0xFF9CA3AF)),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          errorStyle: const TextStyle(fontSize: 11, color: Colors.red),
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  // ── Cinsiyet Seçici ───────────────────────────────────────────────────────

  Widget _cinsiyetSecici() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 17,
                color: Color(0xFF9CA3AF),
              ),
              const SizedBox(width: 12),
              Text(
                'Cinsiyet *',
                style: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: ['Erkek', 'Kadın'].map((c) {
              final sel = _cinsiyet == c;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _cinsiyet = c),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: EdgeInsets.only(right: c == 'Erkek' ? 8 : 0),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: sel
                          ? const Color(0xFF4DB8A0)
                          : const Color(0xFFF2F4F7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: sel
                            ? const Color(0xFF4DB8A0)
                            : const Color(0xFFE5E7EB),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        c,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Kategori Seçici ───────────────────────────────────────────────────────

  Widget _kategoriSecici() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: DropdownButtonFormField<String>(
        value: _kategori,
        isExpanded: true,
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          color: Color(0xFF9CA3AF),
        ),
        style: const TextStyle(fontSize: 14, color: Color(0xFF1A2B3C)),
        decoration: InputDecoration(
          labelText: 'Hastalık Kategorisi *',
          labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
          prefixIcon: const Icon(
            Icons.category_outlined,
            size: 17,
            color: Color(0xFF9CA3AF),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
        items: _kategoriler
            .map((k) => DropdownMenuItem(value: k, child: Text(k)))
            .toList(),
        onChanged: (v) {
          setState(() {
            _kategori = v;
            _seciliHastalik = null;
            _hastaliklar = [];
          });
          if (v != null) _loadHastaliklarByKategori(v);
        },
        validator: (v) => v == null ? 'Kategori seçiniz' : null,
      ),
    );
  }

  // ── Hastalık Seçici ───────────────────────────────────────────────────────

  Widget _hastalikSecici() {
    if (_isLoadingHastaliklar) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              color: Color(0xFF4DB8A0),
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }

    // Seçili hastalık gösterimi
    if (_seciliHastalik != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF4DB8A0).withOpacity(0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFF4DB8A0).withOpacity(0.25),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF4DB8A0).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: Color(0xFF4DB8A0),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Seçilen Hastalık',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Color(0xFF4DB8A0),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _seciliHastalik!['ad'],
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1A2B3C),
                      ),
                    ),
                  ],
                ),
              ),
              // Bilgi butonu
              GestureDetector(
                onTap: () => _hastalikBilgisi(_seciliHastalik!['nedir']),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DB8A0).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: Color(0xFF4DB8A0),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Değiştir
              GestureDetector(
                onTap: () => setState(() => _seciliHastalik = null),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F4F7),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    size: 15,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Hastalık listesi
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.favorite_border_rounded,
                size: 15,
                color: Color(0xFF9CA3AF),
              ),
              const SizedBox(width: 8),
              const Text(
                'Tanınızı Seçin *',
                style: TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._hastaliklar.map(
            (h) => GestureDetector(
              onTap: () => setState(() {
                _seciliHastalik = h;
                _kalpCtrl.text = h['ad'];
              }),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: Color(0xFFD1D5DB),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        h['ad'],
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF374151),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _hastalikBilgisi(h['nedir']),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Hastalık Bilgisi Dialog ────────────────────────────────────────────────

  void _hastalikBilgisi(String nedir) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF4DB8A0).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: Color(0xFF4DB8A0),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Hastalık Hakkında',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            nedir,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.6,
              color: Color(0xFF374151),
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4DB8A0),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Anladım',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
