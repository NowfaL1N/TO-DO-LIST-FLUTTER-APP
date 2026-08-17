import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/database_service.dart';
import '../../data/models/app_settings_model.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _nameController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  AppSettingsModel _settings = const AppSettingsModel();
  String? _profileImagePath;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = await DatabaseService.instance.getSettings();
    if (mounted) {
      setState(() {
        _settings = settings;
        _nameController.text = settings.profileName ?? '';
        _profileImagePath = settings.profileImagePath;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        if (kIsWeb) {
          setState(() {
            _profileImagePath = pickedFile.path;
          });
        } else {
          // Copy image into local application directory for permanent offline persistence
          final appDir = await getApplicationDocumentsDirectory();
          final fileName = 'profile_avatar_${DateTime.now().millisecondsSinceEpoch}${p.extension(pickedFile.path)}';
          final localFile = File(p.join(appDir.path, fileName));
          final savedImage = await File(pickedFile.path).copy(localFile.path);

          setState(() {
            _profileImagePath = savedImage.path;
          });
        }
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  void _removeImage() {
    setState(() {
      _profileImagePath = null;
    });
  }

  Future<void> _saveProfile() async {
    final updatedSettings = _settings.copyWith(
      profileName: _nameController.text.trim().isNotEmpty ? _nameController.text.trim() : null,
      profileImagePath: _profileImagePath,
    );

    await DatabaseService.instance.updateSettings(updatedSettings);

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  ImageProvider? _getAvatarImage() {
    if (_profileImagePath == null || _profileImagePath!.isEmpty) return null;
    if (kIsWeb) return NetworkImage(_profileImagePath!);
    final file = File(_profileImagePath!);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final avatarImage = _getAvatarImage();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Screen Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary, size: 20),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Edit Profile',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            if (_isLoading)
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      // Profile Avatar Container
                      Container(
                        width: 104,
                        height: 104,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primaryContainer,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x147C6CE7),
                              offset: Offset(0, 8),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: avatarImage != null
                              ? Image(
                                  image: avatarImage,
                                  fit: BoxFit.cover,
                                  width: 104,
                                  height: 104,
                                )
                              : const Icon(
                                  Icons.person_rounded,
                                  size: 52,
                                  color: AppColors.primary,
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Photo Action Buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SoftButton(
                            onPressed: _pickImage,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            borderRadius: 14,
                            child: const Row(
                              children: [
                                Icon(Icons.photo_camera_rounded, size: 16, color: Colors.white),
                                SizedBox(width: 6),
                                Text('Change Photo', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                          if (_profileImagePath != null) ...[
                            const SizedBox(width: 10),
                            SoftButton(
                              onPressed: _removeImage,
                              isPrimary: false,
                              backgroundColor: AppColors.priorityImpBg,
                              foregroundColor: AppColors.priorityImpText,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              borderRadius: 14,
                              child: const Row(
                                children: [
                                  Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.priorityImpText),
                                  SizedBox(width: 6),
                                  Text('Remove', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 32),

                      // Name Field
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'YOUR NAME',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SoftCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: TextField(
                          controller: _nameController,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Set your name',
                            hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 16, fontWeight: FontWeight.normal),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 36),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        child: SoftButton(
                          onPressed: _saveProfile,
                          borderRadius: 20,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: const Center(
                            child: Text(
                              'Save Profile',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
