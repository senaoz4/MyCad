import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mycadd/services/auth_service.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'home_page.dart';
import 'daily_information_page.dart';
import 'appointment_page.dart';
import 'medicine_page.dart';
import 'activity_page.dart';
import 'symptom_page.dart';

class SaglikTakibiPage extends StatefulWidget {
  const SaglikTakibiPage({super.key});
  @override
  State<SaglikTakibiPage> createState() => _SaglikTakibiPageState();
}

class _SaglikTakibiPageState extends State<SaglikTakibiPage> {
  final AuthService _authService = AuthService();
  final HastalikService _hastalikService = HastalikService();

  Future<void> _navigateToGunlukBilgiler() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final userDoc = await _authService.getUserData(user.uid);
      if (!userDoc.exists) {
        _snack('Kullanıcı bilgileri bulunamadı');
        return;
      }
      final data = userDoc.data() as Map<String, dynamic>;
      final hastalikAdi = (data['profil'] as Map?)?['kalpHastaligi'] as String?;
      if (hastalikAdi == null || hastalikAdi.isEmpty) {
        _snack('Lütfen önce profil bilgilerinizi tamamlayın');
        return;
      }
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
    } catch (_) {
      _snack('Bir hata oluştu');
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: Colors.orange,
      behavior: SnackBarBehavior.floating,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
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
            padding: const EdgeInsets.only(right: 8),
            child: Image.asset(
              'assets/bildirim.png',
              width: 50,
              height: 50,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF4DB8A0),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF4DB8A0), width: 2),
                ),
                child: const Text(
                  'Sağlık Takibi',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: [
                  _card(
                    'Randevu\nBilgileri',
                    'Randevularınızı\nyönetin',
                    const Color(0xFFFFE4B5),
                    '📋',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RandevuBilgileriPage(),
                      ),
                    ),
                  ),
                  _card(
                    'İlaçlar',
                    'İlaçlarınızı\nyönetin',
                    const Color(0xFFADD8E6),
                    '💊',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const IlaclarPage()),
                    ),
                  ),
                  _card(
                    'Aktivite/Egzersiz',
                    'Aktivitelerinizi\nkaydedin',
                    const Color(0xFFFFB6C1),
                    '🏃',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AktivitePage()),
                    ),
                  ),
                  _card(
                    'Semptom\nTakibi',
                    'Nasıl hissediyorsunuz?',
                    const Color(0xFF90EE90),
                    '💚',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SemptomTakibiPage(),
                      ),
                    ),
                  ),
                  _card(
                    'BiyoKayıt',
                    'Son güncelleme\n[Tarih]',
                    const Color(0xFFE6E6FA),
                    '🧪',
                    () {},
                  ),
                  _card(
                    'Uyku Rutini',
                    'Son güncelleme\n[Tarih]',
                    const Color(0xFFD3D3D3),
                    '😴',
                    () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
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
                    MaterialPageRoute(builder: (_) => const HomePage()),
                    (_) => false,
                  ),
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
                      _navItem(
                        0,
                        'assets/gunlukbilgiler.png',
                        'Günlük Bilgiler',
                      ),
                      _navItem(1, 'assets/sagliktakibi.png', 'Sağlık Takibi'),
                      _navItem(2, 'assets/acilrehberi.png', 'Acil Rehberi'),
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

  Widget _card(
    String title,
    String subtitle,
    Color color,
    String icon,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                    height: 1.2,
                  ),
                ),
              ),
              Text(icon, style: const TextStyle(fontSize: 12)),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black87,
                    height: 1.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _navItem(int idx, String path, String label) {
    final sel = idx == 1;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (idx == 0) _navigateToGunlukBilgiler();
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
