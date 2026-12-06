# Supabase setup (Pimbi)

The Flutter app is configured to use the Pimbi Supabase project.

## First-time setup

1. Open the Supabase project dashboard.
2. Open **SQL Editor** and create a new query.
3. Copy the complete contents of [schema.sql](./schema.sql) into the editor.
4. Run the query once. It creates the profile, focus-session and settings tables, their Row Level Security policies, the account-creation trigger, and the private profile-photo bucket.
5. In **Authentication > Providers > Email**, keep Email enabled. If email confirmation is enabled, new users must confirm the message before logging in.
6. In **Authentication > URL Configuration**, configure the Site URL and allowed redirect URLs before testing password-reset links on a real device.

## Flutter

From the project root, run:

```powershell
flutter pub get
flutter run
```

The mobile app uses the project's publishable key. Never put a Supabase secret key or service-role key in the Flutter app.

## Data protection

All user-owned rows are protected by Row Level Security. Profile photos are stored in a private bucket and accessed through short-lived signed URLs. The SQL file can be re-run safely for this schema; it does not delete user data.
