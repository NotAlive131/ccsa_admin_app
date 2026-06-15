import 'package:flutter/material.dart';
import '../services/admin_auth_service.dart';
import 'add_teacher_screen.dart';
import 'add_student_screen.dart';
import 'subject_screen.dart';
import 'teacher_list_screen.dart';
import 'student_list_screen.dart';
import 'admin_timetable_screen.dart';
import 'create_notes_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Admin Dashboard"),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: "Sign out",
            icon: const Icon(Icons.logout),
            onPressed: AdminAuthService.signOut,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 10),

          // Header
          const Text(
            "Manage System",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            "Add and manage students, teachers, and subjects",
            style: TextStyle(color: Colors.grey[600]),
          ),

          const SizedBox(height: 20),

          // Main Grid
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.2,
            ),
            children: [
              _dashboardCard(
                context,
                title: "Add Teacher",
                icon: Icons.person_add,
                color: Colors.blue,
                screen: const AddTeacherScreen(),
              ),
              _dashboardCard(
                context,
                title: "Add Student",
                icon: Icons.school,
                color: Colors.green,
                screen: const AddStudentScreen(),
              ),
              _dashboardCard(
                context,
                title: "Timetable",
                icon: Icons.schedule,
                color: Colors.orange,
                screen: const AdminWeeklyTimetable(),
              ),
              _dashboardCard(
                context,
                title: "Subjects",
                icon: Icons.book,
                color: Colors.purple,
                screen: const SubjectScreen(),
              ),
              _dashboardCard(
                context,
                title: "Study Materials",
                icon: Icons.upload_file,
                color: Colors.teal,
                screen: const CreateNotesScreen(),
              ),
            ],
          ),

          const SizedBox(height: 30),

          const Text(
            "View Records",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          // List section
          _listTileCard(
            context,
            title: "Teachers",
            subtitle: "View and manage teachers",
            icon: Icons.people,
            screen: const TeacherListScreen(),
          ),
          const SizedBox(height: 10),
          _listTileCard(
            context,
            title: "Students",
            subtitle: "View and manage students",
            icon: Icons.groups,
            screen: const StudentListScreen(),
          ),
        ],
      ),
    );
  }

  // Grid Cards
  Widget _dashboardCard(
      BuildContext context, {
        required String title,
        required IconData icon,
        required Color color,
        required Widget screen,
      }) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => screen),
        );
      },
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: color.withOpacity(0.1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                backgroundColor: color.withOpacity(0.2),
                radius: 28,
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // List Cards
  Widget _listTileCard(
      BuildContext context, {
        required String title,
        required String subtitle,
        required IconData icon,
        required Widget screen,
      }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: CircleAvatar(
          child: Icon(icon),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => screen),
          );
        },
      ),
    );
  }
}
