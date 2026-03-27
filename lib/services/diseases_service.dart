import 'package:cloud_firestore/cloud_firestore.dart';

class HastalikService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Firestore instance'a dışarıdan erişim için getter
  FirebaseFirestore get firestore => _firestore;

  /// Tüm kategorileri al
  Future<List<String>> getKategoriler() async {
    try {
      print('📋 Kategoriler yükleniyor...');

      final snapshot = await _firestore.collection('kalp_hastaliklari').get();
      // Set kullanarak tekrar eden kategorileri kaldır
      final Set<String> kategoriler = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final kategori = data['kategori'] as String?;

        if (kategori != null && kategori.trim().isNotEmpty) {
          kategoriler.add(kategori.trim());
        }
      }

      final kategoriListesi = kategoriler.toList()..sort();

      print('✅ ${kategoriListesi.length} kategori yüklendi: $kategoriListesi');

      return kategoriListesi;
    } catch (e) {
      print('❌ Kategori yükleme hatası: $e');
      return [];
    }
  }

  /// Belirli kategoriye ait hastalıkları al
  Future<List<Map<String, dynamic>>> getHastaliklarByKategori(
    String kategori,
  ) async {
    try {
      print('🔍 $kategori kategorisi için hastalıklar yükleniyor...');

      final snapshot = await _firestore
          .collection('kalp_hastaliklari')
          .where('kategori', isEqualTo: kategori)
          .get();

      final hastaliklar = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'ad': data['ad'] ?? 'İsimsiz Hastalık',
          'nedir': data['nedir'] ?? 'Bilgi mevcut değil',
          'kategori': data['kategori'] ?? '',
        };
      }).toList();

      // Alfabetik sırala
      hastaliklar.sort(
        (a, b) => (a['ad'] as String).compareTo(b['ad'] as String),
      );

      print('✅ ${hastaliklar.length} hastalık yüklendi');

      return hastaliklar;
    } catch (e) {
      print('❌ Hastalık yükleme hatası: $e');
      return [];
    }
  }

  /// Hastalık ara (tüm hastalıklar içinde)
  Future<List<Map<String, dynamic>>> searchHastalik(String query) async {
    try {
      if (query.trim().isEmpty) {
        return [];
      }

      print('🔎 Arama yapılıyor: $query');

      final snapshot = await _firestore.collection('kalp_hastaliklari').get();

      final queryLower = query.toLowerCase().trim();

      final results = snapshot.docs
          .where((doc) {
            final data = doc.data();
            final ad = (data['ad'] as String? ?? '').toLowerCase();
            return ad.contains(queryLower);
          })
          .map((doc) {
            final data = doc.data();
            return {
              'id': doc.id,
              'ad': data['ad'] ?? 'İsimsiz Hastalık',
              'nedir': data['nedir'] ?? 'Bilgi mevcut değil',
              'kategori': data['kategori'] ?? '',
            };
          })
          .toList();

      print('✅ ${results.length} sonuç bulundu');

      return results;
    } catch (e) {
      print('❌ Arama hatası: $e');
      return [];
    }
  }

  /// Hastalık ID'sine göre detay getir
  Future<Map<String, dynamic>?> getHastaliklarById(String id) async {
    try {
      final doc = await _firestore
          .collection('kalp_hastaliklari')
          .doc(id)
          .get();

      if (!doc.exists) {
        return null;
      }

      final data = doc.data()!;
      return {
        'id': doc.id,
        'ad': data['ad'] ?? 'İsimsiz Hastalık',
        'nedir': data['nedir'] ?? 'Bilgi mevcut değil',
        'kategori': data['kategori'] ?? '',
      };
    } catch (e) {
      print('❌ Hastalık detay getirme hatası: $e');
      return null;
    }
  }

  /// Tüm hastalıkları al (kategori fark etmeksizin)
  Future<List<Map<String, dynamic>>> getAllHastaliklar() async {
    try {
      print('📚 Tüm hastalıklar yükleniyor...');

      final snapshot = await _firestore.collection('kalp_hastaliklari').get();

      final hastaliklar = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'ad': data['ad'] ?? 'İsimsiz Hastalık',
          'nedir': data['nedir'] ?? 'Bilgi mevcut değil',
          'kategori': data['kategori'] ?? '',
        };
      }).toList();

      // Alfabetik sırala
      hastaliklar.sort(
        (a, b) => (a['ad'] as String).compareTo(b['ad'] as String),
      );

      print('✅ Toplam ${hastaliklar.length} hastalık yüklendi');

      return hastaliklar;
    } catch (e) {
      print('❌ Tüm hastalıkları yükleme hatası: $e');
      return [];
    }
  }

  /// Hastalık adına göre detaylı bilgi getir
  Future<Map<String, dynamic>?> getHastalikDetayByAd(String hastalikAdi) async {
    try {
      print('🔍 $hastalikAdi için detaylı bilgi yükleniyor...');

      final snapshot = await _firestore
          .collection('kalp_hastaliklari')
          .where('ad', isEqualTo: hastalikAdi)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        print('❌ Hastalık bulunamadı: $hastalikAdi');
        return null;
      }

      final doc = snapshot.docs.first;
      final data = doc.data();

      print('✅ Hastalık detayı yüklendi: ${data['ad']}');

      return {
        'id': doc.id,
        'ad': data['ad'] ?? 'İsimsiz Hastalık',
        'kategori': data['kategori'] ?? '',
        'nedir': data['nedir'] ?? 'Bilgi mevcut değil',
        'nedir_detay': data['nedir_detay'] ?? '',
        'belirtiler': data['belirtiler'] ?? [],
        'riskler': data['riskler'] ?? [],
        'kaynaklar': data['kaynaklar'] ?? [],
      };
    } catch (e) {
      print('❌ Hastalık detay getirme hatası: $e');
      return null;
    }
  }

  /// Günlük bilgi getir - Hastalık ID'sine ve gün numarasına göre
  /// Firebase yapısı: /kalp_hastaliklari/{hastalik_id}/gunluk_bilgiler/{doc_id}
  /// Her doküman: { gun: 1, bilgi: "..." }
  Future<String?> getGunlukBilgi(String hastalikId, int gun) async {
    try {
      print('📅 $hastalikId hastalığı için $gun. gün bilgisi yükleniyor...');

      // Önce günlük_bilgiler koleksiyonundaki tüm dokümanları çek
      final snapshot = await _firestore
          .collection('kalp_hastaliklari')
          .doc(hastalikId)
          .collection('gunluk_bilgiler')
          .get();

      if (snapshot.docs.isEmpty) {
        print('❌ Günlük bilgi koleksiyonu boş');
        return null;
      }

      // Mevcut günü ara
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final docGun = data['gun'] as int?;

        if (docGun == gun) {
          final bilgi = data['bilgi'] as String?;
          print('✅ $gun. gün bilgisi bulundu');
          return bilgi;
        }
      }

      // Eğer o gün yoksa, en büyük gün numarasını bul
      print('⚠️ $gun. gün bulunamadı, en büyük gün numarası aranıyor...');

      int maxGun = 0;
      String? maxGunBilgi;

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final docGun = data['gun'] as int?;

        if (docGun != null && docGun > maxGun) {
          maxGun = docGun;
          maxGunBilgi = data['bilgi'] as String?;
        }
      }

      if (maxGunBilgi != null) {
        print('✅ En büyük gün ($maxGun) bilgisi döndürülüyor');
        return maxGunBilgi;
      }

      print('❌ Hiçbir günlük bilgi bulunamadı');
      return null;
    } catch (e) {
      print('❌ Günlük bilgi yükleme hatası: $e');
      return null;
    }
  }
}
