import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/user_account_deletion_service.dart';

class StudentListScreen extends StatefulWidget {
  const StudentListScreen({super.key});

  @override
  State<StudentListScreen> createState() => _StudentListScreenState();
}

class _StudentListScreenState extends State<StudentListScreen> {
  final TextEditingController _searchController = TextEditingController();
  int? _selectedSemester;

  Future<void> deleteStudent({
    required String id,
    required String email,
    required String regId,
  }) async {
    await UserAccountDeletionService.deleteUserAccount(
      uid: id,
      email: email,
      password: regId,
    );
  }

  Future<void> _updateStudent({
    required String id,
    required String name,
    required String regId,
    required String rollNo,
    required int semester,
  }) async {
    await FirebaseFirestore.instance.collection("users").doc(id).update({
      "name": name.trim(),
      "regId": regId.trim().toLowerCase(),
      "email": "${regId.trim().toLowerCase()}@college.com",
      "rollNo": int.tryParse(rollNo.trim()) ?? rollNo.trim(),
      "semesterId": "sem$semester",
    });
  }

  int _parseSemester(dynamic semesterValue) {
    final raw = (semesterValue ?? "sem1").toString().toLowerCase();
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final semester = int.tryParse(digits) ?? 1;
    return semester.clamp(1, 6);
  }

  Future<void> _showDeleteDialog(QueryDocumentSnapshot student) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete Student"),
        content: const Text(
          "Are you sure? This action cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final data = student.data() as Map<String, dynamic>;
      final email = (data["email"] ?? "").toString().trim();
      final regId = (data["regId"] ?? "").toString().trim();

      try {
        await deleteStudent(
          id: student.id,
          email: email,
          regId: regId,
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Student deleted")),
        );
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  Future<void> _showEditDialog(QueryDocumentSnapshot student) async {
    final data = student.data() as Map<String, dynamic>;
    final nameController =
        TextEditingController(text: (data["name"] ?? "").toString());
    final regIdController =
        TextEditingController(text: (data["regId"] ?? "").toString());
    final rollController =
        TextEditingController(text: (data["rollNo"] ?? "").toString());
    var semester = _parseSemester(data["semesterId"]);
    var isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Edit Student"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: "Name",
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: regIdController,
                      decoration: const InputDecoration(
                        labelText: "Registration ID",
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: rollController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: "Roll Number",
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<int>(
                      value: semester,
                      decoration: const InputDecoration(
                        labelText: "Semester",
                      ),
                      items: List.generate(
                        6,
                        (index) => DropdownMenuItem(
                          value: index + 1,
                          child: Text("Semester ${index + 1}"),
                        ),
                      ),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() {
                          semester = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text("Cancel"),
                ),
                FilledButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          final regId = regIdController.text.trim();
                          final rollNo = rollController.text.trim();

                          if (name.isEmpty || regId.isEmpty || rollNo.isEmpty) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text("All fields are required"),
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                          });

                          try {
                            await _updateStudent(
                              id: student.id,
                              name: name,
                              regId: regId,
                              rollNo: rollNo,
                              semester: semester,
                            );

                            if (!mounted) return;
                            Navigator.pop(dialogContext);
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text("Student updated"),
                              ),
                            );
                          } catch (error) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(content: Text("Update failed: $error")),
                            );
                          } finally {
                            if (dialogContext.mounted) {
                              setDialogState(() {
                                isSaving = false;
                              });
                            }
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text("Save"),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    regIdController.dispose();
    rollController.dispose();
  }

  void _showStudentActions(QueryDocumentSnapshot student) {
    final data = student.data() as Map<String, dynamic>;
    final name = (data["name"] ?? "Student").toString();

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 14),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text("Edit student"),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showEditDialog(student);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text("Delete student"),
                  textColor: Colors.red,
                  iconColor: Colors.red,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showDeleteDialog(student);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchController.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        title: const Text("Students"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("users")
            .where("role", isEqualTo: "student")
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  "Could not load students right now.",
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(child: Text("No students found"));
          }

          final studentsBySemester = <int, List<QueryDocumentSnapshot>>{
            for (var semester = 1; semester <= 6; semester++) semester: [],
          };

          for (final student in docs) {
            final data = student.data() as Map<String, dynamic>;
            final semester = _parseSemester(data["semesterId"]);
            studentsBySemester[semester]!.add(student);
          }

          for (final semesterStudents in studentsBySemester.values) {
            semesterStudents.sort((a, b) {
              final aData = a.data() as Map<String, dynamic>;
              final bData = b.data() as Map<String, dynamic>;
              final aRoll =
                  int.tryParse((aData["rollNo"] ?? "").toString()) ?? 1 << 30;
              final bRoll =
                  int.tryParse((bData["rollNo"] ?? "").toString()) ?? 1 << 30;
              if (aRoll != bRoll) {
                return aRoll.compareTo(bRoll);
              }

              final aName = (aData["name"] ?? "").toString().toLowerCase();
              final bName = (bData["name"] ?? "").toString().toLowerCase();
              return aName.compareTo(bName);
            });
          }

          final semesterScopedStudents = _selectedSemester == null
              ? docs
              : studentsBySemester[_selectedSemester] ?? const [];

          final visibleStudents = semesterScopedStudents.where((student) {
            if (query.isEmpty) {
              return true;
            }

            final data = student.data() as Map<String, dynamic>;
            final name = (data["name"] ?? "").toString().toLowerCase();
            final regId = (data["regId"] ?? "").toString().toLowerCase();
            return name.contains(query) || regId.contains(query);
          }).toList();

          final totalStudents = docs.length;
          final activeLabel =
              _selectedSemester == null ? "All semesters" : "Semester $_selectedSemester";

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Search and filter students",
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "$totalStudents students total. Showing ${visibleStudents.length} in $activeLabel.",
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.blueGrey.shade700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: "Search by name or registration ID",
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.close),
                                ),
                          filled: true,
                          fillColor: const Color(0xFFF7F9FC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          ChoiceChip(
                            label: Text("All • $totalStudents"),
                            selected: _selectedSemester == null,
                            onSelected: (_) {
                              setState(() {
                                _selectedSemester = null;
                              });
                            },
                            selectedColor:
                                theme.colorScheme.primary.withOpacity(0.14),
                            labelStyle: TextStyle(
                              color: _selectedSemester == null
                                  ? theme.colorScheme.primary
                                  : Colors.black87,
                              fontWeight: FontWeight.w600,
                            ),
                            side: BorderSide(
                              color: _selectedSemester == null
                                  ? theme.colorScheme.primary.withOpacity(0.25)
                                  : const Color(0xFFD9E2EF),
                            ),
                            backgroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          ...List.generate(6, (index) {
                            final semester = index + 1;
                            final isSelected = semester == _selectedSemester;
                            final count = studentsBySemester[semester]!.length;

                            return ChoiceChip(
                              label: Text("Sem $semester • $count"),
                              selected: isSelected,
                              onSelected: (_) {
                                setState(() {
                                  _selectedSemester = semester;
                                });
                              },
                              selectedColor:
                                  theme.colorScheme.primary.withOpacity(0.14),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? theme.colorScheme.primary
                                    : Colors.black87,
                                fontWeight: FontWeight.w600,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? theme.colorScheme.primary.withOpacity(0.25)
                                    : const Color(0xFFD9E2EF),
                              ),
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: visibleStudents.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            query.isEmpty
                                ? "No students found in $activeLabel."
                                : "No students matched \"$query\" in $activeLabel.",
                            style: theme.textTheme.bodyLarge,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: visibleStudents.length,
                        itemBuilder: (context, index) {
                          final student = visibleStudents[index];
                          final data = student.data() as Map<String, dynamic>;
                          final name = (data["name"] ?? "[No Name]").toString();
                          final regId = (data["regId"] ?? "[No ID]").toString();
                          final rollNo = (data["rollNo"] ?? "N/A").toString();
                          final semester = _parseSemester(data["semesterId"]);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            elevation: 1.5,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: Colors.blue.shade100,
                                        child: Text(
                                          name.isNotEmpty
                                              ? name[0].toUpperCase()
                                              : "?",
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              "Reg ID: $regId",
                                              style: TextStyle(
                                                color: Colors.blueGrey.shade700,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                _InfoChip(label: "Roll $rollNo"),
                                                _InfoChip(label: "Sem $semester"),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () =>
                                            _showStudentActions(student),
                                        icon: const Icon(Icons.more_vert),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () =>
                                              _showEditDialog(student),
                                          icon: const Icon(Icons.edit_outlined),
                                          label: const Text("Edit"),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: FilledButton.tonalIcon(
                                          onPressed: () =>
                                              _showDeleteDialog(student),
                                          icon: const Icon(Icons.delete_outline),
                                          label: const Text("Delete"),
                                          style: FilledButton.styleFrom(
                                            foregroundColor: Colors.red.shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F7FB),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD9E2EF)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
