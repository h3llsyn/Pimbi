import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pimbi/services/supabase_service.dart';

const _pimbiRed = Color(0xFFFF2028);
const _pimbiInk = Color(0xFF292929);
const _pimbiMuted = Color(0xFF777777);
const _pimbiPink = Color(0xFFFFF3F2);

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

      if (mounted) setState(() => _saving = true);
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
      SnackBar(
        content: Text(value),
        backgroundColor: _pimbiRed,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: _pimbiMuted, size: 21),
      filled: true,
      fillColor: const Color(0xFFFFF8F7),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFF3E7E5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _pimbiRed, width: 1.4),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFF3E7E5)),
      ),
      labelStyle: const TextStyle(color: _pimbiMuted, fontSize: 14),
      floatingLabelStyle: const TextStyle(color: _pimbiRed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = PimbiSupabase.user?.email ?? '';
    final name = _nameController.text.trim();
    final displayName = name.isEmpty ? 'Seu perfil' : name;

    return Scaffold(
      backgroundColor: const Color(0xFFFFFEFE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Meu perfil',
          style: TextStyle(
            color: _pimbiInk,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        iconTheme: const IconThemeData(color: _pimbiInk),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _pimbiRed))
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
                    decoration: BoxDecoration(
                      color: _pimbiPink,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(
                                  color: const Color(0xFFFFD8D7),
                                  width: 1.5,
                                ),
                              ),
                              child: CircleAvatar(
                                radius:  fiftySix,
                                backgroundColor: const Color(0xFFFFE4E4),
                                backgroundImage: _photoUrl == null || _photoUrl!.isEmpty
                                    ? null
                                    : NetworkImage(_photoUrl!),
                                child: _photoUrl == null || _photoUrl!.isEmpty
                                    ? const Icon(
                                        Icons.person_rounded,
                                        size: 54,
                                        color: _pimbiRed,
                                      )
                                    : null,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Material(
                                color: _pimbiRed,
                                shape: const CircleBorder(
                                  side: BorderSide(color: Colors.white, width: 3),
                                ),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _saving ? null : _pickPhoto,
                                  child: const SizedBox(
                                    width: 39,
                                    height: 39,
                                    child: Icon(
                                      Icons.camera_alt_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 17),
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _pimbiInk,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Cuide do seu espaço de foco.',
                          style: TextStyle(
                            color: _pimbiMuted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 13),
                        TextButton.icon(
                          onPressed: _saving ? null : _pickPhoto,
                          style: TextButton.styleFrom(
                            foregroundColor: _pimbiRed,
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          icon: const Icon(Icons.photo_outlined, size: 18),
                          label: const Text('Alterar foto'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    'Seus dados',
                    style: TextStyle(
                      color: _pimbiInk,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Mantenha suas informações atualizadas.',
                    style: TextStyle(color: _pimbiMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _nameController,
                    enabled: !_saving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _saving ? null : _saveName(),
                    decoration: _fieldDecoration(
                      label: 'Nome',
                      icon: Icons.person_outline_rounded,
                      hint: 'Como podemos chamar você?',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: TextEditingController(text: email),
                    readOnly: true,
                    enableInteractiveSelection: false,
                    decoration: _fieldDecoration(
                      label: 'E-mail',
                      icon: Icons.mail_outline_rounded,
                    ),
                    style: const TextStyle(
                      color: _pimbiMuted,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _saveName,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _pimbiRed,
                        disabledBackgroundColor: const Color(0xFFFFA5A8),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 21,
                              height: 21,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.3,
                              ),
                            )
                          : const Text('Salvar alterações'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Center(
                    child: Text(
                      'Foque. Trabalhe. Conquiste.',
                      style: TextStyle(
                        color: Color(0xFFB0A3A1),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

const double fiftySix = 56;
