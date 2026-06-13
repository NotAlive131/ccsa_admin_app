import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

class BulkUploadScreen extends StatefulWidget {
  const BulkUploadScreen({super.key});

  @override
  State<BulkUploadScreen> createState() => _BulkUploadScreenState();
}

class _BulkUploadScreenState extends State<BulkUploadScreen> {
  static const Map<String, List<String>> _headerAliases = {
    'name': ['name', 'student name', 'full name'],
    'regid': ['regid', 'reg id', 'registration id', 'registration', 'id'],
    'rollno': ['rollno', 'roll no', 'roll', 'roll number'],
  };

  List<_ParsedStudentRow> _rows = const [];
  bool _isPicking = false;
  bool _isUploading = false;
  String? _selectedFileName;
  String? _fileHint;
  BulkUploadResult? _lastSummary;

  int _inferSemester(String regId) {
    try {
      final yearPrefix = int.parse(regId.substring(0, 2));
      final currentYear = DateTime.now().year % 100;
      int semester = (currentYear - yearPrefix) * 2;

      if (semester < 1) {
        semester = 1;
      }
      if (semester > 6) {
        semester = 6;
      }

      return semester;
    } catch (_) {
      return 1;
    }
  }

  Future<void> _pickCsv() async {
    setState(() {
      _isPicking = true;
      _fileHint = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        withData: true,
      );

      if (result == null) {
        return;
      }

      final file = result.files.single;
      final fileBytes = file.bytes;
      final filePath = file.path;
      if (fileBytes == null && filePath == null) {
        throw const FormatException('The selected file could not be opened.');
      }

      final bytes = fileBytes ?? await File(filePath!).readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true).replaceFirst('\uFEFF', '');
      final rawRows = const CsvToListConverter(
        shouldParseNumbers: false,
        eol: '\n',
      ).convert(content);

      if (rawRows.isEmpty) {
        throw const FormatException('The selected CSV file is empty.');
      }

      final parsedRows = _parseRows(rawRows);

      setState(() {
        _selectedFileName = file.name;
        _rows = parsedRows;
        _lastSummary = null;
        _fileHint = parsedRows.isEmpty
            ? 'No student rows were found in the file.'
            : 'Review the preview below before uploading.';
      });
    } on FormatException catch (error) {
      setState(() {
        _rows = const [];
        _selectedFileName = null;
        _fileHint = error.message.toString();
        _lastSummary = null;
      });
    } catch (error) {
      setState(() {
        _rows = const [];
        _selectedFileName = null;
        _fileHint = 'Could not read CSV: $error';
        _lastSummary = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isPicking = false;
        });
      }
    }
  }

  List<_ParsedStudentRow> _parseRows(List<List<dynamic>> rawRows) {
    final normalizedRows = rawRows
        .where((row) => row.any((cell) => cell.toString().trim().isNotEmpty))
        .toList();

    if (normalizedRows.isEmpty) {
      return const [];
    }

    final firstRow = normalizedRows.first;
    final headerMap = _buildHeaderMap(firstRow);
    final hasHeader =
        headerMap.containsKey('name') && headerMap.containsKey('regid');

    final nameIndex = hasHeader ? headerMap['name']! : 0;
    final regIdIndex = hasHeader ? headerMap['regid']! : 1;
    final rollIndex = hasHeader ? headerMap['rollno'] : 2;

    if (!hasHeader && normalizedRows.first.length < 3) {
      throw const FormatException(
        'CSV should include name, regId, and rollNo columns.',
      );
    }

    final dataRows = hasHeader ? normalizedRows.skip(1) : normalizedRows;
    final parsed = <_ParsedStudentRow>[];

    for (var index = 0; index < dataRows.length; index++) {
      final row = dataRows.elementAt(index);
      final sourceLine = hasHeader ? index + 2 : index + 1;
      parsed.add(
        _ParsedStudentRow.fromCsv(
          lineNumber: sourceLine,
          cells: row,
          nameIndex: nameIndex,
          regIdIndex: regIdIndex,
          rollIndex: rollIndex,
          inferSemester: _inferSemester,
        ),
      );
    }

    return parsed;
  }

  Map<String, int> _buildHeaderMap(List<dynamic> row) {
    final headers = <String, int>{};

    for (var index = 0; index < row.length; index++) {
      final normalized = row[index]
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll('_', ' ')
          .replaceAll('-', ' ');

      for (final entry in _headerAliases.entries) {
        if (entry.value.contains(normalized)) {
          headers[entry.key] = index;
        }
      }
    }

    return headers;
  }

  Future<void> _uploadStudents() async {
    if (_rows.isEmpty || _isUploading) {
      return;
    }

    setState(() {
      _isUploading = true;
      _lastSummary = null;
    });

    final validRows = _rows.where((row) => row.isValid).toList();
    final invalidRows = _rows.where((row) => !row.isValid).toList();
    final errors = invalidRows
        .map((row) => 'Line ${row.lineNumber}: ${row.validationMessage}')
        .toList();

    var successCount = 0;

    for (var index = 0; index < validRows.length; index++) {
      final row = validRows[index];
      final tempAppName =
          'bulkStudentUpload_${DateTime.now().microsecondsSinceEpoch}_$index';
      FirebaseApp? tempApp;

      try {
        tempApp = await Firebase.initializeApp(
          name: tempAppName,
          options: Firebase.app().options,
        );

        final userCred = await FirebaseAuth.instanceFor(app: tempApp)
            .createUserWithEmailAndPassword(
          email: row.email,
          password: row.regId,
        );

        await FirebaseFirestore.instance
            .collection('users')
            .doc(userCred.user!.uid)
            .set({
          'name': row.name,
          'regId': row.regId,
          'email': row.email,
          'role': 'student',
          'semesterId': 'sem${row.semester}',
          'department': 'CCSA',
          'profilePic': '',
          'rollNo': row.rollNo,
          'mustChangePassword': true,
          'createdAt': Timestamp.now(),
        });

        successCount++;
      } on FirebaseAuthException catch (error) {
        errors.add(
          'Line ${row.lineNumber}: ${error.message ?? error.code}',
        );
      } catch (error) {
        errors.add('Line ${row.lineNumber}: $error');
      } finally {
        if (tempApp != null) {
          await tempApp.delete();
        }
      }
    }

    final summary = BulkUploadResult(
      totalRows: _rows.length,
      successCount: successCount,
      failureCount: _rows.length - successCount,
      errors: errors,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _isUploading = false;
      _lastSummary = summary;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(summary.snackMessage),
        behavior: SnackBarBehavior.floating,
      ),
    );

    if (successCount > 0 && summary.failureCount == 0) {
      Navigator.pop(context, summary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final validCount = _rows.where((row) => row.isValid).length;
    final invalidCount = _rows.length - validCount;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        title: const Text('Bulk Upload Students'),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildActionsCard(theme),
              const SizedBox(height: 18),
              if (_rows.isNotEmpty) _buildStatsRow(theme, validCount, invalidCount),
              if (_rows.isNotEmpty) const SizedBox(height: 18),
              if (_rows.isNotEmpty) _buildPreviewCard(theme),
              if (_lastSummary != null) ...[
                const SizedBox(height: 18),
                _buildSummaryCard(theme, _lastSummary!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionsCard(ThemeData theme) {
    return Container(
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
            'Choose a CSV file',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedFileName == null
                ? 'No file selected yet.'
                : 'Selected file: $_selectedFileName',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.black87,
            ),
          ),
          if (_fileHint != null) ...[
            const SizedBox(height: 10),
            Text(
              _fileHint!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: _rows.isEmpty ? Colors.red.shade700 : Colors.blueGrey.shade700,
              ),
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: _isPicking || _isUploading ? null : _pickCsv,
                icon: _isPicking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.file_open_outlined),
                label: Text(_selectedFileName == null ? 'Select CSV' : 'Replace CSV'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _rows.isEmpty || _isUploading
                    ? null
                    : () {
                        setState(() {
                          _rows = const [];
                          _selectedFileName = null;
                          _fileHint = 'Selection cleared.';
                          _lastSummary = null;
                        });
                      },
                icon: const Icon(Icons.refresh),
                label: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F9FC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE4EAF3)),
            ),
            child: const Text(
              'Expected columns: name, regId, rollNo\n\n'
              'Accepted headers: name/full name, regId/registration id, rollNo/roll number\n\n'
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _rows.isEmpty || _isUploading || _rows.every((row) => !row.isValid)
                  ? null
                  : _uploadStudents,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: _isUploading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Upload Valid Students'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(ThemeData theme, int validCount, int invalidCount) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            label: 'Rows loaded',
            value: '${_rows.length}',
            color: const Color(0xFF0F4C81),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Ready to upload',
            value: '$validCount',
            color: const Color(0xFF2E7D32),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Needs fixes',
            value: '$invalidCount',
            color: const Color(0xFFC62828),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewCard(ThemeData theme) {
    return Container(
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
            'CSV Preview',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Invalid rows are flagged below and will be skipped during upload.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.blueGrey.shade700,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: MaterialStatePropertyAll(
                  const Color(0xFFF1F5FB),
                ),
                columns: const [
                  DataColumn(label: Text('Line')),
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Reg ID')),
                  DataColumn(label: Text('Roll')),
                  DataColumn(label: Text('Status')),
                ],
                rows: _rows.map((row) {
                  final statusColor =
                      row.isValid ? const Color(0xFF2E7D32) : const Color(0xFFC62828);

                  return DataRow(
                    color: MaterialStatePropertyAll(
                      row.isValid ? Colors.white : const Color(0xFFFFF4F4),
                    ),
                    cells: [
                      DataCell(Text('${row.lineNumber}')),
                      DataCell(Text(row.name.isEmpty ? 'Missing' : row.name)),
                      DataCell(Text(row.regId.isEmpty ? 'Missing' : row.regId)),
                      DataCell(Text(row.rollNo?.toString() ?? 'Missing')),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: Text(
                            row.validationMessage ?? 'Ready',
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(ThemeData theme, BulkUploadResult summary) {
    return Container(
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
            'Upload Summary',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(summary.snackMessage),
          if (summary.errors.isNotEmpty) ...[
            const SizedBox(height: 14),
            ...summary.errors.take(6).map(
                  (error) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      error,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ),
            if (summary.errors.length > 6)
              Text(
                '${summary.errors.length - 6} more issues not shown.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.blueGrey.shade700,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ParsedStudentRow {
  const _ParsedStudentRow({
    required this.lineNumber,
    required this.name,
    required this.regId,
    required this.semester,
    required this.rollNo,
    required this.validationMessage,
  });

  final int lineNumber;
  final String name;
  final String regId;
  final int? semester;
  final int? rollNo;
  final String? validationMessage;

  String get email => '$regId@college.com';

  bool get isValid => validationMessage == null;

  factory _ParsedStudentRow.fromCsv({
    required int lineNumber,
    required List<dynamic> cells,
    required int nameIndex,
    required int regIdIndex,
    required int? rollIndex,
    required int Function(String regId) inferSemester,
  }) {
    String readCell(int? index) {
      if (index == null || index >= cells.length) {
        return '';
      }
      return cells[index].toString().trim();
    }

    final name = readCell(nameIndex);
    final regId = readCell(regIdIndex).toLowerCase();
    final rollText = readCell(rollIndex);

    if (name.isEmpty || regId.isEmpty) {
      return _ParsedStudentRow(
        lineNumber: lineNumber,
        name: name,
        regId: regId,
        semester: null,
        rollNo: null,
        validationMessage: 'Name and registration id are required.',
      );
    }

    final semester = inferSemester(regId);
    final rollNo = int.tryParse(rollText);

    String? validationMessage;

    if (semester == null || semester < 1 || semester > 6) {
      validationMessage = 'Semester must be between 1 and 6.';
    } else if (rollNo == null) {
      validationMessage = 'Roll number must be a valid number.';
    }

    return _ParsedStudentRow(
      lineNumber: lineNumber,
      name: name,
      regId: regId,
      semester: semester,
      rollNo: rollNo,
      validationMessage: validationMessage,
    );
  }
}

class BulkUploadResult {
  const BulkUploadResult({
    required this.totalRows,
    required this.successCount,
    required this.failureCount,
    required this.errors,
  });

  final int totalRows;
  final int successCount;
  final int failureCount;
  final List<String> errors;

  String get snackMessage =>
      'Uploaded $successCount of $totalRows students. Failed: $failureCount.';
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(label),
        ],
      ),
    );
  }
}
