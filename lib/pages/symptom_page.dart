import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mycadd/services/auth_service.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'home_page.dart';
import 'health_tracking_page.dart';
import 'daily_information_page.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Semptom modeli
// ─────────────────────────────────────────────────────────────────────────────

class _SemptomDef {
  final String ad;
  final IconData icon;
  final Color renk;
  const _SemptomDef(this.ad, this.icon, this.renk);
}

const _liste = [
  _SemptomDef('Göğüs ağrısı', Icons.favorite_border, Color(0xFFB71C1C)),
  _SemptomDef('Nefes darlığı', Icons.air_outlined, Color(0xFF0D47A1)),
  _SemptomDef('Çarpıntı', Icons.monitor_heart_outlined, Color(0xFFC62828)),
  _SemptomDef('Yorgunluk', Icons.battery_2_bar_outlined, Color(0xFF4527A0)),
  _SemptomDef('Bulantı', Icons.sick_outlined, Color(0xFF1B5E20)),
  _SemptomDef('Kusma', Icons.warning_amber_outlined, Color(0xFF004D40)),
  _SemptomDef('Baş dönmesi', Icons.rotate_right_rounded, Color(0xFFBF360C)),
  _SemptomDef('Soğuk terleme', Icons.water_outlined, Color(0xFF01579B)),
  _SemptomDef('Bacak şişliği', Icons.accessibility_outlined, Color(0xFF1A237E)),
  _SemptomDef('Uyku bozukluğu', Icons.bedtime_outlined, Color(0xFF3E2723)),
  _SemptomDef('Baş ağrısı', Icons.psychology_outlined, Color(0xFF880E4F)),
  _SemptomDef('Diğer', Icons.add_circle_outline, Color(0xFF37474F)),
];

Color _sRenk(int v) {
  if (v <= 3) return const Color(0xFF388E3C);
  if (v <= 6) return const Color(0xFFF57C00);
  return const Color(0xFFD32F2F);
}

String _sEtiket(int v) {
  if (v <= 3) return 'Hafif';
  if (v <= 6) return 'Orta';
  return 'Şiddetli';
}

// ─────────────────────────────────────────────────────────────────────────────
//  Sayfa
// ─────────────────────────────────────────────────────────────────────────────

class SemptomTakibiPage extends StatefulWidget {
  const SemptomTakibiPage({super.key});
  @override
  State<SemptomTakibiPage> createState() => _SemptomTakibiPageState();
}

class _SemptomTakibiPageState extends State<SemptomTakibiPage>
    with SingleTickerProviderStateMixin {
  final _db = FirebaseFirestore.instance;
  final _auth = AuthService();
  final _hs = HastalikService();

  List<Map<String, dynamic>> _kayitlar = [];
  Map<String, int> _ayIstat = {};
  bool _yukleniyor = true;

  late AnimationController _fabCtrl;
  late Animation<double> _fabAnim;

  @override
  void initState() {
    super.initState();
    _fabCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _fabAnim = Tween<double>(
      begin: 1.0,
      end: 0.93,
    ).animate(CurvedAnimation(parent: _fabCtrl, curve: Curves.easeInOut));
    _yukle();
  }

  @override
  void dispose() {
    _fabCtrl.dispose();
    super.dispose();
  }

  // ── Firebase ───────────────────────────────────────────────────────────────

  Future<void> _yukle() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await _db
          .collection('kullanicilar')
          .doc(uid)
          .collection('semptomlar')
          .orderBy('tarih', descending: true)
          .get();

      final now = DateTime.now();
      final Map<String, int> istat = {};

      final list = snap.docs.map((d) {
        final data = d.data();
        final tarih = (data['tarih'] as Timestamp?)?.toDate();
        final semList = List<Map<String, dynamic>>.from(
          (data['semptomlar'] as List? ?? []).map(
            (s) => Map<String, dynamic>.from(s as Map),
          ),
        );

        if (tarih != null &&
            tarih.year == now.year &&
            tarih.month == now.month) {
          for (final s in semList) {
            final a = s['ad'] as String? ?? '';
            istat[a] = (istat[a] ?? 0) + 1;
          }
        }
        return {
          'id': d.id,
          'tarih': tarih,
          'semptomlar': semList,
          'notlar': data['notlar'] ?? '',
        };
      }).toList();

      setState(() {
        _kayitlar = list;
        _ayIstat = istat;
        _yukleniyor = false;
      });
    } catch (_) {
      setState(() => _yukleniyor = false);
    }
  }

  Future<void> _sil(String id) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db
        .collection('kullanicilar')
        .doc(uid)
        .collection('semptomlar')
        .doc(id)
        .delete();
    setState(() => _kayitlar.removeWhere((k) => k['id'] == id));
    if (!mounted) return;
    _snack('Kayıt silindi');
  }

  void _ekleSheet() => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _GirisSheet(
      onKaydet: (kayit) async {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) return;
        final fsKayit = Map<String, dynamic>.from(kayit);
        if (fsKayit['tarih'] is DateTime) {
          fsKayit['tarih'] = Timestamp.fromDate(fsKayit['tarih'] as DateTime);
        }
        final ref = await _db
            .collection('kullanicilar')
            .doc(uid)
            .collection('semptomlar')
            .add({
              ...fsKayit,
              'olusturulmaTarihi': FieldValue.serverTimestamp(),
            });

        final now = DateTime.now();
        final tarih = kayit['tarih'] as DateTime?;
        setState(() {
          _kayitlar.insert(0, {'id': ref.id, ...kayit});
          if (tarih != null &&
              tarih.year == now.year &&
              tarih.month == now.month) {
            for (final s
                in (kayit['semptomlar'] as List<Map<String, dynamic>>)) {
              final a = s['ad'] as String;
              _ayIstat[a] = (_ayIstat[a] ?? 0) + 1;
            }
          }
        });
        if (mounted) _snack('Semptom kaydedildi');
      },
    ),
  );

  Future<void> _gunlukGit() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await _auth.getUserData(uid);
      if (!doc.exists) return;
      final profil = (doc.data() as Map<String, dynamic>)['profil'] as Map?;
      final adi = profil?['kalpHastaligi'] as String?;
      if (adi == null || adi.isEmpty) return;
      final det = await _hs.getHastalikDetayByAd(adi);
      if (det == null || !mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              GunlukBilgilerPage(hastalikId: det['id'], hastalikAdi: adi),
        ),
      );
    } catch (_) {}
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F4F7),
      appBar: _appBar(),
      body: _yukleniyor
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF4DB8A0)),
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Column(
                      children: [
                        _baslikSatir(),
                        if (_top3.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          _grafikKarti(),
                        ],
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
                _kayitlar.isEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: _bosEkran(),
                      )
                    : SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (_, i) => _kayitKarti(_kayitlar[i]),
                            childCount: _kayitlar.length,
                          ),
                        ),
                      ),
              ],
            ),
      floatingActionButton: ScaleTransition(
        scale: _fabAnim,
        child: GestureDetector(
          onTapDown: (_) => _fabCtrl.forward(),
          onTapUp: (_) {
            _fabCtrl.reverse();
            _ekleSheet();
          },
          onTapCancel: () => _fabCtrl.reverse(),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(
              color: const Color(0xFF4DB8A0),
              borderRadius: BorderRadius.circular(25),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4DB8A0).withOpacity(0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.add_rounded, color: Colors.white, size: 20),
                SizedBox(width: 6),
                Text(
                  'Semptom Kaydet',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _altBar(),
    );
  }

  // ── Üst başlık satırı ─────────────────────────────────────────────────────

  Widget _baslikSatir() => Row(
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF4DB8A0),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          'Semptom Takibi',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.3,
          ),
        ),
      ),
      const Spacer(),
      _geriBtn(),
    ],
  );

  // ── Grafik kartı ───────────────────────────────────────────────────────────

  List<MapEntry<String, int>> get _top3 {
    final s = _ayIstat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return s.take(3).toList();
  }

  Widget _grafikKarti() {
    final top = _top3;
    final maxVal = top.first.value;
    final now = DateTime.now();
    const aylar = [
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
    final barRenkler = [
      const Color(0xFF1565C0),
      const Color(0xFFAD1457),
      const Color(0xFF2E7D32),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Başlık
          Row(
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                color: Color(0xFF4DB8A0),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                '${aylar[now.month - 1]} ${now.year}  –  En Sık Semptomlar',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A2B3C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Bu ayki kayıtlardan elde edilmiştir',
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          ),
          const Divider(height: 20, color: Color(0xFFF0F2F5)),

          // Barlar
          ...List.generate(top.length, (i) {
            final e = top[i];
            final ratio = e.value / maxVal;
            final renk = barRenkler[i % barRenkler.length];
            final sem = _liste.firstWhere(
              (s) => s.ad == e.key,
              orElse: () => _liste.last,
            );

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: renk.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(sem.icon, size: 15, color: renk),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          e.key,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1A2B3C),
                          ),
                        ),
                      ),
                      Text(
                        '${e.value} kayıt',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  LayoutBuilder(
                    builder: (_, c) => Stack(
                      children: [
                        Container(
                          width: c.maxWidth,
                          height: 6,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0F2F5),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: ratio,
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: renk,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),

          // Footer
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 11,
                color: Colors.grey[400],
              ),
              const SizedBox(width: 4),
              Text(
                'Yalnızca bu ayki kayıtlar yansıtılmaktadır',
                style: TextStyle(fontSize: 10, color: Colors.grey[400]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Kayıt kartı ────────────────────────────────────────────────────────────

  Widget _kayitKarti(Map<String, dynamic> k) {
    final semler = List<Map<String, dynamic>>.from(k['semptomlar'] ?? []);
    int maxS = 0;
    for (final s in semler) {
      final v = s['siddet'] as int? ?? 0;
      if (v > maxS) maxS = v;
    }
    final accent = maxS >= 7
        ? const Color(0xFFD32F2F)
        : maxS >= 4
        ? const Color(0xFFF57C00)
        : const Color(0xFF388E3C);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: accent, width: 3.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tarih + şiddet etiketi
            Row(
              children: [
                Icon(
                  Icons.access_time_rounded,
                  size: 13,
                  color: Colors.grey[400],
                ),
                const SizedBox(width: 5),
                Text(
                  _formatTarih(k['tarih'] as DateTime?),
                  style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                ),
                const Spacer(),
                if (maxS > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: accent.withOpacity(0.25),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _sEtiket(maxS),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: accent,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Semptom satırları
            ...semler.map((s) {
              final ad = s['ad'] as String;
              final siddet = s['siddet'] as int? ?? 1;
              final rk = _sRenk(siddet);
              final sem = _liste.firstWhere(
                (x) => x.ad == ad,
                orElse: () => _liste.last,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: sem.renk.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(sem.icon, size: 14, color: sem.renk),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ad,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1A2B3C),
                        ),
                      ),
                    ),
                    // Mini progress + sayı
                    SizedBox(
                      width: 90,
                      child: Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: siddet / 10,
                                minHeight: 5,
                                backgroundColor: const Color(0xFFF0F2F5),
                                valueColor: AlwaysStoppedAnimation<Color>(rk),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$siddet/10',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: rk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),

            // Notlar
            if ((k['notlar'] as String).isNotEmpty) ...[
              const Divider(height: 14, color: Color(0xFFF5F5F5)),
              Text(
                k['notlar'],
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[500],
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],

            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                GestureDetector(
                  onTap: () => _silOnay(k['id']),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.red.shade100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 14,
                          color: Colors.red.shade400,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Sil',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.red.shade400,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Boş ekran ──────────────────────────────────────────────────────────────

  Widget _bosEkran() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: const Color(0xFF4DB8A0).withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.monitor_heart_outlined,
            size: 34,
            color: Color(0xFF4DB8A0),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Kayıt bulunamadı',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A2B3C),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Semptomlarınızı düzenli olarak kaydedin.',
          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
        ),
      ],
    ),
  );

  // ── Onaylı sil ─────────────────────────────────────────────────────────────

  Future<void> _silOnay(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Kaydı Sil',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Bu semptom kaydı silinecektir.',
          style: TextStyle(fontSize: 13, color: Color(0xFF4A5568)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'İptal',
              style: TextStyle(color: Color(0xFF718096)),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE53935),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Sil',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await _sil(id);
  }

  // ── Yardımcılar ────────────────────────────────────────────────────────────

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: const Color(0xFF4DB8A0),
      behavior: SnackBarBehavior.floating,
    ),
  );

  String _formatTarih(DateTime? dt) {
    if (dt == null) return '—';
    const ay = [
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
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${ay[dt.month - 1]} ${dt.year}  ·  $h:$m';
  }

  Widget _geriBtn() => GestureDetector(
    onTap: () => Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const SaglikTakibiPage()),
    ),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF4DB8A0), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 12,
            color: Color(0xFF4DB8A0),
          ),
          SizedBox(width: 5),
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
  );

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

  Widget _altBar() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      border: const Border(top: BorderSide(color: Color(0xFF4DB8A0), width: 1)),
      boxShadow: [
        BoxShadow(
          color: Colors.grey.withOpacity(0.2),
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

  Widget _navItem(int idx, String path, String label) {
    final sel = idx == 1;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (idx == 0)
            _gunlukGit();
          else if (idx == 1)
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

// ─────────────────────────────────────────────────────────────────────────────
//  Semptom Giriş Sheet  –  klinik / MHRS tarzı
// ─────────────────────────────────────────────────────────────────────────────

class _GirisSheet extends StatefulWidget {
  final Function(Map<String, dynamic>) onKaydet;
  const _GirisSheet({required this.onKaydet});
  @override
  State<_GirisSheet> createState() => _GirisSheetState();
}

class _GirisSheetState extends State<_GirisSheet> {
  // semptom adı → şiddet (1-10)
  final Map<String, int> _secili = {};
  // şiddet paneli açık olan semptom
  String? _acik;
  final _notCtrl = TextEditingController();
  bool _kaydediyor = false;

  @override
  void dispose() {
    _notCtrl.dispose();
    super.dispose();
  }

  void _toggling(String ad) {
    setState(() {
      if (_secili.containsKey(ad)) {
        _secili.remove(ad);
        if (_acik == ad) _acik = null;
      } else {
        _secili[ad] = 5;
        _acik = ad;
      }
    });
  }

  Future<void> _kaydet() async {
    if (_secili.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('En az bir semptom seçiniz'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _kaydediyor = true);
    await widget.onKaydet({
      'semptomlar': _secili.entries
          .map((e) => {'ad': e.key, 'siddet': e.value})
          .toList(),
      'notlar': _notCtrl.text.trim(),
      'tarih': DateTime.now(),
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF2F4F7),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(18),
          topRight: Radius.circular(18),
        ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Tutamaç + Başlık ────────────────────────────────────────────
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 3,
                        height: 20,
                        decoration: BoxDecoration(
                          color: const Color(0xFF4DB8A0),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Semptom Bildirimi',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1A2B3C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(left: 13),
                    child: Text(
                      _bugunStr(),
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // ── Açıklama ────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Bugün yaşadığınız semptomları seçin.',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ),

            // ── Semptom listesi ─────────────────────────────────────────────
            Container(
              color: Colors.white,
              child: Column(
                children: List.generate(_liste.length, (i) {
                  final sem = _liste[i];
                  final sel = _secili.containsKey(sem.ad);
                  final sid = _secili[sem.ad] ?? 5;
                  final panelAcik = _acik == sem.ad && sel;
                  final isLast = i == _liste.length - 1;

                  return Column(
                    children: [
                      // Semptom satırı
                      InkWell(
                        onTap: () => _toggling(sem.ad),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              // İkon kutu
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: sel
                                      ? sem.renk.withOpacity(0.12)
                                      : const Color(0xFFF2F4F7),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  sem.icon,
                                  size: 17,
                                  color: sel ? sem.renk : Colors.grey.shade500,
                                ),
                              ),
                              const SizedBox(width: 14),
                              // Ad
                              Expanded(
                                child: Text(
                                  sem.ad,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: sel
                                        ? const Color(0xFF1A2B3C)
                                        : const Color(0xFF6B7280),
                                  ),
                                ),
                              ),
                              // Şiddet rozeti (seçiliyse)
                              if (sel) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _sRenk(sid).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: _sRenk(sid).withOpacity(0.3),
                                    ),
                                  ),
                                  child: Text(
                                    '$sid/10',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: _sRenk(sid),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Şiddet paneli aç/kapat
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => setState(
                                    () => _acik = panelAcik ? null : sem.ad,
                                  ),
                                  child: Icon(
                                    panelAcik
                                        ? Icons.expand_less_rounded
                                        : Icons.tune_rounded,
                                    size: 18,
                                    color: Colors.grey[400],
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              // Checkbox
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: sel ? sem.renk : Colors.transparent,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: sel
                                        ? sem.renk
                                        : Colors.grey.shade300,
                                    width: 1.5,
                                  ),
                                ),
                                child: sel
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Şiddet paneli (açıksa)
                      if (panelAcik) _siddetPaneli(sem.ad, sid, sem.renk),

                      // Ayraç
                      if (!isLast)
                        Divider(
                          indent: 20,
                          endIndent: 20,
                          height: 0,
                          color: Colors.grey.shade100,
                        ),
                    ],
                  );
                }),
              ),
            ),

            const SizedBox(height: 8),

            // ── Seçilen özet ────────────────────────────────────────────────
            if (_secili.isNotEmpty) _ozet(),

            const SizedBox(height: 8),

            // ── Notlar ──────────────────────────────────────────────────────
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Notlar',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF374151),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notCtrl,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Ek açıklama veya not ekleyebilirsiniz...',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[400],
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF9FAFB),
                      contentPadding: const EdgeInsets.all(12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: Color(0xFF4DB8A0),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ── Kaydet ──────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _kaydediyor ? null : _kaydet,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4DB8A0),
                    disabledBackgroundColor: const Color(
                      0xFF4DB8A0,
                    ).withOpacity(0.45),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _kaydediyor
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Kaydet',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Şiddet paneli ─────────────────────────────────────────────────────────

  Widget _siddetPaneli(String ad, int siddet, Color semRenk) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 12, color: Colors.grey.shade100),
          Row(
            children: [
              Text(
                'Şiddet seviyesi:  ',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
              Text(
                '$siddet/10  ·  ${_sEtiket(siddet)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _sRenk(siddet),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 1-10 butonlar
          Row(
            children: List.generate(10, (i) {
              final val = i + 1;
              final aktif = siddet == val;
              final rc = _sRenk(val);
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _secili[ad] = val),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    height: 36,
                    decoration: BoxDecoration(
                      color: aktif ? rc : rc.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: aktif ? rc : rc.withOpacity(0.18),
                        width: aktif ? 1.5 : 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '$val',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: aktif ? FontWeight.w800 : FontWeight.w500,
                          color: aktif ? Colors.white : rc,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // ── Seçilen özet ──────────────────────────────────────────────────────────

  Widget _ozet() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 14,
                decoration: BoxDecoration(
                  color: const Color(0xFF4DB8A0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Seçilen Belirtiler  (${_secili.length})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A2B3C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._secili.entries.map((e) {
            final sem = _liste.firstWhere(
              (s) => s.ad == e.key,
              orElse: () => _liste.last,
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  Icon(sem.icon, size: 14, color: sem.renk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      e.key,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF374151),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 90,
                    child: Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: e.value / 10,
                              minHeight: 5,
                              backgroundColor: const Color(0xFFF0F2F5),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                _sRenk(e.value),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${e.value}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _sRenk(e.value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  String _bugunStr() {
    final now = DateTime.now();
    const aylar = [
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
    final h = now.hour.toString().padLeft(2, '0');
    final m = now.minute.toString().padLeft(2, '0');
    return '${now.day} ${aylar[now.month - 1]} ${now.year}  ·  $h:$m';
  }
}
