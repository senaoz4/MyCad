import 'package:flutter/material.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'home_page.dart';
import 'health_tracking_page.dart';

class GunlukBilgilerPage extends StatefulWidget {
  final String hastalikId;
  final String hastalikAdi;

  const GunlukBilgilerPage({
    super.key,
    required this.hastalikId,
    required this.hastalikAdi,
  });

  @override
  State<GunlukBilgilerPage> createState() => _GunlukBilgilerPageState();
}

class _GunlukBilgilerPageState extends State<GunlukBilgilerPage> {
  final HastalikService _hastalikService = HastalikService();
  bool _isLoading = true;
  Map<int, Map<String, dynamic>> _gunlukBilgiler = {};

  @override
  void initState() {
    super.initState();
    _loadAllGunlukBilgiler();
  }

  Future<void> _loadAllGunlukBilgiler() async {
    setState(() {
      _isLoading = true;
    });

    try {
      print('📅 Tüm günlük bilgiler yükleniyor...');

      // Günlük bilgiler koleksiyonundaki tüm dokümanları çek
      final snapshot = await _hastalikService.firestore
          .collection('kalp_hastaliklari')
          .doc(widget.hastalikId)
          .collection('gunluk_bilgiler')
          .get();

      Map<int, Map<String, dynamic>> tempBilgiler = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final gun = data['gun'] as int?;
        final bilgi = data['bilgi'] as String?;
        final bilgiDetay = data['bilgi_detay'] as String?;

        if (gun != null) {
          tempBilgiler[gun] = {
            'bilgi': bilgi ?? '',
            'bilgi_detay': bilgiDetay ?? '',
          };
        }
      }

      setState(() {
        _gunlukBilgiler = tempBilgiler;
        _isLoading = false;
      });

      print('✅ ${_gunlukBilgiler.length} günlük bilgi yüklendi');
    } catch (e) {
      print('❌ Günlük bilgiler yükleme hatası: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _formatDate(int gun) {
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, gun);
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final bugun = DateTime.now().day;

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
            // logo
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Image.asset(
                'assets/mycadlogo.png',
                width: 100,
                height: 100,
                fit: BoxFit.contain,
              ),
            ),

            // kalbine özel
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
        // bildirim
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: GestureDetector(
              onTap: () {
                // Bildirim sayfasına gitme
              },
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
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF4DB8A0)),
            )
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Günlük Bilgiler Başlık Kutusu - Sol üstte, geniş ama kısa
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4DB8A0),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF4DB8A0),
                          width: 2,
                        ),
                      ),
                      child: const Text(
                        'Günlük Bilgiler',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Günlük bilgi kartları - Ay başından bugüne kadar
                    if (_gunlukBilgiler.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Column(
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 60,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Henüz günlük bilgi eklenmemiş',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      // Ay başından bugüne kadar olan günleri göster
                      ...List.generate(bugun, (index) {
                        final gun = index + 1;
                        final tarih = _formatDate(gun);
                        final bilgiData = _gunlukBilgiler[gun];

                        // Bu gün için bilgi yoksa boş container döndür
                        if (bilgiData == null || bilgiData['bilgi'] == '') {
                          return const SizedBox.shrink();
                        }

                        final bilgi = bilgiData['bilgi'] ?? '';
                        final bilgiDetay = bilgiData['bilgi_detay'] ?? '';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: const Color(0xFF4DB8A0),
                              width: 2,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Tarih
                              Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today,
                                    color: Color(0xFF4DB8A0),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      tarih,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Bilgi
                              Text(
                                bilgi,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.black87,
                                  height: 1.5,
                                ),
                              ),

                              // Detaylı İncele butonu (eğer detaylı bilgi varsa)
                              if (bilgiDetay.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      // Detaylı bilgiyi göster
                                      showDialog(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                          title: Row(
                                            children: [
                                              const Icon(
                                                Icons.info_outline,
                                                color: Color(0xFF4DB8A0),
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'Detaylı Bilgi - $tarih',
                                                  style: const TextStyle(
                                                    fontSize: 16,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          content: SingleChildScrollView(
                                            child: Text(
                                              bilgiDetay,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                height: 1.5,
                                              ),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text(
                                                'Kapat',
                                                style: TextStyle(
                                                  color: Color(0xFF4DB8A0),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF4DB8A0),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text(
                                      'Detaylı İncele',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),

      // Alt menü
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
                // Sol tarafta ev logosu - Tıklanabilir
                GestureDetector(
                  onTap: () {
                    // Home page'e git
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => const HomePage()),
                      (route) => false,
                    );
                  },
                  child: SizedBox(
                    width: 60,
                    child: Image.asset(
                      'assets/evlogo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                // Sağ tarafta 3 tıklanabilir bölüm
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
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required String imagePath,
    required String label,
  }) {
    // Günlük Bilgiler sayfasında olduğumuz için index 0 seçili
    final bool isSelected = index == 0;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          // Sayfa yönlendirmeleri
          if (index == 0) {
            // Günlük Bilgiler - Zaten bu sayfadayız, bir şey yapma
          } else if (index == 1) {
            // Sağlık Takibi
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const SaglikTakibiPage()),
            );
          } else if (index == 2) {
            // Acil Rehberi - Eklenecek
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
