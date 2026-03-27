import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mycadd/services/auth_service.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'home_page.dart';
import 'health_tracking_page.dart';
import 'daily_information_page.dart';

class IlaclarPage extends StatefulWidget {
  const IlaclarPage({super.key});

  @override
  State<IlaclarPage> createState() => _IlaclarPageState();
}

class _IlaclarPageState extends State<IlaclarPage>
    with TickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final HastalikService _hastalikService = HastalikService();

  List<Map<String, dynamic>> _ilaclar = [];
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
    _loadIlaclar();
  }

  @override
  void dispose() {
    _fabAnimController.dispose();
    super.dispose();
  }

  Future<void> _loadIlaclar() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final snapshot = await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .collection('ilaclar')
          .orderBy('olusturulmaTarihi', descending: false)
          .get();

      setState(() {
        _ilaclar = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'ilacAdi': data['ilacAdi'] ?? '',
            'doz': data['doz'] ?? '',
            'kullanimSikligi': data['kullanimSikligi'] ?? 1,
            'saatler': List<String>.from(data['saatler'] ?? []),
            'notlar': data['notlar'] ?? '',
            'aktif': data['aktif'] ?? true,
          };
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      print('❌ İlaçlar yüklenirken hata: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteIlac(String id) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .collection('ilaclar')
          .doc(id)
          .delete();

      setState(() => _ilaclar.removeWhere((i) => i['id'] == id));

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('İlaç silindi'),
          backgroundColor: Color(0xFF4DB8A0),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      print('❌ İlaç silinirken hata: $e');
    }
  }

  Future<void> _toggleAktif(String id, bool current) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _firestore
          .collection('kullanicilar')
          .doc(user.uid)
          .collection('ilaclar')
          .doc(id)
          .update({'aktif': !current});

      setState(() {
        final idx = _ilaclar.indexWhere((i) => i['id'] == id);
        if (idx != -1) _ilaclar[idx]['aktif'] = !current;
      });
    } catch (e) {
      print('❌ Durum güncellenirken hata: $e');
    }
  }

  void _showAddEditSheet({Map<String, dynamic>? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _IlacSheet(
        existing: existing,
        onSaved: (ilac) async {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) return;

          try {
            if (existing != null) {
              // Düzenleme
              await _firestore
                  .collection('kullanicilar')
                  .doc(user.uid)
                  .collection('ilaclar')
                  .doc(existing['id'])
                  .update({
                    'ilacAdi': ilac['ilacAdi'],
                    'doz': ilac['doz'],
                    'kullanimSikligi': ilac['kullanimSikligi'],
                    'saatler': ilac['saatler'],
                    'notlar': ilac['notlar'],
                    'guncellenmeTarihi': FieldValue.serverTimestamp(),
                  });

              setState(() {
                final idx = _ilaclar.indexWhere(
                  (i) => i['id'] == existing['id'],
                );
                if (idx != -1) {
                  _ilaclar[idx] = {
                    'id': existing['id'],
                    'aktif': existing['aktif'],
                    ...ilac,
                  };
                }
              });

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('İlaç güncellendi!'),
                  backgroundColor: Color(0xFF4DB8A0),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            } else {
              // Yeni ekleme
              final docRef = await _firestore
                  .collection('kullanicilar')
                  .doc(user.uid)
                  .collection('ilaclar')
                  .add({
                    ...ilac,
                    'aktif': true,
                    'olusturulmaTarihi': FieldValue.serverTimestamp(),
                  });

              setState(() {
                _ilaclar.add({'id': docRef.id, 'aktif': true, ...ilac});
              });

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('İlaç eklendi!'),
                  backgroundColor: Color(0xFF4DB8A0),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } catch (e) {
            print('❌ İlaç kaydedilirken hata: $e');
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

  Future<void> _confirmDelete(String id, String ilacAdi) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('İlacı Sil'),
        content: Text('"$ilacAdi" ilacını silmek istediğinizden emin misiniz?'),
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

    if (confirm == true) await _deleteIlac(id);
  }

  String _siklikLabel(int sayi) {
    switch (sayi) {
      case 1:
        return 'Günde 1 kez';
      case 2:
        return 'Günde 2 kez';
      case 3:
        return 'Günde 3 kez';
      case 4:
        return 'Günde 4 kez';
      case 5:
        return 'Günde 5 kez';
      default:
        return 'Günde $sayi kez';
    }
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
                    'İlaçlarım',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SaglikTakibiPage(),
                    ),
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

          // ── Liste ──
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF4DB8A0)),
                  )
                : _ilaclar.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    itemCount: _ilaclar.length,
                    itemBuilder: (context, index) =>
                        _buildIlacCard(_ilaclar[index]),
                  ),
          ),
        ],
      ),

      // ── FAB ──
      floatingActionButton: ScaleTransition(
        scale: _fabScaleAnim,
        child: GestureDetector(
          onTapDown: (_) => _fabAnimController.forward(),
          onTapUp: (_) {
            _fabAnimController.reverse();
            _showAddEditSheet();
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
                  'Yeni İlaç',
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
              Icons.medication_outlined,
              size: 42,
              color: Color(0xFF4DB8A0),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Henüz ilaç eklenmedi',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2C3E35),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Aşağıdaki butona tıklayarak\nilk ilacınızı ekleyin.',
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

  Widget _buildIlacCard(Map<String, dynamic> ilac) {
    final bool aktif = ilac['aktif'] as bool? ?? true;
    final List<String> saatler = List<String>.from(ilac['saatler'] ?? []);
    final int siklik = ilac['kullanimSikligi'] as int? ?? 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: aktif
              ? const Color(0xFF4DB8A0).withOpacity(0.35)
              : Colors.grey.shade200,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: aktif
                ? const Color(0xFF4DB8A0).withOpacity(0.08)
                : Colors.black.withOpacity(0.04),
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
              color: aktif
                  ? const Color(0xFF4DB8A0).withOpacity(0.08)
                  : Colors.grey.shade100,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(17),
                topRight: Radius.circular(17),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: aktif
                        ? const Color(0xFF4DB8A0).withOpacity(0.15)
                        : Colors.grey.shade200,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.medication_rounded,
                    size: 16,
                    color: aktif ? const Color(0xFF4DB8A0) : Colors.grey,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ilac['ilacAdi'] ?? '—',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: aktif ? const Color(0xFF1A2E28) : Colors.grey,
                    ),
                  ),
                ),
                // Aktif/pasif toggle
                GestureDetector(
                  onTap: () => _toggleAktif(ilac['id'], aktif),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: aktif
                          ? const Color(0xFF4DB8A0).withOpacity(0.15)
                          : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          aktif
                              ? Icons.check_circle_rounded
                              : Icons.pause_circle_outline_rounded,
                          size: 13,
                          color: aktif ? const Color(0xFF4DB8A0) : Colors.grey,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          aktif ? 'Aktif' : 'Pasif',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: aktif
                                ? const Color(0xFF2C7A65)
                                : Colors.grey,
                          ),
                        ),
                      ],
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
                // Doz & sıklık satırı
                Row(
                  children: [
                    if ((ilac['doz'] as String).isNotEmpty) ...[
                      _infoChip(Icons.scale_outlined, ilac['doz']),
                      const SizedBox(width: 8),
                    ],
                    _infoChip(Icons.repeat_rounded, _siklikLabel(siklik)),
                  ],
                ),

                const SizedBox(height: 10),

                // Saatler
                if (saatler.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: saatler.map((s) => _saatChip(s, aktif)).toList(),
                  ),

                // Notlar
                if ((ilac['notlar'] as String).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FAF7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ilac['notlar'],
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

                // Butonlar
                Row(
                  children: [
                    // Hatırlatıcı
                    Tooltip(
                      message: 'Bildirim özelliği yakında aktif olacak',
                      child: _actionButton(
                        icon: Icons.notifications_none_rounded,
                        label: 'Hatırlatıcı',
                        color: const Color(0xFF4DB8A0),
                        bgColor: const Color(0xFFF0FAF7),
                        borderColor: const Color(0xFF4DB8A0).withOpacity(0.3),
                        onTap: () {},
                      ),
                    ),
                    const Spacer(),
                    // Düzenle
                    _actionButton(
                      icon: Icons.edit_outlined,
                      label: 'Düzenle',
                      color: const Color(0xFF4DB8A0),
                      bgColor: const Color(0xFFF0FAF7),
                      borderColor: const Color(0xFF4DB8A0).withOpacity(0.4),
                      onTap: () => _showAddEditSheet(existing: ilac),
                    ),
                    const SizedBox(width: 8),
                    // Sil
                    _actionButton(
                      icon: Icons.delete_outline_rounded,
                      label: 'Sil',
                      color: Colors.red.shade400,
                      bgColor: Colors.red.shade50,
                      borderColor: Colors.red.shade200,
                      onTap: () => _confirmDelete(ilac['id'], ilac['ilacAdi']),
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

  Widget _infoChip(IconData icon, String text) {
    return Container(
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
  }

  Widget _saatChip(String saat, bool aktif) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: aktif ? const Color(0xFF4DB8A0) : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.access_time_rounded,
            size: 12,
            color: aktif ? Colors.white : Colors.grey,
          ),
          const SizedBox(width: 4),
          Text(
            saat,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: aktif ? Colors.white : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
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
                onTap: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const HomePage()),
                  (route) => false,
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
          if (index == 0)
            _navigateToGunlukBilgiler();
          else if (index == 1)
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const SaglikTakibiPage()),
            );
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

// ─────────────────────────────────────────────
//  İlaç Ekleme / Düzenleme Bottom Sheet
// ─────────────────────────────────────────────
class _IlacSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  final Function(Map<String, dynamic>) onSaved;

  const _IlacSheet({this.existing, required this.onSaved});

  @override
  State<_IlacSheet> createState() => _IlacSheetState();
}

class _IlacSheetState extends State<_IlacSheet> {
  final _formKey = GlobalKey<FormState>();
  final _ilacAdiController = TextEditingController();
  final _dozController = TextEditingController();
  final _notlarController = TextEditingController();

  int _kullanimSikligi = 1;
  List<_TimeValue> _saatler = [_TimeValue(8, 0)];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _ilacAdiController.text = e['ilacAdi'] ?? '';
      _dozController.text = e['doz'] ?? '';
      _notlarController.text = e['notlar'] ?? '';
      _kullanimSikligi = e['kullanimSikligi'] as int? ?? 1;

      final saatlerStr = List<String>.from(e['saatler'] ?? []);
      if (saatlerStr.isNotEmpty) {
        _saatler = saatlerStr.map((s) {
          final parts = s.split(':');
          return _TimeValue(
            int.tryParse(parts[0]) ?? 8,
            int.tryParse(parts[1]) ?? 0,
          );
        }).toList();
      }

      // Saatler listesini sıklığa göre ayarla
      _adjustSaatlerList(_kullanimSikligi);
    }
  }

  @override
  void dispose() {
    _ilacAdiController.dispose();
    _dozController.dispose();
    _notlarController.dispose();
    super.dispose();
  }

  void _adjustSaatlerList(int count) {
    while (_saatler.length < count) {
      _saatler.add(_TimeValue(8 + _saatler.length * 4, 0));
    }
    while (_saatler.length > count) {
      _saatler.removeLast();
    }
  }

  void _onSiklikChanged(int val) {
    setState(() {
      _kullanimSikligi = val;
      _adjustSaatlerList(val);
    });
  }

  void _showTimePicker(int index) {
    int tempHour = _saatler[index].hour;
    int tempMinute = _saatler[index].minute;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${index + 1}. Kullanım Saati',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A2E28),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 180,
                child: Row(
                  children: [
                    Expanded(
                      child: StatefulBuilder(
                        builder: (context, setLocal) =>
                            ListWheelScrollView.useDelegate(
                              itemExtent: 48,
                              perspective: 0.003,
                              diameterRatio: 1.6,
                              physics: const FixedExtentScrollPhysics(),
                              controller: FixedExtentScrollController(
                                initialItem: tempHour,
                              ),
                              onSelectedItemChanged: (i) {
                                tempHour = i;
                                setLocal(() {});
                              },
                              childDelegate: ListWheelChildBuilderDelegate(
                                childCount: 24,
                                builder: (context, i) => _wheelItem(
                                  i.toString().padLeft(2, '0'),
                                  i == tempHour,
                                ),
                              ),
                            ),
                      ),
                    ),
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
                    Expanded(
                      child: StatefulBuilder(
                        builder: (context, setLocal) =>
                            ListWheelScrollView.useDelegate(
                              itemExtent: 48,
                              perspective: 0.003,
                              diameterRatio: 1.6,
                              physics: const FixedExtentScrollPhysics(),
                              controller: FixedExtentScrollController(
                                initialItem: tempMinute ~/ 5,
                              ),
                              onSelectedItemChanged: (i) {
                                tempMinute = i * 5;
                                setLocal(() {});
                              },
                              childDelegate: ListWheelChildBuilderDelegate(
                                childCount: 12,
                                builder: (context, i) => _wheelItem(
                                  (i * 5).toString().padLeft(2, '0'),
                                  i * 5 == tempMinute,
                                ),
                              ),
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              StatefulBuilder(
                builder: (context, setLocal) => Text(
                  'Seçilen: ${tempHour.toString().padLeft(2, '0')}:${tempMinute.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4DB8A0),
                  ),
                ),
              ),
              const SizedBox(height: 16),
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
                          _saatler[index] = _TimeValue(tempHour, tempMinute);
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
      ),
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final saatlerStr = _saatler
        .map(
          (t) =>
              '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
        )
        .toList();

    await widget.onSaved({
      'ilacAdi': _ilacAdiController.text.trim(),
      'doz': _dozController.text.trim(),
      'kullanimSikligi': _kullanimSikligi,
      'saatler': saatlerStr,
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

              Text(
                widget.existing != null ? 'İlacı Düzenle' : 'Yeni İlaç',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1A2E28),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'İlaç bilgilerinizi girin',
                style: TextStyle(fontSize: 13, color: Colors.grey[500]),
              ),
              const SizedBox(height: 20),

              // İlaç adı
              _buildLabel('İlaç Adı *'),
              _buildTextField(
                controller: _ilacAdiController,
                hint: 'ör. Metoprolol, Aspirin',
                icon: Icons.medication_outlined,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'İlaç adı gerekli' : null,
              ),
              const SizedBox(height: 14),

              // Doz
              _buildLabel('Doz / Miktar'),
              _buildTextField(
                controller: _dozController,
                hint: 'ör. 25mg, 1 tablet',
                icon: Icons.scale_outlined,
              ),
              const SizedBox(height: 14),

              // Kullanım sıklığı
              _buildLabel('Günlük Kullanım Sıklığı *'),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7FAF9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: List.generate(5, (i) {
                    final val = i + 1;
                    final selected = _kullanimSikligi == val;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => _onSiklikChanged(val),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.all(3),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFF4DB8A0)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$val',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : Colors.grey,
                                ),
                              ),
                              Text(
                                'kez',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: selected
                                      ? Colors.white70
                                      : Colors.grey.shade400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 14),

              // Saat seçimleri
              _buildLabel('Kullanım Saatleri *'),
              ...List.generate(_kullanimSikligi, (i) {
                final t = _saatler[i];
                final saatStr =
                    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      // Numara
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4DB8A0),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Saat picker kutusu
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _showTimePicker(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7FAF9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF4DB8A0),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.access_time_rounded,
                                  size: 16,
                                  color: Color(0xFF4DB8A0),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  saatStr,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1A2E28),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'Değiştir',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[400],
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
              }),

              const SizedBox(height: 6),

              // Notlar
              _buildLabel('Notlar'),
              TextFormField(
                controller: _notlarController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'ör. Yemekten sonra alınmalı...',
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

              // Kaydet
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
                          widget.existing != null ? 'Güncelle' : 'İlacı Kaydet',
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
}

class _TimeValue {
  int hour;
  int minute;
  _TimeValue(this.hour, this.minute);
}
