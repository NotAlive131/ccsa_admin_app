import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class AdminWeeklyTimetable extends StatefulWidget {
  const AdminWeeklyTimetable({super.key});

  @override
  State<AdminWeeklyTimetable> createState() => _AdminWeeklyTimetableState();
}

class _AdminWeeklyTimetableState extends State<AdminWeeklyTimetable> {
  String selectedSemester = "sem1";
  int selectedDay = 1;

  List<Map<String, dynamic>> subjects = [];
  List<Map<String, dynamic>> slots = [];
  bool _isLoading = true;
  bool _isSaving = false;

  final days = {
    1: "Monday",
    2: "Tuesday",
    3: "Wednesday",
    4: "Thursday",
    5: "Friday",
  };

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    setState(() {
      _isLoading = true;
    });

    await fetchSubjects();
    await loadDay();

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> fetchSubjects() async {
    final snap = await FirebaseFirestore.instance
        .collection("subjects")
        .where("semesterId", isEqualTo: selectedSemester)
        .get();

    subjects = snap.docs.map((d) {
      return {
        "id": d.id,
        "name": d["name"],
        "teacherIds": List<String>.from(d["teacherIds"]),
        "teacherNames": List<String>.from(d["teacherNames"]),
      };
    }).toList();
  }

  Future<void> loadDay() async {
    final snap = await FirebaseFirestore.instance
        .collection("timetables")
        .doc(selectedSemester)
        .collection("slots")
        .where("day", isEqualTo: selectedDay)
        .orderBy("index")
        .get();

    slots = snap.docs.map((doc) {
      final d = doc.data();

      return {
        "type": d["type"],
        "subjectId": d["subjectId"],
        "subjectName": d["subjectName"],
        "teacherId": d["teacherId"],
        "teacherName": d["teacherName"],
        "startHour": d["startHour"],
        "startMinute": d["startMinute"],
        "endHour": d["endHour"],
        "endMinute": d["endMinute"],
        "teachers": _buildTeachers(d["subjectId"]),
      };
    }).toList();

    if (mounted) {
      setState(() {});
    }
  }

  List<Map<String, String>>? _buildTeachers(String? subjectId) {
    if (subjectId == null) return null;

    final subject = subjects.where((s) => s["id"] == subjectId).toList();

    if (subject.isEmpty) return null;

    final s = subject.first;

    return List.generate(
      s["teacherIds"].length,
      (i) => {
        "id": s["teacherIds"][i],
        "name": s["teacherNames"][i],
      },
    );
  }

  void addSlot() {
    slots.add({
      "type": "NA",
      "subjectId": null,
      "subjectName": null,
      "teacherId": null,
      "teacherName": null,
      "teachers": null,
      "startHour": null,
      "startMinute": null,
      "endHour": null,
      "endMinute": null,
    });
    setState(() {});
  }

  Future<TimeOfDay?> pickTime() async {
    return showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
  }

  String formatTime(int? h, int? m) {
    if (h == null || m == null) return "--:--";
    final time = TimeOfDay(hour: h, minute: m);
    return time.format(context);
  }

  Color _slotAccent(String type) {
    switch (type) {
      case "SUBJECT":
        return const Color(0xFF1565C0);
      case "LUNCH":
        return const Color(0xFFEF6C00);
      default:
        return const Color(0xFF78909C);
    }
  }

  String _slotLabel(String type) {
    switch (type) {
      case "SUBJECT":
        return "Class Slot";
      case "LUNCH":
        return "Lunch Break";
      default:
        return "Open Slot";
    }
  }

  Widget _buildTimeButton({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD9E2EF)),
            color: const Color(0xFFF8FAFD),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.blueGrey.shade700,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dropdownText(String text) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
  }

  Widget buildSlot(int index) {
    final slot = slots[index];
    final type = (slot["type"] ?? "NA").toString();
    final accent = _slotAccent(type);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    "Slot ${index + 1}",
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _slotLabel(type),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: "Remove slot",
                  onPressed: () {
                    slots.removeAt(index);
                    setState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField(
              isExpanded: true,
              value: slot["type"],
              decoration: const InputDecoration(
                labelText: "Slot Type",
                filled: true,
                fillColor: Color(0xFFF8FAFD),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(16)),
                  borderSide: BorderSide.none,
                ),
              ),
              items: const [
                DropdownMenuItem(value: "NA", child: Text("NA")),
                DropdownMenuItem(value: "SUBJECT", child: Text("Subject")),
                DropdownMenuItem(value: "LUNCH", child: Text("Lunch")),
              ],
              onChanged: (val) {
                setState(() {
                  slot["type"] = val;
                  slot["subjectId"] = null;
                  slot["subjectName"] = null;
                  slot["teacherId"] = null;
                  slot["teacherName"] = null;
                  slot["teachers"] = null;
                });
              },
            ),
            if (slot["type"] == "SUBJECT") ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: slot["subjectId"] as String?,
                decoration: const InputDecoration(
                  labelText: "Subject",
                  filled: true,
                  fillColor: Color(0xFFF8FAFD),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                    borderSide: BorderSide.none,
                  ),
                ),
                hint: _dropdownText("Select subject"),
                selectedItemBuilder: (context) {
                  return subjects.map((s) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: _dropdownText(s["name"].toString()),
                    );
                  }).toList();
                },
                items: subjects.map((s) {
                  return DropdownMenuItem(
                    value: s["id"] as String,
                    child: _dropdownText(s["name"].toString()),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val == null) return;
                  final subject = subjects.firstWhere((s) => s["id"] == val);

                  setState(() {
                    slot["subjectId"] = val;
                    slot["subjectName"] = subject["name"];
                    slot["teacherName"] = null;
                    slot["teachers"] = List.generate(
                      subject["teacherIds"].length,
                      (i) => {
                        "id": subject["teacherIds"][i],
                        "name": subject["teacherNames"][i],
                      },
                    );
                    slot["teacherId"] = null;
                  });
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField(
                isExpanded: true,
                value: slot["teacherId"],
                decoration: const InputDecoration(
                  labelText: "Teacher",
                  filled: true,
                  fillColor: Color(0xFFF8FAFD),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                    borderSide: BorderSide.none,
                  ),
                ),
                hint: _dropdownText("Select teacher"),
                items: (slot["teachers"] as List?)
                    ?.map((t) {
                      return DropdownMenuItem(
                        value: t["id"],
                        child: _dropdownText(t["name"]),
                      );
                    })
                    .toList(),
                onChanged: (slot["teachers"] == null)
                    ? null
                    : (val) {
                        final teacher = (slot["teachers"] as List)
                            .firstWhere((t) => t["id"] == val);

                        setState(() {
                          slot["teacherId"] = teacher["id"];
                          slot["teacherName"] = teacher["name"];
                        });
                      },
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                _buildTimeButton(
                  label: "Start Time",
                  value: formatTime(slot["startHour"], slot["startMinute"]),
                  onTap: () async {
                    final t = await pickTime();
                    if (t != null) {
                      setState(() {
                        slot["startHour"] = t.hour;
                        slot["startMinute"] = t.minute;
                      });
                    }
                  },
                ),
                const SizedBox(width: 10),
                _buildTimeButton(
                  label: "End Time",
                  value: formatTime(slot["endHour"], slot["endMinute"]),
                  onTap: () async {
                    final t = await pickTime();
                    if (t != null) {
                      setState(() {
                        slot["endHour"] = t.hour;
                        slot["endMinute"] = t.minute;
                      });
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> saveDay() async {
    setState(() {
      _isSaving = true;
    });

    try {
      final ref = FirebaseFirestore.instance
          .collection("timetables")
          .doc(selectedSemester);

      final old =
          await ref.collection("slots").where("day", isEqualTo: selectedDay).get();

      for (final doc in old.docs) {
        await doc.reference.delete();
      }

      for (int i = 0; i < slots.length; i++) {
        final s = slots[i];

        await ref.collection("slots").doc("day${selectedDay}_slot$i").set({
          "day": selectedDay,
          "index": i,
          "type": s["type"],
          "subjectId": s["subjectId"],
          "subjectName": s["subjectName"],
          "teacherId": s["teacherId"],
          "teacherName": s["teacherName"],
          "startHour": s["startHour"],
          "startMinute": s["startMinute"],
          "endHour": s["endHour"],
          "endMinute": s["endMinute"],
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Day saved")),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayName = days[selectedDay] ?? "Day";

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        title: const Text("Timetable Builder"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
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
                  const Text(
                    "Build a day timetable",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Choose a semester and weekday, then arrange the slots below.",
                    style: TextStyle(
                      color: Colors.blueGrey.shade700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField(
                          isExpanded: true,
                          value: selectedSemester,
                          decoration: const InputDecoration(
                            labelText: "Semester",
                            filled: true,
                            fillColor: Color(0xFFF8FAFD),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.all(Radius.circular(16)),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: List.generate(6, (i) {
                            final sem = "sem${i + 1}";
                            return DropdownMenuItem(
                              value: sem,
                              child: _dropdownText("Semester ${i + 1}"),
                            );
                          }),
                          onChanged: (val) async {
                            if (val == null) return;
                            setState(() {
                              selectedSemester = val;
                              _isLoading = true;
                            });
                            await fetchSubjects();
                            await loadDay();
                            if (!mounted) return;
                            setState(() {
                              _isLoading = false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField(
                          isExpanded: true,
                          value: selectedDay,
                          decoration: const InputDecoration(
                            labelText: "Day",
                            filled: true,
                            fillColor: Color(0xFFF8FAFD),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.all(Radius.circular(16)),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: days.entries.map((e) {
                            return DropdownMenuItem(
                              value: e.key,
                              child: _dropdownText(e.value),
                            );
                          }).toList(),
                          onChanged: (val) async {
                            if (val == null) return;
                            setState(() {
                              selectedDay = val;
                              _isLoading = true;
                            });
                            await loadDay();
                            if (!mounted) return;
                            setState(() {
                              _isLoading = false;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _MetaChip(
                        label:
                            "Semester ${selectedSemester.replaceAll("sem", "")}",
                      ),
                      _MetaChip(label: dayName),
                      _MetaChip(label: "${slots.length} slots"),
                      _MetaChip(label: "${subjects.length} subjects"),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : slots.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_view_day_outlined,
                                size: 44,
                                color: Colors.blueGrey.shade400,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                "No slots added for this day yet.",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "Tap Add Slot to start building the timetable.",
                                style: TextStyle(
                                  color: Colors.blueGrey.shade700,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                        itemCount: slots.length,
                        itemBuilder: (_, i) => buildSlot(i),
                      ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isSaving ? null : addSlot,
                icon: const Icon(Icons.add),
                label: const Text("Add Slot"),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _isSaving ? null : saveDay,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_isSaving ? "Saving..." : "Save Day"),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F7FB),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD9E2EF)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
