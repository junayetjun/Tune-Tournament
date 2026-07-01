import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart'; // Added for FormData
import '../providers/auth_provider.dart';
import '../utils/api/api_config.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  // Controllers
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Image Picker Logic
  XFile? _pickedImage; // Changed to XFile for web support
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    _nameController = TextEditingController(text: user?.fullName ?? "Jennifer");
    _emailController = TextEditingController(text: user?.email ?? "jennifersmith01@gmail.com");
  }

  // Function to Pick Image
  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        setState(() {
          _pickedImage = image;
        });
      }
    } catch (e) {
      debugPrint("Error picking image: $e");
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Design Colors
    const Color bgBlack = Colors.black;
    const Color cardDark = Color(0xFF1C1C1E); // Dark Grey Header
    const Color accentMint = Color(0xFF99F5CD); // Mint Green

    final user = ref.watch(authProvider).user;
    const String dummyProfilePic = "https://cdn.pixabay.com/photo/2015/10/05/22/37/blank-profile-picture-973460_1280.png";

    // Image Logic: Local File -> Network URL -> Dummy
    ImageProvider displayImage;
    if (_pickedImage != null) {
      if (kIsWeb) {
        displayImage = NetworkImage(_pickedImage!.path, headers: ApiConfig.getHeaders(_pickedImage!.path));
      } else {
        displayImage = FileImage(File(_pickedImage!.path));
      }
    } else if (user?.profileImage != null && user!.profileImage!.isNotEmpty) {
      displayImage = NetworkImage(user.profileImage!, headers: ApiConfig.getHeaders(user.profileImage!));
    } else {
      displayImage = NetworkImage(dummyProfilePic, headers: ApiConfig.getHeaders(dummyProfilePic));
    }

    return Scaffold(
      backgroundColor: bgBlack,

      // -------------------------
      // APP BAR
      // -------------------------
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: Text(
          "Edit Profile",
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 18, color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          const SizedBox(width: 48), // Spacer to maintain alignment if needed, or remove completely
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),

      body: SingleChildScrollView(
        child: Column(
          children: [

            // -------------------------
            // HEADER PROFILE CARD
            // -------------------------
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              padding: const EdgeInsets.symmetric(vertical: 32),
              width: double.infinity,
              decoration: BoxDecoration(
                color: cardDark,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Column(
                children: [
                  Stack(
                    children: [
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          image: DecorationImage(
                            image: displayImage,
                            fit: BoxFit.cover,
                            onError: (exception, stackTrace) {
                              debugPrint('Error loading profile image: $exception');
                            },
                          ),
                          // Fallback color if image fails
                          color: Colors.grey[800],
                        ),
                        // Show icon if no image
                        child: (displayImage is NetworkImage && displayImage.url == dummyProfilePic)
                            ? const Icon(Icons.person, size: 60, color: Colors.white)
                            : null,
                      ),

                      // Camera Icon Button
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: accentMint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt_outlined, size: 18, color: Colors.black),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _nameController.text.toUpperCase(),
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    _emailController.text,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // -------------------------
            // FORM SECTION
            // -------------------------
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   Text("Personal Information", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
                   const SizedBox(height: 20),
                   _buildOutlinedField("Name", _nameController, accentMint),
                   const SizedBox(height: 16),
                   _buildOutlinedField("Email", _emailController, accentMint),
                   const SizedBox(height: 16),
                   _buildOutlinedField("Password", _passwordController, accentMint, isPassword: true),
                   const SizedBox(height: 16),
                   _buildOutlinedField("Confirm password", _confirmPasswordController, accentMint, isPassword: true),
                   const SizedBox(height: 32),

                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () async {
                        final nameParts = _nameController.text.trim().split(' ');
                        final firstName = nameParts.isNotEmpty ? nameParts.first : '';
                        final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';
                        
                        dynamic data;
                        if (_pickedImage != null) {
                           final bytes = await _pickedImage!.readAsBytes();
                           data = FormData.fromMap({
                             'first_name': firstName,
                             'last_name': lastName,
                             'profile_image': MultipartFile.fromBytes(
                               bytes,
                               filename: _pickedImage!.name,
                             ),
                           });
                        } else {
                           data = {
                            'first_name': firstName,
                            'last_name': lastName,
                          };
                        }
                        
                        final success = await ref.read(authProvider.notifier).updateProfile(data);
                        
                        if (context.mounted) {
                          if (success) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Profile updated successfully!'), backgroundColor: Colors.green),
                            );
                            context.pop();
                          } else {
                             ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(ref.read(authProvider).error ?? 'Update failed'), backgroundColor: Colors.red),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accentMint,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: ref.watch(authProvider).isLoading 
                          ? const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : Text(
                              "Update",
                              style: GoogleFonts.poppins(
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16
                              )
                          ),
                    ),
                  ),
                  const SizedBox(height: 200), // Increased bottom space as requested
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOutlinedField(String label, TextEditingController controller, Color borderColor, {bool isPassword = false}) {
    return TextField(
      controller: controller,
      obscureText: isPassword,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      onChanged: (value) {
        if (label == "Name") setState(() {});
      },
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white, fontSize: 14),
        floatingLabelStyle: const TextStyle(color: Colors.white, fontSize: 14),
        filled: true,
        fillColor: Colors.black,
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor, width: 1.5),
        ),
        suffixIcon: const Icon(Icons.edit_outlined, color: Colors.white70, size: 20),
      ),
    );
  }
}
