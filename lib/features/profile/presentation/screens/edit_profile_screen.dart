import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../data/providers/profile_data_providers.dart';
import '../providers/edit_profile_provider.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _nipController;
  late TextEditingController _phoneController;
  XFile? _selectedImage;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _nipController = TextEditingController();
    _phoneController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final profile = ref.read(currentProfileSelectorProvider);
      if (profile != null) {
        _nameController.text = profile.fullName;
        _nipController.text = profile.nip ?? '';
        _phoneController.text = profile.phone ?? '';
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nipController.dispose();
    _phoneController.dispose();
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
                controller: _nipController,
                decoration: const InputDecoration(
                  label: Text('NIP'),
                  hintText: 'Masukkan NIP',
                ),
                keyboardType: TextInputType.number,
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
              const SizedBox(height: 32),
              PrimaryButton(
                label: 'Simpan',
                loading: editAsync.isLoading,
                onPressed: () async {
                  await ref
                      .read(editProfileControllerProvider.notifier)
                      .updateProfile(
                        fullName: _nameController.text,
                        nip: _nipController.text,
                        phone: _phoneController.text,
                        avatarFile: _selectedImage,
                      );
                  if (mounted && context.mounted) {
                    ref.invalidate(profileFutureProvider);
                    Navigator.pop(context);
                  }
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
          final primaryColor = Theme.of(context).colorScheme.primary;
          final ImagePicker picker = ImagePicker();
          final XFile? image = await picker.pickImage(
            source: ImageSource.gallery,
          );
          if (image != null) {
            final CroppedFile? cropped = await ImageCropper().cropImage(
              sourcePath: image.path,
              uiSettings: [
                AndroidUiSettings(
                  toolbarTitle: 'Sesuaikan Foto',
                  toolbarColor: primaryColor,
                  toolbarWidgetColor: Colors.white,
                  initAspectRatio: CropAspectRatioPreset.square,
                  lockAspectRatio: true,
                ),
                IOSUiSettings(
                  title: 'Sesuaikan Foto',
                  cropStyle: CropStyle.circle,
                  minimumAspectRatio: 1.0,
                ),
              ],
            );
            if (cropped != null) {
              onImageSelected(XFile(cropped.path));
            }
          }
        },
        child: CircleAvatar(
          radius: 60,
          child: selectedImage != null
              ? ClipOval(
                  child: Image.file(
                    File(selectedImage!.path),
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                  ),
                )
              : const Icon(Icons.camera_alt, size: 40),
        ),
      ),
    );
  }
}
