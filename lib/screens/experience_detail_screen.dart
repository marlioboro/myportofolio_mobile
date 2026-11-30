import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/utils/experience_validators.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

/// Detail satu experience, menampilkan semua field dari API.
///
/// Tombol hapus mengirim `DELETE /api/v1/experiences/<id>/` dengan token.
/// Halaman ini mengembalikan `true` lewat `Navigator.pop` kalau data berubah,
/// supaya daftar bisa disegarkan.
class ExperienceDetailScreen extends StatelessWidget {
  const ExperienceDetailScreen({required this.experience, super.key});

  final Experience experience;

  Future<void> _delete(BuildContext context) async {
    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus experience?'),
        content: Text('"${experience.title}" akan dihapus dari database.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final auth = context.read<AuthState>();
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await api.deleteExperience(experience.id!, token: auth.token!);
      messenger.showSnackBar(
        const SnackBar(content: Text('Experience berhasil dihapus.')),
      );
      if (context.mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.userMessage)));
      if (error.statusCode == 401) {
        // Token sudah dicabut: hapus sesi lalu minta login ulang.
        await auth.logout();
        if (context.mounted) await ensureLoggedIn(context);
      }
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tidak bisa terhubung ke server.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final endedAt = experience.endedAt;
    final startedAt = experience.startedAt;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Experience'),
        backgroundColor: colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Hapus experience',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (experience.thumbnail.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                experience.thumbnail,
                height: 200,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  height: 80,
                  child: Center(child: Text('Gambar tidak bisa dimuat.')),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            experience.title,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              Chip(
                label: Text(
                  experience.categoryDisplay ??
                      experienceCategories[experience.category] ??
                      experience.category,
                ),
              ),
              Chip(
                label: Text(
                  experience.isOngoing ? 'Sedang berlangsung' : 'Selesai',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _DetailItem(label: 'Deskripsi', value: experience.description),
          _DetailItem(
            label: 'Mulai dicatat',
            value: startedAt == null ? '-' : formatDate(startedAt.toLocal()),
          ),
          _DetailItem(
            label: 'Tanggal selesai',
            value: endedAt == null ? '-' : formatDate(endedAt.toLocal()),
          ),
          _DetailItem(
            label: 'Thumbnail',
            value: experience.thumbnail.isEmpty ? '-' : experience.thumbnail,
          ),
          _DetailItem(
            label: 'Star',
            value: experience.starredByNames.isEmpty
                ? '${experience.starCount}'
                : '${experience.starCount} (${experience.starredByNames})',
          ),
        ],
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          SelectableText(value),
        ],
      ),
    );
  }
}
