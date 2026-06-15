import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class CreateNotesScreen extends StatefulWidget {
  const CreateNotesScreen({super.key});

  @override
  State<CreateNotesScreen> createState() => _CreateNotesScreenState();
}

class _CreateNotesScreenState extends State<CreateNotesScreen> {
  final _titleController = TextEditingController();

  String? _selectedSemester;
  String? _selectedSubjectName;
  String _selectedType = 'note'; // 'note' or 'pyq'

  List<Map<String, dynamic>> _subjects = [];
  bool _loadingSubjects = false;

  PlatformFile? _pickedFile;
  bool _uploading = false;
  double _uploadProgress = 0;

  final _semesters = List.generate(6, (i) => 'sem${i + 1}');

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _fetchSubjects(String semesterId) async {
    setState(() {
      _loadingSubjects = true;
      _selectedSubjectName = null;
      _subjects = [];
    });

    final snap = await FirebaseFirestore.instance
        .collection('subjects')
        .where('semesterId', isEqualTo: semesterId)
        .get();

    final list = snap.docs.map((d) {
      final data = d.data();
      return {
        'id': d.id,
        'name': data['name'] ?? '',
      };
    }).toList();

    list.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

    if (!mounted) return;
    setState(() {
      _subjects = list;
      _loadingSubjects = false;
    });
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.isNotEmpty) {
      setState(() => _pickedFile = result.files.first);
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<String?> _uploadToCloudinary(String filePath) async {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/ddbjtq6aj/raw/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = 'ccsa_app'
      ..files.add(await http.MultipartFile.fromPath('file', filePath));

    final response = await request.send();

    if (response.statusCode == 200) {
      final body = await response.stream.bytesToString();
      final data = jsonDecode(body);
      return data['secure_url'] as String?;
    }
    return null;
  }


  Future<void> _submit() async {
    // Validation
    if (_selectedSemester == null) {
      _showSnackBar('Please select a semester');
      return;
    }
    if (_selectedSubjectName == null) {
      _showSnackBar('Please select a subject');
      return;
    }
    if (_titleController.text.trim().isEmpty) {
      _showSnackBar('Please enter a title');
      return;
    }
    if (_pickedFile == null) {
      _showSnackBar('Please pick a PDF file');
      return;
    }

    setState(() {
      _uploading = true;
      _uploadProgress = 0.2;
    });

    try {

      setState(() => _uploadProgress = 0.4);
      final fileUrl = await _uploadToCloudinary(_pickedFile!.path!);

      if (fileUrl == null) {
        _showSnackBar('Failed to upload file to Cloudinary');
        setState(() => _uploading = false);
        return;
      }

      setState(() => _uploadProgress = 0.7);

      await FirebaseFirestore.instance.collection('study_materials').add({
        'title': _titleController.text.trim(),
        'type': _selectedType,
        'subjectName': _selectedSubjectName,
        'semesterId': _selectedSemester,
        'fileName': _pickedFile!.name,
        'fileSize': _formatFileSize(_pickedFile!.size),
        'fileUrl': fileUrl,
        'uploadedBy': 'Admin',
        'uploadedAt': Timestamp.now(),
      });

      setState(() => _uploadProgress = 1.0);

      if (!mounted) return;

      _showSnackBar('Study material uploaded successfully!', isError: false);

      // Reset form
      setState(() {
        _titleController.clear();
        _pickedFile = null;
        _uploading = false;
        _uploadProgress = 0;
      });
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Upload failed: $e');
      setState(() => _uploading = false);
    }
  }

  void _showSnackBar(String message, {bool isError = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Upload Study Material'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [


            // ── Semester Dropdown ────────────────────────────────────
            _buildLabel('Semester'),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _selectedSemester,
              decoration: _inputDecoration('Select semester'),
              items: _semesters.map((s) {
                final num = s.replaceAll('sem', '');
                return DropdownMenuItem(
                  value: s,
                  child: Text('Semester $num'),
                );
              }).toList(),
              onChanged: (val) {
                setState(() => _selectedSemester = val);
                if (val != null) _fetchSubjects(val);
              },
            ),
            const SizedBox(height: 20),

            // ── Subject Dropdown ────────────────────────────────────
            _buildLabel('Subject'),
            const SizedBox(height: 6),
            _loadingSubjects
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : DropdownButtonFormField<String>(
                    initialValue: _selectedSubjectName,
                    isExpanded: true,
                    decoration: _inputDecoration(
                      _selectedSemester == null
                          ? 'Select a semester first'
                          : _subjects.isEmpty
                              ? 'No subjects found'
                              : 'Select subject',
                    ),
                    items: _subjects.map((s) {
                      return DropdownMenuItem(
                        value: s['name'] as String,
                        child: Text(
                          s['name'] as String,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _subjects.isEmpty
                        ? null
                        : (val) {
                            setState(() => _selectedSubjectName = val);
                          },
                  ),
            const SizedBox(height: 20),

            // ── Type Selector ───────────────────────────────────────
            _buildLabel('Material Type'),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'note',
                  label: Text('Lecture Note'),
                  icon: Icon(Icons.menu_book),
                ),
                ButtonSegment(
                  value: 'pyq',
                  label: Text('Previous Year Paper'),
                  icon: Icon(Icons.history_edu),
                ),
              ],
              selected: {_selectedType},
              onSelectionChanged: (val) {
                setState(() => _selectedType = val.first);
              },
              style: ButtonStyle(
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Title ───────────────────────────────────────────────
            _buildLabel('Title'),
            const SizedBox(height: 6),
            TextField(
              controller: _titleController,
              decoration: _inputDecoration('e.g. Unit 1: Introduction'),
            ),
            const SizedBox(height: 20),

            // ── File Picker ─────────────────────────────────────────
            _buildLabel('PDF File'),
            const SizedBox(height: 6),
            InkWell(
              onTap: _uploading ? null : _pickFile,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _pickedFile != null
                        ? colorScheme.primary.withValues(alpha: 0.5)
                        : Colors.grey.shade300,
                    width: 1.5,
                  ),
                ),
                child: _pickedFile != null
                    ? Row(
                        children: [
                          Icon(Icons.picture_as_pdf,
                              color: Colors.red.shade700, size: 32),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _pickedFile!.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatFileSize(_pickedFile!.size),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () =>
                                setState(() => _pickedFile = null),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          Icon(Icons.cloud_upload_outlined,
                              size: 36, color: Colors.grey[500]),
                          const SizedBox(height: 8),
                          Text(
                            'Tap to select a PDF',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'PDF files only',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 28),

            // ── Upload Progress ─────────────────────────────────────
            if (_uploading) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _uploadProgress,
                  minHeight: 6,
                  backgroundColor: Colors.grey.shade200,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _uploadProgress < 0.4
                    ? 'Preparing...'
                    : _uploadProgress < 0.7
                        ? 'Uploading to Cloudinary...'
                        : _uploadProgress < 1.0
                            ? 'Saving to database...'
                            : 'Done!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              const SizedBox(height: 16),
            ],

            // ── Submit Button ───────────────────────────────────────
            FilledButton.icon(
              onPressed: _uploading ? null : _submit,
              icon: _uploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload),
              label: Text(
                _uploading ? 'Uploading...' : 'Upload Material',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────
  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
