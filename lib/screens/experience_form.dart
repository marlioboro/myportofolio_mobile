import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/screens/experience_list_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/utils/experience_validators.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

/// Halaman form untuk menambah Experience lewat `POST /api/v1/experiences/`.
///
/// Field-nya mengikuti model `Experience` di Django. Pengiriman memakai token
/// dari [AuthState]; kalau belum login, pengguna diminta login dulu.
class ExperienceFormPage extends StatefulWidget {
  const ExperienceFormPage({this.returnToCaller = false, super.key});

  /// `true` kalau form dibuka dari daftar experience: setelah berhasil,
  /// form ditutup dengan hasil `true` supaya daftar langsung disegarkan.
  final bool returnToCaller;

  @override
  State<ExperienceFormPage> createState() => _ExperienceFormPageState();
}

class _ExperienceFormPageState extends State<ExperienceFormPage> {
  final _formKey = GlobalKey<FormState>();

  // Controller menyimpan isi tiap TextFormField, jadi tidak perlu setState
  // di setiap ketikan seperti pola onChanged di Tutorial 09.
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _thumbnailController = TextEditingController();
  final _endedAtController = TextEditingController();

  String _category = 'full-time';
  bool _isOngoing = true;
  DateTime? _endedAt;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _thumbnailController.dispose();
    _endedAtController.dispose();
    super.dispose();
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endedAt ?? now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Pilih tanggal selesai',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _endedAt = picked;
      _endedAtController.text = formatDate(picked);
    });
  }

  void _setOngoing(bool value) {
    setState(() {
      _isOngoing = value;
      if (value) {
        _endedAt = null;
        _endedAtController.clear();
      }
    });
  }

  void _resetForm() {
    _formKey.currentState!.reset();
    _titleController.clear();
    _descriptionController.clear();
    _thumbnailController.clear();
    _endedAtController.clear();
    setState(() {
      _category = 'full-time';
      _isOngoing = true;
      _endedAt = null;
    });
  }

  Experience _buildExperience() {
    return Experience(
      title: stripTags(_titleController.text),
      description: stripTags(_descriptionController.text),
      category: _category,
      thumbnail: _thumbnailController.text.trim(),
      // Dikirim dalam UTC supaya tanggalnya tidak bergeser di server.
      endedAt: _isOngoing ? null : _endedAt?.toUtc(),
    );
  }

  /// Validasi lokal dulu, pastikan login, lalu POST ke API.
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final loggedIn = await ensureLoggedIn(context);
    if (!loggedIn || !mounted) return;

    final auth = context.read<AuthState>();
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _isSubmitting = true;
    });

    try {
      final created = await api.createExperience(
        _buildExperience(),
        token: auth.token!,
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });
      await _showSuccess(created);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.userMessage)));
      if (error.statusCode == 401) {
        // Token sudah dicabut di server: hapus sesi lalu minta login ulang.
        await auth.logout();
        if (mounted) await ensureLoggedIn(context);
      }
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tidak bisa terhubung ke server.')),
      );
    } finally {
      if (mounted && _isSubmitting) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _showSuccess(Experience created) async {
    final endedAt = created.endedAt;
    final goToList = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Experience berhasil disimpan!'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SummaryRow(label: 'Judul', value: created.title),
                _SummaryRow(label: 'Deskripsi', value: created.description),
                _SummaryRow(
                  label: 'Kategori',
                  value:
                      created.categoryDisplay ??
                      experienceCategories[created.category] ??
                      created.category,
                ),
                _SummaryRow(
                  label: 'Thumbnail',
                  value: created.thumbnail.isEmpty ? '-' : created.thumbnail,
                ),
                _SummaryRow(
                  label: 'Status',
                  value: endedAt == null
                      ? 'Sedang berlangsung'
                      : 'Selesai pada ${formatDate(endedAt.toLocal())}',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Tutup'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Lihat Daftar'),
            ),
          ],
        );
      },
    );
    if (!mounted) return;

    if (widget.returnToCaller) {
      // Kembali ke daftar yang membuka form ini; daftar akan menyegarkan diri.
      Navigator.pop(context, true);
    } else if (goToList == true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const ExperienceListScreen()),
      );
    } else {
      _resetForm();
    }
  }

  InputDecoration _decoration(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Add Experience Form',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        // Warna sama dengan AppBar halaman utama (colorScheme.primary).
        backgroundColor: colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      drawer: const LeftDrawer(),
      // SafeArea + SingleChildScrollView menjaga semua input dan tombol
      // Simpan tetap bisa dijangkau di layar sempit atau saat keyboard muncul.
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      maxLength: experienceTitleMaxLength,
                      textInputAction: TextInputAction.next,
                      decoration: _decoration(
                        'Judul Experience',
                        Icons.work_outline,
                        hint: 'Contoh: RISTEK Fasilkom UI',
                      ),
                      validator: validateExperienceTitle,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descriptionController,
                      minLines: 3,
                      maxLines: 5,
                      keyboardType: TextInputType.multiline,
                      decoration: _decoration(
                        'Deskripsi',
                        Icons.notes,
                        hint: 'Apa peran dan kontribusimu?',
                      ),
                      validator: validateExperienceDescription,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: _decoration(
                        'Kategori',
                        Icons.category_outlined,
                      ),
                      items: experienceCategories.entries
                          .map(
                            (entry) => DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _category = value);
                      },
                      validator: validateExperienceCategory,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _thumbnailController,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      decoration: _decoration(
                        'URL Thumbnail (opsional)',
                        Icons.link,
                        hint: 'https://...',
                      ),
                      validator: validateThumbnailUrl,
                    ),
                    const SizedBox(height: 4),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Masih berlangsung'),
                      subtitle: const Text(
                        'Matikan jika experience ini sudah selesai.',
                      ),
                      value: _isOngoing,
                      onChanged: _setOngoing,
                    ),
                    // Tanggal selesai hanya muncul kalau experience sudah selesai.
                    if (!_isOngoing) ...[
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _endedAtController,
                        readOnly: true,
                        onTap: _pickEndDate,
                        decoration: _decoration(
                          'Tanggal Selesai',
                          Icons.event,
                          hint: 'Ketuk untuk memilih tanggal',
                        ),
                        validator: (_) => validateEndedAt(
                          _endedAt,
                          isOngoing: _isOngoing,
                          today: DateTime.now(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _isSubmitting ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.primary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined),
                      label: const Text('Simpan'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Satu baris ringkasan di dialog: label tebal lalu nilainya.
class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
