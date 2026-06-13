import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class SubjectScreen extends StatefulWidget {
  const SubjectScreen({super.key});

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  final nameController = TextEditingController();

  String? selectedSemester;
  List<QueryDocumentSnapshot> teachers = [];
  List<String> selectedTeacherIds = [];
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    fetchTeachers();
  }

  Future<void> fetchTeachers() async {
    final snapshot = await FirebaseFirestore.instance
        .collection("users")
        .where("role", isEqualTo: "teacher")
        .get();

    if (!mounted) return;
    setState(() {
      teachers = snapshot.docs;
    });
  }

  Future<void> createSubject() async {
    if (nameController.text.trim().isEmpty ||
        selectedTeacherIds.isEmpty ||
        selectedSemester == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Fill all fields")),
      );
      return;
    }

    setState(() {
      _isCreating = true;
    });

    try {
      final firestore = FirebaseFirestore.instance;

      final teacherDocs = await Future.wait(
        selectedTeacherIds.map(
          (id) => firestore.collection("users").doc(id).get(),
        ),
      );

      final teacherNames =
          teacherDocs.map((doc) => doc["name"] as String).toList();

      final subjectRef = await firestore.collection("subjects").add({
        "name": nameController.text.trim(),
        "semesterId": selectedSemester,
        "teacherIds": selectedTeacherIds,
        "teacherNames": teacherNames,
        "createdAt": Timestamp.now(),
      });

      await firestore.collection("groups").add({
        "subjectId": subjectRef.id,
        "subjectName": nameController.text.trim(),
        "semesterId": selectedSemester,
        "teacherIds": selectedTeacherIds,
        "teacherNames": teacherNames,
        "createdAt": Timestamp.now(),
        "lastMessage": "",
        "lastMessageTime": Timestamp.now(),
      });

      nameController.clear();
      setState(() {
        selectedTeacherIds.clear();
        selectedSemester = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Subject created")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
      }
    }
  }

  Future<void> deleteSubject(String id) async {
    final firestore = FirebaseFirestore.instance;

    await firestore.collection("subjects").doc(id).delete();

    final groups = await firestore
        .collection("groups")
        .where("subjectId", isEqualTo: id)
        .get();

    for (final doc in groups.docs) {
      await firestore.collection("groups").doc(doc.id).delete();
    }
  }

  String _teacherName(String id) {
    final match = teachers.where((t) => t.id == id).toList();
    if (match.isEmpty) return "Unknown";
    return match.first["name"].toString();
  }

  Future<List<String>> _pickTeachers({
    required List<String> initialIds,
  }) async {
    final tempSelected = List<String>.from(initialIds);

    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Select Teachers"),
              content: SizedBox(
                width: double.maxFinite,
                child: teachers.isEmpty
                    ? const Center(child: Text("No teachers found"))
                    : ListView(
                        shrinkWrap: true,
                        children: teachers.map((t) {
                          return CheckboxListTile(
                            value: tempSelected.contains(t.id),
                            title: Text(t["name"]),
                            onChanged: (val) {
                              setDialogState(() {
                                if (val == true) {
                                  tempSelected.add(t.id);
                                } else {
                                  tempSelected.remove(t.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, tempSelected),
                  child: const Text("Done"),
                ),
              ],
            );
          },
        );
      },
    );

    return result ?? initialIds;
  }

  Future<void> openTeacherSelector() async {
    final picked = await _pickTeachers(initialIds: selectedTeacherIds);
    if (!mounted) return;
    setState(() {
      selectedTeacherIds = picked;
    });
  }

  Future<void> showEditSubjectDialog(QueryDocumentSnapshot subject) async {
    final editNameController =
        TextEditingController(text: subject["name"].toString());
    var editSemester = subject["semesterId"].toString();
    var editTeacherIds = List<String>.from(subject["teacherIds"] ?? []);

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Edit Subject"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: editNameController,
                      decoration: InputDecoration(
                        labelText: "Subject Name",
                        filled: true,
                        fillColor: const Color(0xFFF8FAFD),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: editSemester,
                      decoration: InputDecoration(
                        labelText: "Semester",
                        filled: true,
                        fillColor: const Color(0xFFF8FAFD),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: List.generate(6, (i) {
                        final sem = "sem${i + 1}";
                        return DropdownMenuItem(
                          value: sem,
                          child: Text("Semester ${i + 1}"),
                        );
                      }),
                      onChanged: (val) {
                        if (val == null) return;
                        setDialogState(() {
                          editSemester = val;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: () async {
                        final picked =
                            await _pickTeachers(initialIds: editTeacherIds);
                        setDialogState(() {
                          editTeacherIds = picked;
                        });
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFD),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFD9E2EF)),
                        ),
                        child: editTeacherIds.isEmpty
                            ? Text(
                                "Tap to select teachers",
                                style: TextStyle(color: Colors.grey[600]),
                              )
                            : Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: editTeacherIds
                                    .map((id) => Chip(
                                          label: Text(_teacherName(id)),
                                        ))
                                    .toList(),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                FilledButton(
                  onPressed: () async {
                    final firestore = FirebaseFirestore.instance;

                    final teacherDocs = await Future.wait(
                      editTeacherIds.map(
                        (id) => firestore.collection("users").doc(id).get(),
                      ),
                    );

                    final teacherNames =
                        teacherDocs.map((d) => d["name"] as String).toList();

                    await firestore.collection("subjects").doc(subject.id).update({
                      "name": editNameController.text.trim(),
                      "semesterId": editSemester,
                      "teacherIds": editTeacherIds,
                      "teacherNames": teacherNames,
                    });

                    final groupQuery = await firestore
                        .collection("groups")
                        .where("subjectId", isEqualTo: subject.id)
                        .get();

                    for (final doc in groupQuery.docs) {
                      await firestore.collection("groups").doc(doc.id).update({
                        "subjectName": editNameController.text.trim(),
                        "semesterId": editSemester,
                        "teacherIds": editTeacherIds,
                        "teacherNames": teacherNames,
                      });
                    }

                    if (!mounted) return;
                    Navigator.pop(context);
                  },
                  child: const Text("Save"),
                ),
              ],
            );
          },
        );
      },
    );

    editNameController.dispose();
  }

  Widget _teacherPicker({
    required List<String> ids,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFD),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD9E2EF)),
        ),
        child: ids.isEmpty
            ? Text(
                "Tap to select teachers",
                style: TextStyle(color: Colors.grey[600]),
              )
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ids.map((id) => Chip(label: Text(_teacherName(id)))).toList(),
              ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        title: const Text("Subjects"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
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
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Create a subject",
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Assign a semester and one or more teachers. A matching group will be created automatically.",
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.blueGrey.shade700,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: "Subject Name",
                      prefixIcon: const Icon(Icons.menu_book_outlined),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFD),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: selectedSemester,
                    decoration: InputDecoration(
                      labelText: "Semester",
                      filled: true,
                      fillColor: const Color(0xFFF8FAFD),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: List.generate(6, (i) {
                      final sem = "sem${i + 1}";
                      return DropdownMenuItem(
                        value: sem,
                        child: Text("Semester ${i + 1}"),
                      );
                    }),
                    onChanged: (val) {
                      setState(() {
                        selectedSemester = val;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "Teachers",
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _teacherPicker(
                    ids: selectedTeacherIds,
                    onTap: openTeacherSelector,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isCreating ? null : createSubject,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isCreating
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text("Create Subject"),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection("subjects")
                    .orderBy("createdAt", descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data!.docs;

                  if (docs.isEmpty) {
                    return Center(
                      child: Text(
                        "No subjects found",
                        style: theme.textTheme.bodyLarge,
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final subject = docs[index];
                      final teacherNames =
                          List<String>.from(subject["teacherNames"] ?? []);
                      final semester =
                          subject["semesterId"].toString().replaceAll("sem", "");

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        subject["name"],
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          _SubjectInfoChip(
                                            label: "Semester $semester",
                                          ),
                                          ...teacherNames.map(
                                            (name) => _SubjectInfoChip(label: name),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (value) async {
                                    if (value == "edit") {
                                      await showEditSubjectDialog(subject);
                                    } else if (value == "delete") {
                                      await deleteSubject(subject.id);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: "edit",
                                      child: Text("Edit"),
                                    ),
                                    PopupMenuItem(
                                      value: "delete",
                                      child: Text("Delete"),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => showEditSubjectDialog(subject),
                                    icon: const Icon(Icons.edit_outlined),
                                    label: const Text("Edit"),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    onPressed: () => deleteSubject(subject.id),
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
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectInfoChip extends StatelessWidget {
  const _SubjectInfoChip({required this.label});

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
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
