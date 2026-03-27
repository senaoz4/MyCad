import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mycadd/services/auth_service.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'home_page.dart';
import 'health_tracking_page.dart';
import 'daily_information_page.dart';

class RandevuBilgileriPage extends StatefulWidget {
  const RandevuBilgileriPage({super.key});

  @override
  State<RandevuBilgileriPage> createState() => _RandevuBilgileriPageState();
}

class _RandevuBilgileriPageState extends State<RandevuBilgileriPage>
    with TickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final HastalikService _hastalikService = HastalikService();

  List<Map<String, dynamic>> _randevular = [];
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
    _loadRandevular();
  }

  @override
  void dispose() {
    _fabAnimController.dispose();
    super.dispose();
  }

  Future<void> _loadRandevular() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final snapshot = await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .collection('randevular')
          .get();

      final now = DateTime.now();

      List<Map<String, dynamic>> yaklasanlar = [];
      List<Map<String, dynamic>> gecmisler = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final tarih = (data['tarih'] as Timestamp?)?.toDate();
        final item = {
          'id': doc.id,
          'baslik': data['baslik'] ?? '',
          'doktor': data['doktor'] ?? '',
          'hastane': data['hastane'] ?? '',
          'tarih': tarih,
          'notlar': data['notlar'] ?? '',
        };

        if (tarih != null && tarih.isBefore(now)) {
          gecmisler.add(item);
        } else {
          yaklasanlar.add(item);
        }
      }

      // Yaklaşanlar: en yakın tarih en üste (artan sıra)
      yaklasanlar.sort((a, b) {
        final aDate = a['tarih'] as DateTime?;
        final bDate = b['tarih'] as DateTime?;
        if (aDate == null || bDate == null) return 0;
        return aDate.compareTo(bDate);
      });

      // Geçmişler: en yakın geçmiş tarih önce (azalan sıra)
      gecmisler.sort((a, b) {
        final aDate = a['tarih'] as DateTime?;
        final bDate = b['tarih'] as DateTime?;
        if (aDate == null || bDate == null) return 0;
        return bDate.compareTo(aDate);
      });

      setState(() {
        _randevular = [...yaklasanlar, ...gecmisler];
        _isLoading = false;
      });
    } catch (e) {
      print('❌ Randevular yüklenirken hata: $e');
      setState(() => _isLoading = false);
    }
  }

  void _sortAndSetRandevular(List<Map<String, dynamic>> liste) {
    final now = DateTime.now();
    List<Map<String, dynamic>> yaklasanlar = [];
    List<Map<String, dynamic>> gecmisler = [];

    for (var item in liste) {
      final tarih = item['tarih'] as DateTime?;
      if (tarih != null && tarih.isBefore(now)) {
        gecmisler.add(item);
      } else {
        yaklasanlar.add(item);
      }
    }

    yaklasanlar.sort((a, b) {
      final aDate = a['tarih'] as DateTime?;
      final bDate = b['tarih'] as DateTime?;
      if (aDate == null || bDate == null) return 0;
      return aDate.compareTo(bDate);
    });

    gecmisler.sort((a, b) {
      final aDate = a['tarih'] as DateTime?;
      final bDate = b['tarih'] as DateTime?;
      if (aDate == null || bDate == null) return 0;
      return bDate.compareTo(aDate);
    });

    setState(() {
      _randevular = [...yaklasanlar, ...gecmisler];
    });
  }

  Future<void> _deleteRandevu(String id) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .collection('randevular')
          .doc(id)
          .delete();

      final updated = List<Map<String, dynamic>>.from(_randevular)
        ..removeWhere((r) => r['id'] == id);
      _sortAndSetRandevular(updated);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Randevu silindi'),
          backgroundColor: Color(0xFF4DB8A0),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      print('❌ Randevu silinirken hata: $e');
    }
  }

  void _showAddRandevuSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AddRandevuSheet(
        onSaved: (randevu) async {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) return;

          try {
            final docRef = await _firestore
                .collection('kullanicilar')
                .doc(user.uid)
                .collection('randevular')
                .add({
                  'baslik': randevu['baslik'],
                  'doktor': randevu['doktor'],
                  'hastane': randevu['hastane'],
                  'tarih': Timestamp.fromDate(randevu['tarih'] as DateTime),
                  'notlar': randevu['notlar'],
                  'olusturulmaTarihi': FieldValue.serverTimestamp(),
                });

            final updated = List<Map<String, dynamic>>.from(_randevular)
              ..add({'id': docRef.id, ...randevu});
            _sortAndSetRandevular(updated);

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Randevu eklendi!'),
                backgroundColor: Color(0xFF4DB8A0),
                behavior: SnackBarBehavior.floating,
              ),
            );
          } catch (e) {
            print('❌ Randevu eklenirken hata: $e');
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
      final profil = data['profil'] as Map<String, dynamic>?;
      final hastalikAdi = profil?['kalpHastaligi'] as String?;

      if (hastalikAdi == null || hastalikAdi.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lütfen önce profil bilgilerinizi tamamlayın'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final hastalikDetay = await _hastalikService.getHastalikDetayByAd(
        hastalikAdi,
      );
      if (hastalikDetay == null) return;

      final hastalikId = hastalikDetay['id'] as String;

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => GunlukBilgilerPage(
            hastalikId: hastalikId,
            hastalikAdi: hastalikAdi,
          ),
        ),
      );
    } catch (e) {
      print('❌ Günlük bilgiler sayfasına geçiş hatası: $e');
    }
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '—';
    final weekdays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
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
    final weekday = weekdays[dt.weekday - 1];
    final month = months[dt.month - 1];
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$weekday, ${dt.day} $month ${dt.year}  •  $hour:$minute';
  }

  bool _isGecmis(DateTime? dt) {
    if (dt == null) return false;
    return dt.isBefore(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF9),
      appBar: AppBar(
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
            padding: const EdgeInsets.only(right: 8.0),
            child: GestureDetector(
              onTap: () {},
              child: Image.asset(
                'assets/bildirim.png',
                width: 50,
                height: 50,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                    'Randevu Bilgileri',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SaglikTakibiPage(),
                      ),
                    );
                  },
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
                : _randevular.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    itemCount: _randevular.length,
                    itemBuilder: (context, index) {
                      final r = _randevular[index];
                      final gecmis = _isGecmis(r['tarih'] as DateTime?);
                      return _buildRandevuCard(r, gecmis, index);
                    },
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
            _showAddRandevuSheet();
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
                  'Yeni Randevu',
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

  Widget _buildEmptyState() {
    return Center(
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
              Icons.calendar_month_outlined,
              size: 42,
              color: Color(0xFF4DB8A0),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Henüz randevu eklenmedi',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2C3E35),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Aşağıdaki butona tıklayarak\nilk randevunuzu ekleyin.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[500],
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRandevuCard(Map<String, dynamic> r, bool gecmis, int index) {
    final DateTime? tarih = r['tarih'] as DateTime?;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: gecmis
              ? Colors.grey.shade200
              : const Color(0xFF4DB8A0).withOpacity(0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: gecmis
                ? Colors.black.withOpacity(0.04)
                : const Color(0xFF4DB8A0).withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: gecmis
                  ? Colors.grey.shade100
                  : const Color(0xFF4DB8A0).withOpacity(0.08),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(17),
                topRight: Radius.circular(17),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 15,
                  color: gecmis ? Colors.grey : const Color(0xFF4DB8A0),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _formatDateTime(tarih),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: gecmis ? Colors.grey : const Color(0xFF2C7A65),
                    ),
                  ),
                ),
                if (gecmis)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Geçmiş',
                      style: TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4DB8A0).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Yaklaşan',
                      style: TextStyle(
                        fontSize: 10,
                        color: Color(0xFF2C7A65),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r['baslik'] ?? '—',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: gecmis ? Colors.grey : const Color(0xFF1A2E28),
                  ),
                ),
                if ((r['doktor'] as String).isNotEmpty ||
                    (r['hastane'] as String).isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if ((r['doktor'] as String).isNotEmpty) ...[
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 14,
                          color: Color(0xFF4DB8A0),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          r['doktor'],
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                      if ((r['doktor'] as String).isNotEmpty &&
                          (r['hastane'] as String).isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4DB8A0),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      if ((r['hastane'] as String).isNotEmpty) ...[
                        const Icon(
                          Icons.local_hospital_outlined,
                          size: 14,
                          color: Color(0xFF4DB8A0),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            r['hastane'],
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if ((r['notlar'] as String).isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FAF7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      r['notlar'],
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
                    Tooltip(
                      message: 'Bildirim özelliği yakında aktif olacak',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FAF7),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF4DB8A0).withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 15,
                              color: Color(0xFF4DB8A0),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Hatırlatıcı',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF4DB8A0),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _confirmDelete(r['id'] as String),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 15,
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
        ],
      ),
    );
  }

  Future<void> _confirmDelete(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Randevuyu Sil'),
        content: const Text('Bu randevuyu silmek istediğinizden emin misiniz?'),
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

    if (confirm == true) await _deleteRandevu(id);
  }

  Widget _buildBottomNav() {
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
        child: Container(
          height: 70,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            children: [
              GestureDetector(
                onTap: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const HomePage()),
                    (route) => false,
                  );
                },
                child: SizedBox(
                  width: 60,
                  child: Image.asset('assets/evlogo.png', fit: BoxFit.contain),
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildNavItem(
                      index: 0,
                      imagePath: 'assets/gunlukbilgiler.png',
                      label: 'Günlük Bilgiler',
                    ),
                    _buildNavItem(
                      index: 1,
                      imagePath: 'assets/sagliktakibi.png',
                      label: 'Sağlık Takibi',
                    ),
                    _buildNavItem(
                      index: 2,
                      imagePath: 'assets/acilrehberi.png',
                      label: 'Acil Rehberi',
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

  Widget _buildNavItem({
    required int index,
    required String imagePath,
    required String label,
  }) {
    final bool isSelected = index == 1;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (index == 0) {
            _navigateToGunlukBilgiler();
          } else if (index == 1) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const SaglikTakibiPage()),
            );
          }
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          decoration: BoxDecoration(
            color: isSelected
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
                  color: isSelected ? const Color(0xFF4DB8A0) : Colors.black,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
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

//  Randevu Ekleme Butonu
class _AddRandevuSheet extends StatefulWidget {
  final Function(Map<String, dynamic>) onSaved;
  const _AddRandevuSheet({required this.onSaved});

  @override
  State<_AddRandevuSheet> createState() => _AddRandevuSheetState();
}

class _AddRandevuSheetState extends State<_AddRandevuSheet> {
  final _formKey = GlobalKey<FormState>();
  final _baslikController = TextEditingController();
  final _doktorController = TextEditingController();
  final _hastaneController = TextEditingController();
  final _notlarController = TextEditingController();

  DateTime? _selectedDate;
  int _selectedHour = 9;
  int _selectedMinute = 0;
  bool _timeSelected = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _baslikController.dispose();
    _doktorController.dispose();
    _hastaneController.dispose();
    _notlarController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF4DB8A0),
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  void _showTimePicker() {
    // Geçici değişkenler — dialog kapanana kadar state'i kirletme
    int tempHour = _selectedHour;
    int tempMinute = _selectedMinute;

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Saat Seçin',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A2E28),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 180,
                  child: Row(
                    children: [
                      // Saat wheel
                      Expanded(
                        child: StatefulBuilder(
                          builder: (context, setLocal) {
                            return ListWheelScrollView.useDelegate(
                              itemExtent: 48,
                              perspective: 0.003,
                              diameterRatio: 1.6,
                              physics: const FixedExtentScrollPhysics(),
                              controller: FixedExtentScrollController(
                                initialItem: tempHour,
                              ),
                              onSelectedItemChanged: (i) {
                                tempHour = i;
                              },
                              childDelegate: ListWheelChildBuilderDelegate(
                                childCount: 24,
                                builder: (context, index) => _wheelItem(
                                  index.toString().padLeft(2, '0'),
                                  index == tempHour,
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      // Ayraç
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          ':',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF4DB8A0),
                          ),
                        ),
                      ),

                      // Dakika
                      Expanded(
                        child: StatefulBuilder(
                          builder: (context, setLocal) {
                            return ListWheelScrollView.useDelegate(
                              itemExtent: 48,
                              perspective: 0.003,
                              diameterRatio: 1.6,
                              physics: const FixedExtentScrollPhysics(),
                              controller: FixedExtentScrollController(
                                initialItem: tempMinute ~/ 5,
                              ),
                              onSelectedItemChanged: (i) {
                                tempMinute = i * 5;
                              },
                              childDelegate: ListWheelChildBuilderDelegate(
                                childCount: 12, // 0,5,10...55
                                builder: (context, index) => _wheelItem(
                                  (index * 5).toString().padLeft(2, '0'),
                                  index * 5 == tempMinute,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // Seçim çizgisi göstergesi
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Seçilen: ',
                        style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                      ),
                      Text(
                        '${tempHour.toString().padLeft(2, '0')}:${tempMinute.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4DB8A0),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'İptal',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _selectedHour = tempHour;
                            _selectedMinute = tempMinute;
                            _timeSelected = true;
                          });
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4DB8A0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Tamam',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _wheelItem(String text, bool isSelected) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: isSelected
            ? BoxDecoration(
                color: const Color(0xFF4DB8A0).withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              )
            : null,
        child: Text(
          text,
          style: TextStyle(
            fontSize: isSelected ? 22 : 17,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
            color: isSelected ? const Color(0xFF4DB8A0) : Colors.grey.shade400,
          ),
        ),
      ),
    );
  }

  String _formatSelectedDate() {
    if (_selectedDate == null) return 'Tarih seçin';
    final months = [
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
    return '${_selectedDate!.day} ${months[_selectedDate!.month - 1]} ${_selectedDate!.year}';
  }

  String _formatSelectedTime() {
    if (!_timeSelected) return 'Saat seçin';
    return '${_selectedHour.toString().padLeft(2, '0')}:${_selectedMinute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null || !_timeSelected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen tarih ve saat seçin'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final dt = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      _selectedHour,
      _selectedMinute,
    );

    await widget.onSaved({
      'baslik': _baslikController.text.trim(),
      'doktor': _doktorController.text.trim(),
      'hastane': _hastaneController.text.trim(),
      'tarih': dt,
      'notlar': _notlarController.text.trim(),
    });

    if (mounted) Navigator.pop(context);
  }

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
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Tutamaç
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

              const Text(
                'Yeni Randevu',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1A2E28),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Randevu bilgilerinizi girin',
                style: TextStyle(fontSize: 13, color: Colors.grey[500]),
              ),
              const SizedBox(height: 20),

              _buildLabel('Randevu Başlığı *'),
              _buildTextField(
                controller: _baslikController,
                hint: 'ör. Kardiyoloji Kontrolü',
                icon: Icons.medical_services_outlined,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Başlık gerekli' : null,
              ),
              const SizedBox(height: 14),

              // Tarih & Saat — yan yana
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Tarih *'),
                        GestureDetector(
                          onTap: _pickDate,
                          child: _buildPickerBox(
                            icon: Icons.calendar_today_rounded,
                            text: _formatSelectedDate(),
                            isEmpty: _selectedDate == null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Saat *'),
                        GestureDetector(
                          onTap: _showTimePicker,
                          child: _buildPickerBox(
                            icon: Icons.access_time_rounded,
                            text: _formatSelectedTime(),
                            isEmpty: !_timeSelected,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              _buildLabel('Doktor Adı'),
              _buildTextField(
                controller: _doktorController,
                hint: 'ör. Dr. Ahmet Yılmaz',
                icon: Icons.person_outline_rounded,
              ),
              const SizedBox(height: 14),

              _buildLabel('Hastane / Klinik'),
              _buildTextField(
                controller: _hastaneController,
                hint: 'ör. Ankara Şehir Hastanesi',
                icon: Icons.local_hospital_outlined,
              ),
              const SizedBox(height: 14),

              _buildLabel('Notlar'),
              TextFormField(
                controller: _notlarController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Randevu ile ilgili ek notlar...',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade400,
                  ),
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
                      : const Text(
                          'Randevuyu Kaydet',
                          style: TextStyle(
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
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF2C3E35),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
        prefixIcon: Icon(icon, size: 18, color: const Color(0xFF4DB8A0)),
        filled: true,
        fillColor: const Color(0xFFF7FAF9),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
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
          borderSide: const BorderSide(color: Color(0xFF4DB8A0), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
      ),
      style: const TextStyle(fontSize: 13),
    );
  }

  Widget _buildPickerBox({
    required IconData icon,
    required String text,
    required bool isEmpty,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAF9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isEmpty ? Colors.grey.shade200 : const Color(0xFF4DB8A0),
          width: isEmpty ? 1 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: isEmpty ? Colors.grey.shade400 : const Color(0xFF4DB8A0),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                color: isEmpty ? Colors.grey.shade400 : const Color(0xFF1A2E28),
                fontWeight: isEmpty ? FontWeight.normal : FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
