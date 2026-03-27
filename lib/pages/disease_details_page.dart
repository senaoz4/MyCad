import 'package:flutter/material.dart';
import 'package:mycadd/services/diseases_service.dart';
import 'package:url_launcher/url_launcher.dart';

class HastalikDetayPage extends StatefulWidget {
  final String hastalikAdi;

  const HastalikDetayPage({super.key, required this.hastalikAdi});

  @override
  State<HastalikDetayPage> createState() => _HastalikDetayPageState();
}

class _HastalikDetayPageState extends State<HastalikDetayPage> {
  final HastalikService _hastalikService = HastalikService();
  Map<String, dynamic>? _hastalikDetay;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHastalikDetay();
  }

  Future<void> _loadHastalikDetay() async {
    try {
      final detay = await _hastalikService.getHastalikDetayByAd(
        widget.hastalikAdi,
      );
      setState(() {
        _hastalikDetay = detay;
        _isLoading = false;
      });
    } catch (_) {
      _isLoading = false;
    }
  }

  Future<void> _launchURL(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF4DB8A0),
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          widget.hastalikAdi,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF4DB8A0)),
            )
          : _hastalikDetay == null
          ? _buildError()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _sectionCard(
                    title: '${_hastalikDetay!['ad']} Nedir?',
                    icon: Icons.info_outline,
                    child: _buildParagraphs(_hastalikDetay!['nedir_detay']),
                  ),
                  if (_hastalikDetay!['belirtiler'] != null)
                    _sectionCard(
                      title: 'Belirtiler',
                      icon: Icons.health_and_safety_outlined,
                      child: _buildIconList(
                        _hastalikDetay!['belirtiler'],
                        Icons.check_circle_outline,
                      ),
                    ),
                  if (_hastalikDetay!['riskler'] != null)
                    _sectionCard(
                      title: 'Risk Faktörleri',
                      icon: Icons.warning_amber_outlined,
                      child: _buildIconList(
                        _hastalikDetay!['riskler'],
                        Icons.warning_amber_outlined,
                      ),
                    ),
                  if (_hastalikDetay!['kaynaklar'] != null)
                    _sectionCard(
                      title: 'Kaynaklar',
                      icon: Icons.link,
                      child: _buildKaynakList(_hastalikDetay!['kaynaklar']),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _sectionCard({
    required String title,
    required Widget child,
    required IconData icon,
  }) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xFF4DB8A0)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildParagraphs(String text) {
    final paragraphs = text
        .split('\n\n')
        .where((e) => e.trim().isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: paragraphs.map((p) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            p.trim(),
            style: const TextStyle(
              fontSize: 15,
              height: 1.6,
              color: Colors.black87,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildIconList(List<dynamic> items, IconData icon) {
    return Column(
      children: items.map((item) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: Colors.grey[700]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.toString(),
                  style: const TextStyle(fontSize: 14.5, height: 1.6),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildKaynakList(List<dynamic> items) {
    return Column(
      children: items.asMap().entries.map((entry) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () => _launchURL(entry.value.toString()),
            child: Row(
              children: [
                Text(
                  'Kaynak ${entry.key + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    entry.value.toString(),
                    style: const TextStyle(
                      color: Colors.blue,
                      decoration: TextDecoration.underline,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 60, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            'Hastalık bilgisi bulunamadı',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4DB8A0),
            ),
            child: const Text(
              'Geri Dön',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
