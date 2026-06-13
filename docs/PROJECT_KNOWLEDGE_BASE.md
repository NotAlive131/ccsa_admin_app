# CCSA Admin App Knowledge Base

This document is source material for an LLM or human writer preparing a project report about the CCSA Admin App. It summarizes what the application is, how it works, the main components, data flows, data model, dependencies, and notable implementation details.

## 1. Project Identity

- Project name: `ccsa_admin_app`
- Description from `pubspec.yaml`: "The admin app for CCSA, Dibrugarh University"
- Application type: Flutter administrative mobile/web/desktop app
- Primary audience: CCSA administrators who manage academic users and academic data
- Main purpose: Provide a Firebase-backed admin dashboard for managing teachers, students, subjects, groups, and weekly timetables
- Current app title: `Admin App`
- Main entry point: `lib/main.dart`

The app is built with Flutter and uses Firebase as the backend. It authenticates administrators with Firebase Authentication, verifies admin authorization through Firestore user profile data, and then exposes a dashboard for administrative workflows.

## 2. Technology Stack

### Framework and Language

- Flutter
- Dart SDK constraint: `^3.11.1`
- Material Design 3 enabled through `ThemeData(useMaterial3: true)`
- Color scheme seed: `Colors.indigo`

### Backend and Services

- Firebase Core: app initialization
- Firebase Authentication: login, account creation, account deletion
- Cloud Firestore: user, subject, group, and timetable data storage
- Cloudinary: teacher profile image upload through an unsigned upload preset

### File and Data Utilities

- `file_picker`: CSV file selection for bulk student upload
- `csv`: CSV parsing
- `image_picker`: teacher profile photo selection
- `http`: multipart upload to Cloudinary

### Platforms Present in the Repository

The repository contains standard Flutter platform folders:

- `android`
- `ios`
- `web`
- `windows`
- `macos`
- `linux`

Firebase is configured for Android, iOS, macOS, web, and Windows in `lib/firebase_options.dart`. Linux is not configured and throws an unsupported platform error.

## 3. High-Level Architecture

The app follows a simple screen-and-service structure:

- `lib/main.dart` initializes Firebase and starts the Flutter app.
- `lib/firebase_options.dart` contains generated Firebase configuration.
- `lib/services/` contains reusable authentication and account deletion services.
- `lib/screens/` contains all user-facing admin screens.

There is no separate state management framework such as Provider, Riverpod, Bloc, or Redux. State is handled locally with `StatefulWidget`, `setState`, `StreamBuilder`, and direct Firebase calls inside screens.

### Runtime Flow

1. Flutter starts in `main()`.
2. Firebase is initialized with `DefaultFirebaseOptions.currentPlatform`.
3. `MyApp` renders a `MaterialApp`.
4. The home screen is `AdminAuthGate`.
5. `AdminAuthGate` listens to Firebase Auth state.
6. If no user is signed in, the app shows `AdminLoginScreen`.
7. If a user is signed in, the app reads `users/{uid}` from Firestore.
8. Only profiles where `role == "admin"` can access `DashboardScreen`.
9. The dashboard links to student, teacher, subject, and timetable management screens.

## 4. Authentication and Authorization

### Firebase Authentication

The app uses Firebase email/password authentication. Admins sign in from `AdminLoginScreen` through `AdminAuthService.signIn()`.

### Admin Gate

Authorization is implemented in `AdminAuthGate`:

- It listens to `FirebaseAuth.instance.authStateChanges()`.
- For signed-in users, it listens to Firestore document `users/{uid}`.
- The profile must exist and have `role: "admin"`.
- Non-admin signed-in users see an "Admin access required" screen and can sign out.
- Firestore read errors show an access problem screen.

### AdminAuthService

File: `lib/services/admin_auth_service.dart`

Responsibilities:

- Exposes `authStateChanges()`.
- Reads the signed-in user's Firestore profile from `users/{uid}`.
- Performs admin sign-in with email and password.
- Signs out the current user.
- Checks if profile data represents an admin account using `data['role'] == 'admin'`.

## 5. Temporary Firebase Apps for User Creation and Deletion

The app creates and deletes other Firebase Auth users from the client. To avoid replacing the currently signed-in admin session, it initializes temporary Firebase app instances when creating or deleting student/teacher accounts.

### Why Temporary Apps Are Used

Calling `createUserWithEmailAndPassword` on the default Firebase Auth instance signs in the newly created user and would disrupt the admin session. The app avoids this by:

- Creating a temporary Firebase app with a unique name.
- Getting `FirebaseAuth.instanceFor(app: tempApp)`.
- Creating or signing in the target user through that temporary auth instance.
- Deleting the temporary app after the operation.

This pattern appears in:

- `AddStudentScreen`
- `BulkUploadScreen`
- `AddTeacherScreen`
- `UserAccountDeletionService`

### Deletion Service

File: `lib/services/user_account_deletion_service.dart`

`UserAccountDeletionService.deleteUserAccount()`:

1. Creates a temporary Firebase app.
2. Signs in to the target account using the stored email and password.
3. Deletes the Firebase Auth user.
4. Deletes the matching Firestore `users/{uid}` document.
5. Deletes the temporary Firebase app in `finally`.

Important implementation assumption:

- For students, the registration ID is used as the initial password.
- For teachers, the teacher ID is used as the initial password.
- Automatic account deletion only works if those credentials still match the user's current password.

If credentials no longer match, the service throws a human-readable error saying the saved login credentials no longer match this user.

## 6. Main Screens and Components

### 6.1 Main App

File: `lib/main.dart`

Responsibilities:

- Ensures Flutter bindings are initialized.
- Initializes Firebase.
- Runs `MyApp`.
- Defines global Material theme.
- Sets `AdminAuthGate` as the home route.

### 6.2 AdminAuthGate

File: `lib/screens/admin_auth_gate.dart`

Purpose:

- Controls access to the rest of the app.
- Shows login, loading, access problem, or dashboard depending on authentication and admin profile state.

Key UI states:

- Loading screen while auth/profile is loading.
- Admin login when no user is authenticated.
- Access problem screen for Firestore errors or non-admin accounts.
- Dashboard for authenticated admin accounts.

### 6.3 AdminLoginScreen

File: `lib/screens/admin_login_screen.dart`

Purpose:

- Provides email/password login for administrators.

Important behavior:

- Requires both email and password.
- Trims email and password fields before login.
- Shows Firebase-specific messages for invalid credentials, invalid email, and network failure.
- Lets the user show/hide password.
- Uses a loading state while login is in progress.

### 6.4 DashboardScreen

File: `lib/screens/dashboard_screen.dart`

Purpose:

- Central navigation hub for admin workflows.

Dashboard actions:

- Add Teacher
- Add Student
- Timetable
- Subjects
- View Teachers
- View Students
- Sign out

Navigation is implemented with `Navigator.push` and `MaterialPageRoute`.

### 6.5 AddStudentScreen

File: `lib/screens/add_student_screen.dart`

Purpose:

- Creates an individual student Firebase Auth account and matching Firestore user profile.

Input fields:

- Full name
- Registration ID
- Roll number

Generated values:

- Email: `{regId}@college.com`
- Password: `regId`
- Role: `student`
- Department: `CCSA`
- Profile picture: empty string
- `mustChangePassword`: `true`

Semester inference:

- The screen tries to infer the semester from the first two characters of the registration ID.
- It treats the first two characters as a year suffix.
- It calculates the approximate number of months since January of the inferred admission year.
- Semester is computed from six-month blocks and clamped from 1 to 6.
- A preview of the detected semester appears when the registration ID has at least two characters.

Firestore write:

The new student is stored at `users/{newUserUid}` with fields:

- `name`
- `regId`
- `email`
- `role: "student"`
- `semesterId: "semN"`
- `rollNo`
- `department: "CCSA"`
- `profilePic: ""`
- `mustChangePassword: true`
- `createdAt`

Bulk upload entry:

- The floating action button opens `BulkUploadScreen`.
- On return, it shows upload success/failure counts.

### 6.6 BulkUploadScreen

File: `lib/screens/bulk_upload_screen.dart`

Purpose:

- Imports multiple students from a CSV file.
- Previews parsed rows.
- Validates rows before uploading.
- Creates Firebase Auth accounts and Firestore user profiles for valid rows.

Expected CSV columns:

- `name`
- `regId`
- `rollNo`

Accepted header aliases:

- Name: `name`, `student name`, `full name`
- Registration ID: `regid`, `reg id`, `registration id`, `registration`, `id`
- Roll number: `rollno`, `roll no`, `roll`, `roll number`

CSV behavior:

- Supports CSV files selected through `file_picker`.
- Uses UTF-8 decoding with malformed character allowance.
- Removes a UTF-8 BOM if present.
- Uses `CsvToListConverter` with `shouldParseNumbers: false`.
- If a header row is present, it maps columns by aliases.
- If no header row is present, it assumes columns are in this order: name, regId, rollNo.

Validation:

- Name and registration ID are required.
- Roll number must parse as an integer.
- Inferred semester must be from 1 to 6.
- Invalid rows are shown in the preview and skipped during upload.

Student creation:

- Each valid row creates a Firebase Auth user with email `{regId}@college.com`.
- Password is the registration ID.
- Firestore user profile matches the individual student creation schema.

Bulk upload result:

`BulkUploadResult` contains:

- `totalRows`
- `successCount`
- `failureCount`
- `errors`

The screen displays a summary card after upload and returns the result to `AddStudentScreen` if all uploaded rows succeed.

Important detail:

- The semester inference logic in `BulkUploadScreen` is slightly different from `AddStudentScreen`. Bulk upload computes semester as `(currentYearSuffix - regYearSuffix) * 2`, then clamps it from 1 to 6. The single-student form uses month-based calculation.

### 6.7 AddTeacherScreen

File: `lib/screens/add_teacher_screen.dart`

Purpose:

- Creates a teacher Firebase Auth account and matching Firestore user profile.
- Optionally uploads a teacher profile picture to Cloudinary.

Input fields:

- Teacher name
- Teacher ID
- Academic email
- Optional profile picture

Generated values:

- Password: teacher ID
- Role: `teacher`
- Department: `CCSA`
- Semester: `0`

Image behavior:

- Uses `image_picker` to select an image from gallery.
- Uploads the image to Cloudinary endpoint `https://api.cloudinary.com/v1_1/ddbjtq6aj/image/upload`.
- Uses upload preset `ccsa_app`.
- Stores returned `secure_url` in Firestore as `profilePic`.
- If upload fails or no image is selected, `profilePic` can be `null`.

Firestore write:

The teacher is stored at `users/{newUserUid}` with fields:

- `name`
- `regId`
- `email`
- `role: "teacher"`
- `department: "CCSA"`
- `semester: 0`
- `profilePic`
- `createdAt`

### 6.8 TeacherListScreen

File: `lib/screens/teacher_list_screen.dart`

Purpose:

- Lists teacher profiles from Firestore.
- Shows summary metrics.
- Allows deletion of teacher accounts.

Firestore query:

- Collection: `users`
- Filter: `role == "teacher"`

List behavior:

- Sorts teachers by lowercase name in memory.
- Shows teacher name, ID, department, email, and avatar.
- Avatar uses `profilePic` as a network image when available, otherwise first initial.
- Shows counts for total teachers and teachers with saved academic email.

Deletion:

- Confirmed through an alert dialog.
- Calls `UserAccountDeletionService.deleteUserAccount()`.
- Uses teacher Firestore document ID as UID, saved email, and `regId` as password.

### 6.9 StudentListScreen

File: `lib/screens/student_list_screen.dart`

Purpose:

- Lists student profiles.
- Provides search, semester filtering, editing, and deletion.

Firestore query:

- Collection: `users`
- Filter: `role == "student"`

Student grouping and sorting:

- Students are grouped into semesters 1 through 6 by parsing `semesterId`.
- The parser extracts digits from values like `sem1`.
- Invalid or missing semester values default to semester 1.
- Semester values are clamped from 1 to 6.
- Within each semester, students are sorted by numeric roll number, then by lowercase name.

Search/filter behavior:

- Search checks lowercase name and registration ID.
- Semester filter uses choice chips for all semesters or a specific semester.

Editing behavior:

- Admin can edit:
  - Name
  - Registration ID
  - Roll number
  - Semester
- Update writes to the same `users/{studentId}` document.
- Email is regenerated as `{regId}@college.com`.
- `semesterId` is written as `semN`.
- `rollNo` is stored as an integer if parseable, otherwise as trimmed text.

Deletion:

- Confirmed through an alert dialog.
- Calls `UserAccountDeletionService.deleteUserAccount()`.
- Uses saved email and `regId` as the password.

### 6.10 SubjectScreen

File: `lib/screens/subject_screen.dart`

Purpose:

- Creates, lists, edits, and deletes academic subjects.
- Assigns subjects to semesters and one or more teachers.
- Creates and maintains matching chat/group records in Firestore.

Teacher loading:

- On initialization, fetches all users where `role == "teacher"`.
- Teacher selection uses a dialog with checkboxes.

Create subject workflow:

1. Admin enters subject name.
2. Admin selects a semester from `sem1` to `sem6`.
3. Admin selects one or more teachers.
4. App fetches teacher documents to derive teacher names.
5. App creates a document in `subjects`.
6. App creates a matching document in `groups`.

Subject document fields:

- `name`
- `semesterId`
- `teacherIds`
- `teacherNames`
- `createdAt`

Group document fields:

- `subjectId`
- `subjectName`
- `semesterId`
- `teacherIds`
- `teacherNames`
- `createdAt`
- `lastMessage: ""`
- `lastMessageTime`

Edit behavior:

- Allows editing subject name, semester, and selected teachers.
- Updates the subject document.
- Finds all groups where `subjectId` matches and updates:
  - `subjectName`
  - `semesterId`
  - `teacherIds`
  - `teacherNames`

Delete behavior:

- Deletes the subject document.
- Finds and deletes matching group documents where `subjectId` equals the deleted subject ID.

Subject listing:

- Reads `subjects` ordered by `createdAt` descending.
- Shows subject name, semester, and teacher names.
- Provides edit/delete actions through both popup menu and buttons.

### 6.11 AdminWeeklyTimetable

File: `lib/screens/admin_timetable_screen.dart`

Purpose:

- Lets admins build and save weekly timetable slots by semester and weekday.

Scope:

- Semesters: `sem1` through `sem6`
- Weekdays: Monday through Friday
- Slot types:
  - `NA`
  - `SUBJECT`
  - `LUNCH`

Data loading:

- `fetchSubjects()` loads subjects for the selected semester from `subjects`.
- `loadDay()` loads timetable slots for the selected semester and day from:
  - `timetables/{semesterId}/slots`
- It filters by `day` and orders by `index`.

Slot structure in memory:

- `type`
- `subjectId`
- `subjectName`
- `teacherId`
- `teacherName`
- `startHour`
- `startMinute`
- `endHour`
- `endMinute`
- `teachers`, derived from the selected subject

Slot editing:

- Admin can add a slot.
- Admin can remove a slot.
- Admin selects slot type.
- For subject slots, admin selects a subject and then a teacher assigned to that subject.
- Admin selects start and end times using `showTimePicker`.

Save behavior:

1. Gets the document `timetables/{selectedSemester}`.
2. Deletes existing slot documents for the selected day.
3. Writes each current slot as `slots/day{selectedDay}_slot{i}`.

Saved slot fields:

- `day`
- `index`
- `type`
- `subjectId`
- `subjectName`
- `teacherId`
- `teacherName`
- `startHour`
- `startMinute`
- `endHour`
- `endMinute`

There is no validation that start/end times are present, ordered correctly, or non-overlapping.

## 7. Firestore Data Model

### Collection: `users`

Used for admins, students, and teachers. The document ID is the Firebase Auth UID.

Common fields:

- `name`
- `regId`
- `email`
- `role`
- `department`
- `profilePic`
- `createdAt`

Admin profile fields:

- Must include `role: "admin"` for access to the admin dashboard.
- Other admin fields are not created by this app and must already exist.

Student fields:

- `name`: student full name
- `regId`: registration ID, lowercased in student creation/editing
- `email`: generated as `{regId}@college.com`
- `role: "student"`
- `semesterId`: `sem1` through `sem6`
- `rollNo`: usually integer
- `department: "CCSA"`
- `profilePic: ""`
- `mustChangePassword: true`
- `createdAt`: Firestore timestamp

Teacher fields:

- `name`
- `regId`: teacher ID
- `email`: academic email entered by admin
- `role: "teacher"`
- `department: "CCSA"`
- `semester: 0`
- `profilePic`: Cloudinary URL or null/empty
- `createdAt`: Firestore timestamp

### Collection: `subjects`

Represents academic subjects.

Fields:

- `name`: subject name
- `semesterId`: `sem1` through `sem6`
- `teacherIds`: list of user document IDs for assigned teachers
- `teacherNames`: list of teacher display names aligned by index with `teacherIds`
- `createdAt`: Firestore timestamp

### Collection: `groups`

Represents a group associated with a subject. The app creates one group when a subject is created.

Fields:

- `subjectId`: ID of the linked subject document
- `subjectName`
- `semesterId`
- `teacherIds`
- `teacherNames`
- `createdAt`
- `lastMessage`
- `lastMessageTime`

Relationship behavior:

- Subject creation creates a matching group.
- Subject update synchronizes matching group metadata.
- Subject deletion deletes matching groups.

### Collection: `timetables`

Top-level documents are semester IDs such as `sem1`, `sem2`, etc.

Subcollection:

- `timetables/{semesterId}/slots`

Slot document IDs:

- `day{selectedDay}_slot{i}`
- Example: `day1_slot0`

Slot fields:

- `day`: integer from 1 to 5
- `index`: slot order for that day
- `type`: `NA`, `SUBJECT`, or `LUNCH`
- `subjectId`
- `subjectName`
- `teacherId`
- `teacherName`
- `startHour`
- `startMinute`
- `endHour`
- `endMinute`

## 8. Important User Workflows

### Admin Login Workflow

1. Admin opens app.
2. App initializes Firebase.
3. `AdminAuthGate` checks auth state.
4. If signed out, admin enters email/password.
5. Firebase Auth signs the admin in.
6. App reads `users/{uid}`.
7. If `role == "admin"`, dashboard appears.

### Add Single Student Workflow

1. Admin opens Add Student.
2. Admin enters name, registration ID, and roll number.
3. App infers semester from registration ID.
4. App creates a temporary Firebase app.
5. App creates a Firebase Auth user with email `{regId}@college.com` and password `regId`.
6. App writes a Firestore user document with role `student`.
7. App deletes the temporary Firebase app.
8. Admin returns to dashboard with a success message.

### Bulk Upload Students Workflow

1. Admin opens Add Student.
2. Admin taps Bulk Upload.
3. Admin selects a CSV file.
4. App parses and previews rows.
5. Invalid rows are shown and skipped.
6. App creates accounts and profiles for valid rows.
7. App shows an upload summary.
8. If all rows succeed, screen returns to Add Student with result counts.

### Add Teacher Workflow

1. Admin opens Add Teacher.
2. Admin optionally selects a profile image.
3. Admin enters teacher name, teacher ID, and academic email.
4. App uploads image to Cloudinary if selected.
5. App creates a Firebase Auth user with password set to teacher ID.
6. App writes a Firestore user document with role `teacher`.
7. App returns with success message.

### Create Subject Workflow

1. Admin opens Subjects.
2. App loads all teacher profiles.
3. Admin enters subject name.
4. Admin selects semester.
5. Admin selects one or more teachers.
6. App creates subject document.
7. App creates matching group document.

### Build Timetable Workflow

1. Admin opens Timetable.
2. Admin selects semester and weekday.
3. App loads subjects for that semester and existing day slots.
4. Admin adds slots.
5. Admin chooses slot type.
6. For subject slots, admin selects subject and teacher.
7. Admin sets start/end times.
8. Admin saves the day.
9. App replaces old slot documents for that selected semester/day with the current slots.

## 9. Navigation Map

```text
main.dart
  -> MyApp
    -> AdminAuthGate
      -> AdminLoginScreen
      -> DashboardScreen
        -> AddTeacherScreen
        -> AddStudentScreen
          -> BulkUploadScreen
        -> AdminWeeklyTimetable
        -> SubjectScreen
        -> TeacherListScreen
        -> StudentListScreen
```

## 10. Source File Reference

### Core

- `lib/main.dart`: App startup, Firebase initialization, Material app setup.
- `lib/firebase_options.dart`: Generated Firebase project configuration for supported platforms.

### Services

- `lib/services/admin_auth_service.dart`: Admin login, logout, auth stream, admin role check.
- `lib/services/user_account_deletion_service.dart`: Deletes Auth accounts and Firestore user documents using temporary Firebase app sessions.

### Screens

- `lib/screens/admin_auth_gate.dart`: Auth and authorization gate.
- `lib/screens/admin_login_screen.dart`: Admin sign-in form.
- `lib/screens/dashboard_screen.dart`: Admin navigation dashboard.
- `lib/screens/add_student_screen.dart`: Single student account creation.
- `lib/screens/bulk_upload_screen.dart`: CSV import for student accounts.
- `lib/screens/add_teacher_screen.dart`: Teacher account creation and optional profile image upload.
- `lib/screens/teacher_list_screen.dart`: Teacher list and deletion.
- `lib/screens/student_list_screen.dart`: Student list, search, filtering, editing, and deletion.
- `lib/screens/subject_screen.dart`: Subject and linked group management.
- `lib/screens/admin_timetable_screen.dart`: Weekly timetable builder.

### Tests

- `test/widget_test.dart`: Default Flutter counter test remains in the project. It does not match the current app behavior because the app no longer has the default counter UI.

## 11. UI and Design Characteristics

The app uses a clean Material 3 administrative interface:

- Light gray-blue page background: commonly `Color(0xFFF4F7FB)`
- White rounded panels/cards with soft shadows
- `FilledButton`, `OutlinedButton`, `ChoiceChip`, `DropdownButtonFormField`, `DataTable`, and `SnackBar`
- Icons from Flutter Material Icons
- Dashboard grid cards for primary actions
- List cards for records
- Modal bottom sheet for student actions
- Alert dialogs for editing, selection, and destructive confirmation

The UI is functional and management-focused rather than marketing-oriented. It emphasizes forms, lists, filters, and operational controls.

## 12. Error Handling and Feedback

The app uses:

- `SnackBar` for validation errors, Firebase errors, upload summaries, update success, and deletion success.
- Loading booleans to disable buttons and show progress indicators during network operations.
- `try/catch/finally` around Firebase operations.
- `mounted` checks before updating UI after asynchronous operations.

Examples:

- Admin login maps common Firebase Auth errors to friendly messages.
- Account deletion maps credential mismatch and network errors to readable messages.
- Bulk upload collects per-line errors and shows the first few in the summary card.

## 13. Security and Operational Assumptions

Important assumptions for a report:

- The admin app relies on Firebase Auth plus Firestore `role == "admin"` checks for in-app access.
- Real security must also be enforced with Firebase Security Rules. Client-side role checks alone are not sufficient.
- Admin accounts are not created inside this app; they must already exist in Firebase Auth and Firestore.
- Student passwords are initially their registration IDs.
- Teacher passwords are initially their teacher IDs.
- `mustChangePassword: true` is set for students, but this admin app does not implement the password change flow. That likely belongs to another user-facing app.
- Account deletion depends on the target user's saved email and initial password still being valid.
- Cloudinary upload uses a visible client-side unsigned upload preset. Cloudinary preset restrictions should be configured carefully.
- Firebase API keys in client apps are not secret by themselves, but backend rules must restrict unauthorized reads/writes.

## 14. Current Limitations and Improvement Opportunities

### Testing

- The existing widget test is still the default Flutter counter test and is obsolete.
- No tests currently cover Firebase auth flow, CSV parsing, semester inference, Firestore writes, subject/group synchronization, or timetable saving.

### Data Consistency

- Single student creation and bulk upload use different semester inference formulas.
- Editing a student's registration ID updates Firestore email but does not update the Firebase Auth email.
- Student deletion uses the current Firestore email and registration ID as password; this can fail if either changed or if the student changed password.
- Teacher deletion has the same password assumption using `regId`.
- Teacher `profilePic` may be stored as null if no image is selected or upload fails, while list screens treat empty string as the usual missing value.

### Validation

- Timetable slots can be saved with missing start/end times.
- Timetable slots do not validate time ordering or overlapping slots.
- Subject editing does not explicitly prevent an empty subject name or no teachers.
- Add teacher does not validate email format before Firebase Auth handles it.
- Add student registration ID parsing assumes the first two characters are numeric.

### Architecture

- Firebase access is embedded directly inside UI screens.
- There are no repository/data-access layers.
- There is no centralized model layer for users, subjects, groups, or timetable slots.
- State is local to each screen, which is simple but can become harder to maintain as the app grows.

### Admin Operations

- Creating/deleting Firebase Auth users from a client app is fragile compared with using a trusted backend or Firebase Admin SDK.
- A server-side admin API could create and delete accounts more safely and avoid relying on target users' passwords.

## 15. Suggested Report Structure

A report-generating LLM can use this outline:

1. Introduction
   - Project name, purpose, institution context, target users.
2. Technology Stack
   - Flutter, Firebase, Cloud Firestore, Firebase Auth, Cloudinary, CSV tools.
3. System Architecture
   - Entry point, auth gate, dashboard, screens, services, Firebase backend.
4. Authentication and Authorization
   - Admin login, Firestore role verification, sign-out behavior.
5. Functional Modules
   - Student management
   - Teacher management
   - Subject and group management
   - Timetable management
   - Bulk upload
6. Database Design
   - Firestore collections and schemas.
7. Key Workflows
   - Login, add student, bulk upload, add teacher, create subject, save timetable.
8. UI/UX Design
   - Material 3, forms, cards, filters, dialogs, feedback.
9. Error Handling
   - SnackBars, loading states, Firebase error handling.
10. Security Considerations
   - Firebase rules, role checking, password assumptions, Cloudinary preset.
11. Limitations
   - Testing, validation, data consistency, client-side admin operations.
12. Future Enhancements
   - Replace client account management with backend admin functions, improve tests, standardize data models, strengthen validation.

## 16. Concise Project Summary

The CCSA Admin App is a Flutter-based administrative application for CCSA, Dibrugarh University. It uses Firebase Authentication for login and Cloud Firestore for data storage. Access is restricted to signed-in users whose Firestore profile has `role: "admin"`. After login, administrators can create and manage student accounts, teacher accounts, subjects, subject-linked groups, and weekly timetable slots. Student accounts can be added individually or imported in bulk from CSV files. Teacher accounts can include profile images uploaded to Cloudinary. Subjects are assigned to semesters and teachers, and each subject automatically creates a corresponding group record. Timetables are built per semester and weekday using ordered slot documents. The codebase is organized into Flutter screens and a small services layer, with direct Firebase calls in the UI layer.
