import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mycadd/services/auth_service.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'home_page.dart';
import 'health_tracking_page.dart';
import 'daily_information_page.dart';

// ── Sabitler ──────────────────────────────────────────────────────────────────

const _aktiviteler = [
  {'icon': '🚶', 'label': 'Yürüyüş'},
  {'icon': '🚴', 'label': 'Bisiklet'},
  {'icon': '🏊', 'label': 'Yüzme'},
  {'icon': '🧗', 'label': 'Merdiven'},
  {'icon': '🧘', 'label': 'Yoga'},
  {'icon': '🏃', 'label': 'Koşu'},
  {'icon': '🤸', 'label': 'Egzersiz'},
  {'icon': '➕', 'label': 'Diğer'},
];

const _sureSecenekleri = [5, 10, 15, 20, 30, 45, 60, 90];

const _siddetler = [
  {'label': 'Çok Hafif', 'color': 0xFF81C784, 'met': '< 2 MET'},
  {'label': 'Hafif', 'color': 0xFF4DB8A0, 'met': '2–3 MET'},
  {'label': 'Orta', 'color': 0xFF26A69A, 'met': '3–6 MET'},
  {'label': 'Yoğun', 'color': 0xFFF4A261, 'met': '6–9 MET'},
  {'label': 'Çok Yoğun', 'color': 0xFFE76F51, 'met': '> 9 MET'},
];

const _belirtiler = [
  {'icon': Icons.favorite_border, 'label': 'Göğüs ağrısı'},
  {'icon': Icons.air, 'label': 'Nefes darlığı'},
  {'icon': Icons.monitor_heart, 'label': 'Çarpıntı'},
  {'icon': Icons.accessibility_new, 'label': 'Baş dönmesi'},
  {'icon': Icons.water_drop, 'label': 'Aşırı terleme'},
  {'icon': Icons.battery_0_bar, 'label': 'Aşırı yorgunluk'},
  {'icon': Icons.sick, 'label': 'Bulantı'},
  {'icon': Icons.bolt, 'label': 'Bacak krampı'},
];

// ── Sayfa ─────────────────────────────────────────────────────────────────────

class AktivitePage extends StatefulWidget {
  const AktivitePage({super.key});
  @override
  State<AktivitePage> createState() => _AktivitePageState();
}

class _AktivitePageState extends State<AktivitePage>
    with TickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final HastalikService _hastalikService = HastalikService();

  List<Map<String, dynamic>> _kayitlar = [];
  bool _isLoading = true;

  late AnimationController _fabAnimController;
  late Animation<double> _fabScaleAnim;

  @override
  void initState() {
    super.initState();
    _fabAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _fabScaleAnim = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(parent: _fabAnimController, curve: Curves.easeInOut),
    );
    _loadKayitlar();
  }

  @override
  void dispose() {
    _fabAnimController.dispose();
    super.dispose();
  }

  Future<void> _loadKayitlar() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final snap = await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .collection('aktiviteler')
          .orderBy('tarih', descending: true)
          .get();
      setState(() {
        _kayitlar = snap.docs.map((d) {
          final data = d.data();
          return {
            'id': d.id,
            'aktivite': data['aktivite'] ?? '',
            'sure': data['sure'] ?? 0,
            'siddet': data['siddet'] ?? '',
            'siddetMet': data['siddetMet'] ?? '',
            'notlar': data['notlar'] ?? '',
            'belirtiler': List<String>.from(data['belirtiler'] ?? []),
            'tarih': (data['tarih'] as Timestamp?)?.toDate(),
          };
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      print('❌ Aktiviteler yüklenirken hata: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteKayit(String id) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await _firestore
        .collection('kullanicilar')
        .doc(user.uid)
        .collection('aktiviteler')
        .doc(id)
        .delete();
    setState(() => _kayitlar.removeWhere((k) => k['id'] == id));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Kayıt silindi'),
        backgroundColor: Color(0xFF4DB8A0),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showAddSheet({Map<String, dynamic>? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AktiviteSheet(
        existing: existing,
        onSaved: (kayit) async {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) return;
          try {
            // Firestore için DateTime -> Timestamp dönüşümü
            final firestoreKayit = Map<String, dynamic>.from(kayit);
            if (firestoreKayit['tarih'] is DateTime) {
              firestoreKayit['tarih'] = Timestamp.fromDate(
                firestoreKayit['tarih'] as DateTime,
              );
            }
            if (existing != null) {
              await _firestore
                  .collection('kullanicilar')
                  .doc(user.uid)
                  .collection('aktiviteler')
                  .doc(existing['id'])
                  .update({
                    ...firestoreKayit,
                    'guncellenmeTarihi': FieldValue.serverTimestamp(),
                  });
              setState(() {
                final idx = _kayitlar.indexWhere(
                  (k) => k['id'] == existing['id'],
                );
                // Yerel listede DateTime olarak tut
                if (idx != -1)
                  _kayitlar[idx] = {'id': existing['id'], ...kayit};
              });
            } else {
              final ref = await _firestore
                  .collection('kullanicilar')
                  .doc(user.uid)
                  .collection('aktiviteler')
                  .add({
                    ...firestoreKayit,
                    'olusturulmaTarihi': FieldValue.serverTimestamp(),
                  });
              // Yerel listede DateTime olarak tut
              setState(() => _kayitlar.insert(0, {'id': ref.id, ...kayit}));
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  existing != null ? 'Kayıt güncellendi!' : 'Aktivite eklendi!',
                ),
                backgroundColor: const Color(0xFF4DB8A0),
                behavior: SnackBarBehavior.floating,
              ),
            );
          } catch (e) {
            print('❌ $e');
          }
        },
      ),
    );
  }

  Future<void> _navigateToGunlukBilgiler() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final userDoc = await _authService.getUserData(user.uid);
      if (!userDoc.exists) return;
      final data = userDoc.data() as Map<String, dynamic>;
      final hastalikAdi = (data['profil'] as Map?)?['kalpHastaligi'] as String?;
      if (hastalikAdi == null || hastalikAdi.isEmpty) return;
      final det = await _hastalikService.getHastalikDetayByAd(hastalikAdi);
      if (det == null || !mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => GunlukBilgilerPage(
            hastalikId: det['id'],
            hastalikAdi: hastalikAdi,
          ),
        ),
      );
    } catch (_) {}
  }

  String _formatTarih(DateTime? dt) {
    if (dt == null) return '—';
    final months = [
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Color _siddetColor(String siddet) {
    final s = _siddetler.firstWhere(
      (e) => e['label'] == siddet,
      orElse: () => {'color': 0xFF4DB8A0},
    );
    return Color(s['color'] as int);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF9),
      appBar: _buildAppBar(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Başlık satırı ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DB8A0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Aktivite & Egzersiz',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const SaglikTakibiPage()),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF4DB8A0),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 14,
                          color: Color(0xFF4DB8A0),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Geri',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF4DB8A0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF4DB8A0)),
                  )
                : _kayitlar.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    itemCount: _kayitlar.length,
                    itemBuilder: (_, i) => _buildKayitCard(_kayitlar[i]),
                  ),
          ),
        ],
      ),
      floatingActionButton: ScaleTransition(
        scale: _fabScaleAnim,
        child: GestureDetector(
          onTapDown: (_) => _fabAnimController.forward(),
          onTapUp: (_) {
            _fabAnimController.reverse();
            _showAddSheet();
          },
          onTapCancel: () => _fabAnimController.reverse(),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF4DB8A0), Color(0xFF3AA08A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4DB8A0).withOpacity(0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.add_rounded, color: Colors.white, size: 22),
                SizedBox(width: 8),
                Text(
                  'Aktivite Ekle',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  PreferredSizeWidget _buildAppBar() => AppBar(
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

  Widget _buildEmptyState() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: const Color(0xFF4DB8A0).withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.directions_run_rounded,
            size: 42,
            color: Color(0xFF4DB8A0),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Henüz aktivite eklenmedi',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2C3E35),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Aktivitelerinizi kaydetmeye başlayın.',
          style: TextStyle(fontSize: 13, color: Colors.grey[500]),
        ),
      ],
    ),
  );

  Widget _buildKayitCard(Map<String, dynamic> k) {
    final belirtiler = List<String>.from(k['belirtiler'] ?? []);
    final siddetColor = _siddetColor(k['siddet'] as String);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF4DB8A0).withOpacity(0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Üst şerit ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: siddetColor.withOpacity(0.08),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(17),
                topRight: Radius.circular(17),
              ),
            ),
            child: Row(
              children: [
                Text(
                  _aktiviteler.firstWhere(
                    (a) => a['label'] == k['aktivite'],
                    orElse: () => {'icon': '🏃', 'label': ''},
                  )['icon']!,
                  style: const TextStyle(fontSize: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        k['aktivite'] ?? '—',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A2E28),
                        ),
                      ),
                      Text(
                        _formatTarih(k['tarih'] as DateTime?),
                        style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                      ),
                    ],
                  ),
                ),
                // Şiddet badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: siddetColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    k['siddet'] ?? '',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: siddetColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── İçerik ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Süre & MET
                Row(
                  children: [
                    _infoChip(Icons.timer_outlined, '${k['sure']} dk'),
                    const SizedBox(width: 8),
                    if ((k['siddetMet'] as String).isNotEmpty)
                      _infoChip(Icons.speed_outlined, k['siddetMet']),
                  ],
                ),

                // Belirtiler
                if (belirtiler.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: belirtiler
                        .map(
                          (b) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.orange.shade200),
                            ),
                            child: Text(
                              b,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.orange.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],

                // Notlar
                if ((k['notlar'] as String).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FAF7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      k['notlar'],
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                Row(
                  children: [
                    _actionBtn(
                      Icons.edit_outlined,
                      'Düzenle',
                      const Color(0xFF4DB8A0),
                      const Color(0xFFF0FAF7),
                      const Color(0xFF4DB8A0),
                      () => _showAddSheet(existing: k),
                    ),
                    const Spacer(),
                    _actionBtn(
                      Icons.delete_outline_rounded,
                      'Sil',
                      Colors.red.shade400,
                      Colors.red.shade50,
                      Colors.red.shade200,
                      () => _confirmDelete(k['id'], k['aktivite']),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFF0FAF7),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFF4DB8A0).withOpacity(0.2)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: const Color(0xFF4DB8A0)),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF2C7A65),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );

  Widget _actionBtn(
    IconData icon,
    String label,
    Color color,
    Color bg,
    Color border,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _confirmDelete(String id, String label) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Kaydı Sil'),
        content: Text('"$label" aktivitesini silmek istiyor musunuz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade400,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) await _deleteKayit(id);
  }

  Widget _buildBottomNav() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      border: const Border(top: BorderSide(color: Color(0xFF4DB8A0), width: 1)),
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
      child: Container(
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const HomePage()),
                (_) => false,
              ),
              child: SizedBox(
                width: 60,
                child: Image.asset('assets/evlogo.png', fit: BoxFit.contain),
              ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _navItem(0, 'assets/gunlukbilgiler.png', 'Günlük Bilgiler'),
                  _navItem(1, 'assets/sagliktakibi.png', 'Sağlık Takibi'),
                  _navItem(2, 'assets/acilrehberi.png', 'Acil Rehberi'),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _navItem(int index, String path, String label) {
    final sel = index == 1;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (index == 0)
            _navigateToGunlukBilgiler();
          else if (index == 1)
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const SaglikTakibiPage()),
            );
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          decoration: BoxDecoration(
            color: sel
                ? const Color(0xFF4DB8A0).withOpacity(0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(path, height: 30, fit: BoxFit.contain),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: sel ? const Color(0xFF4DB8A0) : Colors.black,
                  fontWeight: sel ? FontWeight.bold : FontWeight.w500,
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
}

// ── Aktivite Ekleme / Düzenleme Sheet ────────────────────────────────────────

class _AktiviteSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  final Function(Map<String, dynamic>) onSaved;
  const _AktiviteSheet({this.existing, required this.onSaved});
  @override
  State<_AktiviteSheet> createState() => _AktiviteSheetState();
}

class _AktiviteSheetState extends State<_AktiviteSheet> {
  final _notlarController = TextEditingController();

  String? _seciliAktivite;
  int? _seciliSure;
  String? _seciliSiddet;
  String _seciliSiddetMet = '';
  Set<String> _seciliBelirtiler = {};
  bool _isSaving = false;

  // Özel süre girişi
  final _ozelSureCtrl = TextEditingController();
  bool _ozelSure = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _seciliAktivite = e['aktivite'] as String?;
      _seciliSure = e['sure'] as int?;
      _seciliSiddet = e['siddet'] as String?;
      _seciliSiddetMet = e['siddetMet'] as String? ?? '';
      _seciliBelirtiler = Set<String>.from(e['belirtiler'] ?? []);
      _notlarController.text = e['notlar'] ?? '';

      if (_seciliSure != null && !_sureSecenekleri.contains(_seciliSure)) {
        _ozelSure = true;
        _ozelSureCtrl.text = _seciliSure.toString();
      }
    }
  }

  @override
  void dispose() {
    _notlarController.dispose();
    _ozelSureCtrl.dispose();
    super.dispose();
  }

  void _showMetAciklama() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(
              Icons.info_outline_rounded,
              color: Color(0xFF4DB8A0),
              size: 20,
            ),
            SizedBox(width: 8),
            Text('MET Nedir?', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: const Text(
          'MET (Metabolik Eşdeğer), bir aktivitenin dinlenme durumuna göre ne kadar enerji harcattığını gösteren bir ölçüdür.\n\n'
          '• < 2 MET → Oturma, hafif hareket\n'
          '• 2–3 MET → Yavaş yürüyüş\n'
          '• 3–6 MET → Tempolu yürüyüş, dans\n'
          '• 6–9 MET → Koşu, yüzme\n'
          '• > 9 MET → Yoğun spor\n\n'
          'Kalp hastaları için genellikle orta şiddet (3–6 MET) önerilir. Doktorunuzla görüşün.',
          style: TextStyle(fontSize: 13, height: 1.6, color: Color(0xFF2C3E35)),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4DB8A0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
            child: const Text('Anladım', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showBelirtiSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Egzersiz Sırasındaki Belirtiler',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A2E28),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Birden fazla seçebilirsiniz',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _belirtiler.map((b) {
                  final selected = _seciliBelirtiler.contains(b['label']);
                  return GestureDetector(
                    onTap: () {
                      setLocal(() {
                        if (selected)
                          _seciliBelirtiler.remove(b['label']);
                        else
                          _seciliBelirtiler.add(b['label'] as String);
                      });
                      setState(() {});
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF4DB8A0)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF4DB8A0)
                              : Colors.grey.shade300,
                          width: 1.5,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFF4DB8A0,
                                  ).withOpacity(0.2),
                                  blurRadius: 6,
                                ),
                              ]
                            : [],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            b['icon'] as IconData,
                            size: 16,
                            color: selected
                                ? Colors.white
                                : Colors.grey.shade600,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            b['label'] as String,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4DB8A0),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Tamam',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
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

  Future<void> _save() async {
    final sure = _ozelSure
        ? int.tryParse(_ozelSureCtrl.text.trim())
        : _seciliSure;

    if (_seciliAktivite == null) {
      _showErr('Lütfen bir aktivite türü seçin');
      return;
    }
    if (sure == null || sure <= 0) {
      _showErr('Lütfen geçerli bir süre girin');
      return;
    }
    if (_seciliSiddet == null) {
      _showErr('Lütfen şiddet seviyesi seçin');
      return;
    }

    setState(() => _isSaving = true);
    await widget.onSaved({
      'aktivite': _seciliAktivite,
      'sure': sure,
      'siddet': _seciliSiddet,
      'siddetMet': _seciliSiddetMet,
      'belirtiler': _seciliBelirtiler.toList(),
      'notlar': _notlarController.text.trim(),
      'tarih':
          DateTime.now(), // DateTime olarak gönder, Firestore'a yazarken dönüştür
    });
    if (mounted) Navigator.pop(context);
  }

  void _showErr(String msg) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: Colors.orange,
      behavior: SnackBarBehavior.floating,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // tutamaç
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            Text(
              widget.existing != null ? 'Aktiviteyi Düzenle' : 'Yeni Aktivite',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1A2E28),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Aktivite bilgilerinizi girin',
              style: TextStyle(fontSize: 13, color: Colors.grey[500]),
            ),
            const SizedBox(height: 22),

            // ── Aktivite Türü ──
            _sectionLabel('Aktivite Türü'),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.1,
              children: _aktiviteler.map((a) {
                final sel = _seciliAktivite == a['label'];
                return GestureDetector(
                  onTap: () =>
                      setState(() => _seciliAktivite = a['label'] as String),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: sel
                          ? const Color(0xFF4DB8A0)
                          : const Color(0xFFF7FAF9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: sel
                            ? const Color(0xFF4DB8A0)
                            : Colors.grey.shade200,
                        width: 1.5,
                      ),
                      boxShadow: sel
                          ? [
                              BoxShadow(
                                color: const Color(
                                  0xFF4DB8A0,
                                ).withOpacity(0.25),
                                blurRadius: 8,
                              ),
                            ]
                          : [],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          a['icon'] as String,
                          style: TextStyle(fontSize: sel ? 22 : 20),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          a['label'] as String,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: sel ? Colors.white : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            // ── Süre ──
            _sectionLabel('Süre'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._sureSecenekleri.map((s) {
                  final sel = !_ozelSure && _seciliSure == s;
                  return GestureDetector(
                    onTap: () => setState(() {
                      _seciliSure = s;
                      _ozelSure = false;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: sel
                            ? const Color(0xFF4DB8A0)
                            : const Color(0xFFF7FAF9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: sel
                              ? const Color(0xFF4DB8A0)
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Text(
                        '$s dk',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  );
                }),
                // Özel süre
                GestureDetector(
                  onTap: () => setState(() {
                    _ozelSure = true;
                    _seciliSure = null;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _ozelSure
                          ? const Color(0xFF4DB8A0)
                          : const Color(0xFFF7FAF9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _ozelSure
                            ? const Color(0xFF4DB8A0)
                            : Colors.grey.shade200,
                      ),
                    ),
                    child: Text(
                      'Diğer',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _ozelSure ? Colors.white : Colors.grey.shade600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_ozelSure) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _ozelSureCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'Dakika girin',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade400,
                  ),
                  prefixIcon: const Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: Color(0xFF4DB8A0),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF7FAF9),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFF4DB8A0),
                      width: 1.5,
                    ),
                  ),
                ),
                style: const TextStyle(fontSize: 13),
              ),
            ],

            const SizedBox(height: 20),

            // ── Şiddet / MET ──
            Row(
              children: [
                _sectionLabel('Şiddet'),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _showMetAciklama,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4DB8A0).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFF4DB8A0).withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 13,
                          color: Color(0xFF4DB8A0),
                        ),
                        SizedBox(width: 3),
                        Text(
                          'MET',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF4DB8A0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Column(
              children: _siddetler.map((s) {
                final sel = _seciliSiddet == s['label'];
                final color = Color(s['color'] as int);
                return GestureDetector(
                  onTap: () => setState(() {
                    _seciliSiddet = s['label'] as String;
                    _seciliSiddetMet = s['met'] as String;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: sel
                          ? color.withOpacity(0.12)
                          : const Color(0xFFF7FAF9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: sel ? color : Colors.grey.shade200,
                        width: sel ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Renk göstergesi
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            s['label'] as String,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: sel
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: sel ? color : Colors.grey.shade700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            s['met'] as String,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          sel
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 18,
                          color: sel ? color : Colors.grey.shade400,
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            // ── Belirtiler ──
            _sectionLabel('Egzersiz Sırasında Belirti Yaşadınız mı?'),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _showBelirtiSelector,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: _seciliBelirtiler.isEmpty
                      ? const Color(0xFFF7FAF9)
                      : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _seciliBelirtiler.isEmpty
                        ? Colors.grey.shade200
                        : Colors.orange.shade300,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: _seciliBelirtiler.isEmpty
                          ? Colors.grey.shade400
                          : Colors.orange.shade400,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _seciliBelirtiler.isEmpty
                            ? 'Belirti seç (opsiyonel)'
                            : _seciliBelirtiler.join('  •  '),
                        style: TextStyle(
                          fontSize: 13,
                          color: _seciliBelirtiler.isEmpty
                              ? Colors.grey.shade400
                              : Colors.orange.shade700,
                          fontWeight: _seciliBelirtiler.isEmpty
                              ? FontWeight.normal
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: _seciliBelirtiler.isEmpty
                          ? Colors.grey.shade400
                          : Colors.orange.shade400,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // ── Notlar ──
            _sectionLabel('Notlar'),
            TextField(
              controller: _notlarController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Aktivite hakkında ek notlar...',
                hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                filled: true,
                fillColor: const Color(0xFFF7FAF9),
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFF4DB8A0),
                    width: 1.5,
                  ),
                ),
              ),
              style: const TextStyle(fontSize: 13),
            ),

            const SizedBox(height: 24),

            // ── Kaydet ──
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4DB8A0),
                  disabledBackgroundColor: const Color(
                    0xFF4DB8A0,
                  ).withOpacity(0.5),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Text(
                        widget.existing != null
                            ? 'Güncelle'
                            : 'Aktiviteyi Kaydet',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Color(0xFF2C3E35),
      ),
    ),
  );
}
