import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pimbi/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _pimbiRed = Color(0xFFFF2028);

class PerfilPage extends StatefulWidget {
  const PerfilPage({super.key});

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  final _nameController = TextEditingController();
  final _picker = ImagePicker();
  String? _photoUrl;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final profile = await PimbiSupabase.getProfile();
      if (!mounted) return;
      setState(() {
        final savedName = profile?['display_name']?.toString().trim() ?? '';
        final authName = PimbiSupabase.user?.userMetadata?['full_name']?.toString().trim() ?? '';
        _nameController.text = savedName.isNotEmpty
            ? savedName
            : authName.isNotEmpty
                ? authName
                : (PimbiSupabase.user?.email?.split('@').first ?? '');
        _photoUrl = profile?['avatar_signed_url']?.toString();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _message('Digite seu nome.');
      return;
    }
    setState(() => _saving = true);
    try {
      await PimbiSupabase.updateProfile(displayName: name);
      if (!mounted) return;
      _message('Perfil atualizado!');
    } catch (_) {
      if (mounted) _message('Não foi possível salvar seu nome.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (image == null) return;
      setState(() => _saving = true);
      final bytes = await image.readAsBytes();
      final extension = image.name.contains('.')
          ? image.name.split('.').last
          : 'jpg';
      final url = await PimbiSupabase.uploadProfilePhoto(
        bytes: bytes,
        fileExtension: extension,
      );
      if (!mounted) return;
      setState(() => _photoUrl = url);
      _message('Foto de perfil atualizada!');
    } catch (_) {
      if (mounted) _message('Não foi possível enviar a foto. Tente novamente.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), backgroundColor: _pimbiRed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = PimbiSupabase.user?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _pimbiRed))
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 58,
                        backgroundColor: const Color(0xFFFFE4E4),
                        backgroundImage: _photoUrl == null
                            ? null
                            : NetworkImage(_photoUrl!),
                        child: _photoUrl == null
                            ? const Icon(Icons.person, size: 58, color: _pimbiRed)
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: IconButton.filled(
                          onPressed: _saving ? null : _pickPhoto,
                          style: IconButton.styleFrom(
                            backgroundColor: _pimbiRed,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.camera_alt),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton.icon(
                    onPressed: _saving ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Alterar foto'),
                  ),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'E-mail',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                  child: Text(email),
                ),
                const SizedBox(height: 22),
                ElevatedButton(
                  onPressed: _saving ? null : _saveName,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _pimbiRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: Text(_saving ? 'Salvando...' : 'Salvar alterações'),
                ),
              ],
            ),
    );
  }
}
