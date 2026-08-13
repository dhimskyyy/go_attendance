import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../providers/edit_profile_provider.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _positionController;
  XFile? _selectedImage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _positionController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _positionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editAsync = ref.watch(editProfileControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profil')),
      body: editAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: error.toString(),
          onRetry: () async {
            ref.invalidate(editProfileControllerProvider);
          },
        ),
        data: (_) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AvatarPicker(
                selectedImage: _selectedImage,
                onImageSelected: (image) {
                  setState(() => _selectedImage = image);
                },
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  label: Text('Nama Lengkap'),
                  hintText: 'Masukkan nama lengkap',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  label: Text('Telepon'),
                  hintText: 'Masukkan nomor telepon',
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _positionController,
                decoration: const InputDecoration(
                  label: Text('Posisi'),
                  hintText: 'Masukkan posisi',
                ),
              ),
              const SizedBox(height: 32),
              PrimaryButton(
                label: 'Simpan',
                loading: editAsync.isLoading,
                onPressed: () async {
                  await ref
                      .read(editProfileControllerProvider.notifier)
                      .updateProfile(
                        fullName: _nameController.text,
                        phone: _phoneController.text,
                        position: _positionController.text,
                        avatarFile: _selectedImage,
                      );
                  if (mounted) Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarPicker extends StatelessWidget {
  const _AvatarPicker({
    required this.selectedImage,
    required this.onImageSelected,
  });

  final XFile? selectedImage;
  final Function(XFile) onImageSelected;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: () async {
          final ImagePicker picker = ImagePicker();
          final XFile? image = await picker.pickImage(
            source: ImageSource.gallery,
          );
          if (image != null) onImageSelected(image);
        },
        child: CircleAvatar(
          radius: 60,
          child: selectedImage != null
              ? ClipOval(
                  child: Image.file(
                    selectedImage as dynamic,
                    fit: BoxFit.cover,
                  ),
                )
              : const Icon(Icons.camera_alt, size: 40),
        ),
      ),
    );
  }
}
