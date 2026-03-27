import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mycadd/services/auth_service.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'profile_form_page.dart';
import 'disease_details_page.dart';
import 'daily_information_page.dart';
import 'health_tracking_page.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Ortak Alt Navigasyon  (asset resim tabanlı, orijinal stil)
// ─────────────────────────────────────────────────────────────────────────────

class MyCadBottomNav extends StatelessWidget {
  final int activeIndex; // 0=home 1=günlük 2=sağlık 3=acil
  final VoidCallback? onHome;
  final VoidCallback? onGunlukBilgiler;
  final VoidCallback? onSaglikTakibi;
  final VoidCallback? onAcilRehberi;

  const MyCadBottomNav({
    super.key,
    this.activeIndex = 0,
    this.onHome,
    this.onGunlukBilgiler,
    this.onSaglikTakibi,
    this.onAcilRehberi,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: Color(0xFF4DB8A0), width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.3),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onHome ?? () {},
                  child: SizedBox(
                    width: 60,
                    child: Image.asset(
                      'assets/evlogo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _NavItem(
                        imagePath: 'assets/gunlukbilgiler.png',
                        label: 'Günlük Bilgiler',
                        isActive: activeIndex == 1,
                        onTap: onGunlukBilgiler ?? () {},
                      ),
                      _NavItem(
                        imagePath: 'assets/sagliktakibi.png',
                        label: 'Sağlık Takibi',
                        isActive: activeIndex == 2,
                        onTap: onSaglikTakibi ?? () {},
                      ),
                      _NavItem(
                        imagePath: 'assets/acilrehberi.png',
                        label: 'Acil Rehberi',
                        isActive: activeIndex == 3,
                        onTap: onAcilRehberi ?? () {},
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String imagePath;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _NavItem({
    required this.imagePath,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: isActive
              ? const Color(0xFF4DB8A0).withOpacity(0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(imagePath, height: 30, fit: BoxFit.contain),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isActive ? const Color(0xFF4DB8A0) : Colors.black,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
          ],
        ),
      ),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Ana Sayfa
// ─────────────────────────────────────────────────────────────────────────────

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final _auth = AuthService();
  final _hs = HastalikService();

  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  String _gunlukBilgi = 'Yükleniyor...';
  String? _hastalikId;

  AnimationController? _animCtrl;
  Animation<double>? _fade;
  Animation<Offset>? _slide;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _fade = CurvedAnimation(parent: _animCtrl!, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl!, curve: Curves.easeOut));
    _checkAndLoad();
  }

  @override
  void dispose() {
    _animCtrl?.dispose();
    super.dispose();
  }

  // ── Firebase ───────────────────────────────────────────────────────────────

  Future<void> _checkAndLoad() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final doc = await _auth.getUserData(user.uid);
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        if (!mounted) return;
        setState(() {
          _userData = data;
          _isLoading = false;
        });
        _animCtrl?.forward();
        if (_isIncomplete(data['profil'])) {
          _showForm(isNew: data['profil']?['yas'] == null);
        } else {
          _loadBilgi();
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadBilgi() async {
    final adi = _userData?['profil']?['kalpHastaligi'];
    if (adi == null) return;
    try {
      final det = await _hs.getHastalikDetayByAd(adi);
      if (det == null) return;
      if (!mounted) return;
      setState(() => _hastalikId = det['id']);
      final b = await _hs.getGunlukBilgi(det['id'], DateTime.now().day);
      if (!mounted) return;
      setState(() => _gunlukBilgi = b ?? 'Bugün için bilgi mevcut değil.');
    } catch (_) {
      if (mounted) setState(() => _gunlukBilgi = 'Bilgi yüklenemedi.');
    }
  }

  bool _isIncomplete(Map? p) =>
      p == null ||
      p['yas'] == null ||
      p['cinsiyet'] == null ||
      p['kalpHastaligi'] == null ||
      p['ilkTaniZamani'] == null ||
      p['acilDurumKisi'] == null ||
      p['acilDurumKisi']['adSoyad'] == null;

  Future<void> _showForm({required bool isNew}) async {
    final ok = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileFormPage(
          isNewUser: isNew,
          existingData: _userData?['profil'],
        ),
      ),
    );
    if (ok == true) _checkAndLoad();
  }

  void _goDetay() {
    final adi = _userData?['profil']?['kalpHastaligi'];
    if (adi == null) {
      _snack('Profil bilgilerinizi tamamlayın');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HastalikDetayPage(hastalikAdi: adi)),
    );
  }

  void _goGunluk() {
    final adi = _userData?['profil']?['kalpHastaligi'];
    if (_hastalikId == null || adi == null) {
      _snack('Profil bilgilerinizi tamamlayın');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            GunlukBilgilerPage(hastalikId: _hastalikId!, hastalikAdi: adi),
      ),
    );
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(m),
      backgroundColor: Colors.orange,
      behavior: SnackBarBehavior.floating,
    ),
  );

  String _tarihStr(DateTime dt) {
    const g = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    const a = [
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık',
    ];
    return '${g[dt.weekday - 1]}, ${dt.day} ${a[dt.month - 1]} ${dt.year}';
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF2F4F7),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF4DB8A0)),
        ),
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    final name =
        (_userData?['isimSoyisim'] ?? user?.displayName ?? 'Kullanıcı')
            as String;
    final profil = _userData?['profil'] as Map?;
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F7),
      appBar: _appBar(),
      body: FadeTransition(
        opacity: _fade ?? const AlwaysStoppedAnimation(1.0),
        child: SlideTransition(
          position: _slide ?? const AlwaysStoppedAnimation(Offset.zero),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _karsilamaKarti(name, profil),
                const SizedBox(height: 14),
                _gunlukBilgiKarti(now),
                const SizedBox(height: 14),
                _profilKarti(profil),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: MyCadBottomNav(
        activeIndex: 0,
        onHome: () {},
        onGunlukBilgiler: _goGunluk,
        onSaglikTakibi: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SaglikTakibiPage()),
        ),
        onAcilRehberi: () {},
      ),
    );
  }

  // ── Karşılama Kartı ────────────────────────────────────────────────────────

  Widget _karsilamaKarti(String name, Map? profil) {
    final hastalik = profil?['kalpHastaligi'] as String? ?? '—';

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3DAD96), Color(0xFF4DB8A0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4DB8A0).withOpacity(0.28),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Avatar
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.22),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'K',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          // İsim + tanı etiketi
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Merhaba,',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withOpacity(0.8),
                  ),
                ),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    hastalik,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Düzenle butonu
          GestureDetector(
            onTap: () => _showForm(isNew: false),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.edit_outlined, size: 13, color: Colors.white),
                  SizedBox(width: 5),
                  Text(
                    'Düzenle',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Günlük Bilgi Kartı ────────────────────────────────────────────────────

  Widget _gunlukBilgiKarti(DateTime now) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Başlık şeridi
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: const Color(0xFF4DB8A0).withOpacity(0.06),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DB8A0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Günün Sağlık Notu',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A2B3C),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DB8A0).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    _tarihStr(now),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF4DB8A0),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Metin
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Text(
              _gunlukBilgi,
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF374151),
                height: 1.65,
              ),
            ),
          ),
          // Alt satır
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: Colors.grey.shade100)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.auto_stories_outlined,
                  size: 13,
                  color: Colors.grey[400],
                ),
                const SizedBox(width: 5),
                Text(
                  'Her gün yeni bir sağlık bilgisi',
                  style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _goDetay,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4DB8A0),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Text(
                      'Detaylı İncele',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Profil Özet Kartı ─────────────────────────────────────────────────────

  Widget _profilKarti(Map? profil) {
    final acil = profil?['acilDurumKisi'] as Map?;
    final rows = [
      [Icons.cake_outlined, 'Yaş', '${profil?['yas'] ?? '—'}'],
      [
        Icons.person_outline_rounded,
        'Cinsiyet',
        '${profil?['cinsiyet'] ?? '—'}',
      ],
      [
        Icons.favorite_border_rounded,
        'Tanı',
        '${profil?['kalpHastaligi'] ?? '—'}',
      ],
      [
        Icons.schedule_outlined,
        'İlk Tanı',
        '${profil?['ilkTaniZamani'] ?? '—'}',
      ],
      [
        Icons.medical_information_outlined,
        'Anjiyografi',
        '${profil?['anjiyografiTarihi'] ?? '—'}',
      ],
      [
        Icons.vaccines_outlined,
        'Stent/Balon',
        '${profil?['stentBalonTarihi'] ?? '—'}',
      ],
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Başlık
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 16,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DB8A0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Sağlık Profilim',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A2B3C),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 0, color: Color(0xFFF0F2F5)),

          // Satırlar
          ...List.generate(rows.length, (i) {
            final r = rows[i];
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: const Color(0xFF4DB8A0).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          r[0] as IconData,
                          size: 15,
                          color: const Color(0xFF4DB8A0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${r[1]}',
                        style: TextStyle(fontSize: 13, color: Colors.grey[500]),
                      ),
                      const Spacer(),
                      Text(
                        '${r[2]}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF1A2B3C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < rows.length - 1)
                  const Divider(
                    height: 0,
                    color: Color(0xFFF7F8FA),
                    indent: 58,
                    endIndent: 16,
                  ),
              ],
            );
          }),

          // Acil durum kişisi
          const Divider(height: 0, color: Color(0xFFF0F2F5)),
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.red.shade100),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.emergency_outlined,
                    size: 16,
                    color: Colors.red.shade600,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Acil Durum Kişisi',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.red.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${acil?['adSoyad'] ?? '—'}  ·  ${acil?['telefon'] ?? '—'}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF1A2B3C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.phone_outlined,
                  size: 16,
                  color: Colors.red.shade400,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────

  PreferredSizeWidget _appBar() => AppBar(
    backgroundColor: Colors.white,
    elevation: 0,
    toolbarHeight: 110,
    titleSpacing: 0,
    automaticallyImplyLeading: false,
    title: Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Image.asset(
            'assets/mycadlogo.png',
            width: 100,
            height: 100,
            fit: BoxFit.contain,
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 8, right: 8, top: 25),
            child: Text(
              'KALBİNE ÖZEL,\nSENİN UYGULAMAN',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    ),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Image.asset(
          'assets/bildirim.png',
          width: 50,
          height: 50,
          fit: BoxFit.contain,
        ),
      ),
    ],
  );
}
