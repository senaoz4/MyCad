import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Mevcut kullanıcı
  User? get currentUser => _auth.currentUser;

  // Auth durumu stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Google ile giriş yap
  Future<UserCredential?> signInWithGoogle() async {
    try {
      print('🔵 Google Sign-In başlıyor...');

      // Google hesabı seçme ekranını göster
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        print('❌ Kullanıcı giriş işlemini iptal etti');
        return null;
      }

      print('📧 Google kullanıcısı: ${googleUser.email}');

      // Google kimlik doğrulama bilgilerini al
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      print('🔑 Auth bilgileri alındı');

      // Firebase kimlik bilgilerini oluştur
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      print('🔥 Firebase\'e giriş yapılıyor...');

      // Firebase'e giriş yap
      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      print('✅ Firebase giriş başarılı: ${userCredential.user?.uid}');

      // Kullanıcı bilgilerini Firestore'a kaydet
      await _saveUserToFirestore(userCredential.user);

      return userCredential;
    } catch (e, stackTrace) {
      print('❌ Google Sign In Hatası: $e');
      print('📍 Stack Trace: $stackTrace');
      rethrow;
    }
  }

  // Kullanıcı bilgilerini Firestore'a kaydet
  Future<void> _saveUserToFirestore(User? user) async {
    if (user == null) return;

    try {
      final userDoc = _firestore.collection('kullanicilar').doc(user.uid);

      // Kullanıcı daha önce kaydedilmiş mi kontrol et
      final docSnapshot = await userDoc.get();

      if (!docSnapshot.exists) {
        // Yeni kullanıcı - ilk kez kaydet
        await userDoc.set({
          'email': user.email ?? '',
          'isimSoyisim': user.displayName ?? '',
          'olusturulmaTarihi': FieldValue.serverTimestamp(),
          'guncellemeTarihi': FieldValue.serverTimestamp(),
          'profil': {
            'yas': null,
            'cinsiyet': null,
            'kalpHastaligi': null,
            'kalpHastaligiKategori': null,
            'ilkTaniZamani': null,
            'anjiyografiTarihi': null,
            'stentBalonTarihi': null,
            'aktiflikDuzeyi': null,
            'acilDurumKisi': {'adSoyad': null, 'telefon': null},
          },
        });
        print('✅ Yeni kullanıcı Firestore\'a kaydedildi: ${user.uid}');
      } else {
        // Mevcut kullanıcı - sadece guncellemeTarihi güncelle
        await userDoc.update({
          'guncellemeTarihi': FieldValue.serverTimestamp(),
        });
        print('✅ Kullanıcı giriş zamanı güncellendi: ${user.uid}');
      }
    } catch (e) {
      print('❌ Firestore kaydetme hatası: $e');
      rethrow;
    }
  }

  // Kullanıcı profil bilgilerini güncelle
  Future<void> updateUserProfile(
    String uid,
    Map<String, dynamic> profilData,
  ) async {
    try {
      await _firestore.collection('kullanicilar').doc(uid).update({
        'profil': profilData,
        'guncellemeTarihi': FieldValue.serverTimestamp(),
      });
      print('✅ Kullanıcı profili güncellendi: $uid');
    } catch (e) {
      print('❌ Profil güncelleme hatası: $e');
      rethrow;
    }
  }

  // Kullanıcı verilerini getir
  Future<DocumentSnapshot> getUserData(String uid) async {
    try {
      return await _firestore.collection('kullanicilar').doc(uid).get();
    } catch (e) {
      print('❌ Kullanıcı verisi getirme hatası: $e');
      rethrow;
    }
  }

  // Kullanıcı verilerini stream olarak dinle
  Stream<DocumentSnapshot> getUserDataStream(String uid) {
    return _firestore.collection('kullanicilar').doc(uid).snapshots();
  }

  // Çıkış yap
  Future<void> signOut() async {
    try {
      await Future.wait([_googleSignIn.signOut(), _auth.signOut()]);
      print('✅ Çıkış yapıldı');
    } catch (e) {
      print('❌ Çıkış yapma hatası: $e');
      rethrow;
    }
  }

  // Mevcut kullanıcıyı al
  User? getCurrentUser() {
    return _auth.currentUser;
  }

  // Kullanıcı bilgilerini al (Map formatında)
  Map<String, dynamic>? getUserInfo() {
    final user = _auth.currentUser;
    if (user == null) return null;

    return {
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'photoURL': user.photoURL,
    };
  }

  // Kullanıcı giriş yapmış mı kontrol et
  bool isSignedIn() {
    return _auth.currentUser != null;
  }
}
