import 'package:go_router/go_router.dart';
import 'providers.dart';
import 'shell.dart';
import '../features/public/landing_page.dart';
import '../features/public/verify_page.dart';
import '../features/auth/auth_pages.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/applications/applications_page.dart';
import '../features/applications/apply_page.dart';
import '../features/applications/detail_page.dart';
import '../features/compliance/compliance_page.dart';
import '../features/search/search_page.dart';
import '../features/staff/review_page.dart';
import '../features/staff/payments_page.dart';
import '../features/staff/reports_page.dart';
import '../features/staff/admin_page.dart';
import '../features/staff/audit_page.dart';
import '../features/account/account_pages.dart';
import '../features/gazette/gazette_page.dart';
import '../features/support/support_pages.dart';

const _publicPaths = ['/', '/login', '/register', '/forgot', '/explore', '/gazette', '/help'];

final appRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: StreamListenable(sb.auth.onAuthStateChange),
  redirect: (context, state) {
    final loggedIn = sb.auth.currentSession != null;
    final path = state.uri.path;
    final isPublic = _publicPaths.contains(path) || path.startsWith('/verify');
    if (!loggedIn && !isPublic) return '/login?next=${Uri.encodeComponent(state.uri.toString())}';
    if (loggedIn && (path == '/login' || path == '/register')) {
      return state.uri.queryParameters['next'] ?? '/dashboard';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (_, _) => const LandingPage()),
    GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
    GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
    GoRoute(path: '/forgot', builder: (_, _) => const ForgotPasswordPage()),
    GoRoute(path: '/explore', builder: (_, _) => const SearchPage(publicMode: true)),
    GoRoute(path: '/gazette', builder: (_, _) => const GazettePage(publicMode: true)),
    GoRoute(path: '/help', builder: (_, _) => const HelpCentrePage(publicMode: true)),
    GoRoute(path: '/verify/:id', builder: (_, s) => VerifyPage(id: s.pathParameters['id']!)),
    ShellRoute(
      builder: (_, _, child) => AppShell(child: child),
      routes: [
        GoRoute(path: '/dashboard', builder: (_, _) => const DashboardPage()),
        GoRoute(path: '/applications', builder: (_, _) => const ApplicationsPage()),
        GoRoute(path: '/applications/:id', builder: (_, s) => ApplicationDetailPage(id: s.pathParameters['id']!)),
        GoRoute(path: '/apply', builder: (_, s) => ApplyPage(type: s.uri.queryParameters['type'], draftId: s.uri.queryParameters['draft'])),
        GoRoute(path: '/compliance', builder: (_, _) => const CompliancePage()),
        GoRoute(path: '/search', builder: (_, _) => const SearchPage()),
        GoRoute(path: '/review', builder: (_, _) => const ReviewPage()),
        GoRoute(path: '/payments', builder: (_, _) => const PaymentsPage()),
        GoRoute(path: '/reports', builder: (_, _) => const ReportsPage()),
        GoRoute(path: '/admin', builder: (_, _) => const AdminPage()),
        GoRoute(path: '/audit', builder: (_, _) => const AuditPage()),
        GoRoute(path: '/notifications', builder: (_, _) => const NotificationsPage()),
        GoRoute(path: '/support', builder: (_, _) => const SupportPage()),
        GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),
      ],
    ),
  ],
);
