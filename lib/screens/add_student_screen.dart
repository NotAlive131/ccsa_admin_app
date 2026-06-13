import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'bulk_upload_screen.dart';

class AddStudentScreen extends StatefulWidget {
  const AddStudentScreen({super.key});

  @override
  State<AddStudentScreen> createState() => _AddStudentScreenState();
}

class _AddStudentScreenState extends State<AddStudentScreen> {
  final nameController = TextEditingController();
  final regController = TextEditingController();
  final rollController = TextEditingController();

  bool loading = false;
  int? previewSemester;

  int _inferSemester(String regId) {
    try {
      final yearPrefix = int.parse(regId.substring(0, 2));
      final now = DateTime.now();
      final currentYearSuffix = now.year % 100;
      final fullYear = yearPrefix <= currentYearSuffix
          ? 2000 + yearPrefix
          : 1900 + yearPrefix;
      final joinedOn = DateTime(fullYear, 1);
      final monthDelta =
          (now.year - joinedOn.year) * 12 + (now.month - joinedOn.month);
      int semester = (monthDelta ~/ 6) + 1;

      if (semester < 1) semester = 1;
      if (semester > 6) semester = 6;

      return semester;
    } catch (_) {
      return 1;
    }
  }

  Future<void> addStudent() async {
    setState(() => loading = true);

    FirebaseApp? tempApp;

    try {
      final regId = regController.text.trim().toLowerCase();
      final name = nameController.text.trim();
      final roll = int.tryParse(rollController.text.trim());

      if (regId.isEmpty || name.isEmpty || roll == null) {
        throw "Fields cannot be empty";
      }

      final semNumber = _inferSemester(regId);
      final semesterId = "sem$semNumber";
      final email = "$regId@college.com";

      tempApp = await Firebase.initializeApp(
        name: "tempStudentApp_${DateTime.now().microsecondsSinceEpoch}",
        options: Firebase.app().options,
      );

      final userCred = await FirebaseAuth.instanceFor(app: tempApp)
          .createUserWithEmailAndPassword(
        email: email,
        password: regId,
      );

      await FirebaseFirestore.instance
          .collection("users")
          .doc(userCred.user!.uid)
          .set({
        "name": name,
        "regId": regId,
        "email": email,
        "role": "student",
        "semesterId": semesterId,
        "rollNo": roll,
        "department": "CCSA",
        "profilePic": "",
        "mustChangePassword": true,
        "createdAt": Timestamp.now(),
      });

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Student added (Sem $semNumber)")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (tempApp != null) {
        await tempApp.delete();
      }

      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? hintText,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: const Color(0xFFF8FAFD),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    regController.dispose();
    rollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.black,
        title: const Text("Add Student"),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const BulkUploadScreen(),
            ),
          );

          if (!mounted || result == null) return;

          final message = switch (result) {
            BulkUploadResult uploadResult =>
              "Bulk upload finished: ${uploadResult.successCount} added, ${uploadResult.failureCount} failed",
            _ => "Bulk upload finished",
          };

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          );
        },
        icon: const Icon(Icons.upload_file),
        label: const Text("Bulk Upload"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                    color: Colors.black.withOpacity(0.06),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Student account details",
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildTextField(
                    controller: nameController,
                    label: "Full Name",
                    icon: Icons.person_outline,
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    controller: regController,
                    label: "Registration ID",
                    hintText: "e.g. 23bca00016",
                    icon: Icons.badge_outlined,
                    onChanged: (value) {
                      setState(() {
                        previewSemester =
                            value.length >= 2 ? _inferSemester(value) : null;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    controller: rollController,
                    label: "Roll Number",
                    icon: Icons.format_list_numbered,
                    keyboardType: TextInputType.number,
                  ),
                  if (previewSemester != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.school_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Detected semester: $previewSemester",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: loading ? null : addStudent,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text("Add Student"),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
