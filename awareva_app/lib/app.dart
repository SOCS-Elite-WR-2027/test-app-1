import 'package:material_ui/material_ui.dart';

import 'data/sample_questions.dart';
import 'data/sample_topics.dart';
import 'models/topic.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'screens/quick_reference_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/register_screen.dart';
import 'screens/reminder_detail_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/topic_detail_screen.dart';
import 'screens/topic_list_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/auth_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

/// Root widget that owns [AppState], initializes app services safely behind a
/// branded [SplashScreen], and wires screen navigation.
///
/// Flow: Splash -> Welcome -> Topic List -> Topic Detail -> Quiz / Quick
/// Reference -> back.
class AwarevaApp extends StatefulWidget {
  const AwarevaApp({
    super.key,
    this.appState,
    this.authService,
    this.showSplash,
    this.useAuthGate,
    this.minSplashDuration = const Duration(milliseconds: 500),
    this.onInitialize,
  });

  /// Optional state instance, useful for tests. When omitted the app creates
  /// and loads its own.
  final AppState? appState;

  /// Optional auth service, useful for tests.
  final AuthService? authService;

  /// Whether to show the branded splash screen on startup. Defaults to `true`
  /// when [appState] is omitted and `false` when an injected [appState] is
  /// provided.
  final bool? showSplash;

  /// Whether launch routes to the dashboard (signed in) or login (signed out).
  /// Defaults to `true` when [appState] is omitted or [authService] is
  /// provided.
  final bool? useAuthGate;

  /// Minimum time the branded splash remains visible during cold start.
  final Duration minSplashDuration;

  /// Optional initialization hook, useful for testing startup failures/retries.
  final Future<void> Function(AppState state)? onInitialize;

  @override
  State<AwarevaApp> createState() => _AwarevaAppState();
}

class _AwarevaAppState extends State<AwarevaApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  late final AppState _appState;
  late final AuthService _authService;
  late final bool _ownsAppState;
  late final bool _useSplash;
  late final bool _useAuthGate;

  bool _initialized = false;
  String? _startupError;
  AuthUser? _currentUser;

  @override
  void initState() {
    super.initState();
    _ownsAppState = widget.appState == null;
    _appState = widget.appState ?? AppState();
    _authService = widget.authService ?? AppAuthService();
    _currentUser = _authService.currentUser;
    _useSplash = widget.showSplash ?? _ownsAppState;
    _useAuthGate =
        widget.useAuthGate ?? (_ownsAppState || widget.authService != null);

    _appState.addListener(_handleAppStateChanged);
    if (_useSplash) {
      _initialize();
    } else {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openPendingNotificationIfReady();
      });
    }
  }

  void _handleAppStateChanged() {
    _openPendingNotificationIfReady();
  }

  void _openPendingNotificationIfReady() {
    if (!mounted || !_initialized) {
      return;
    }
    if (_useAuthGate && _currentUser == null) {
      return;
    }
    final reminderId = _appState.consumePendingNotificationReminderId();
    if (reminderId == null || reminderId.isEmpty) {
      return;
    }
    _push(
      ReminderDetailScreen(
        reminderId: reminderId,
        appState: _appState,
      ),
    );
  }

  Future<void> _initialize() async {
    setState(() {
      _initialized = false;
      _startupError = null;
    });

    try {
      await Future.wait<void>([
        if (widget.minSplashDuration > Duration.zero)
          Future<void>.delayed(widget.minSplashDuration),
        if (widget.onInitialize != null)
          widget.onInitialize!(_appState)
        else ...[
          _appState.load(),
          _authService.initialize(),
        ],
      ]);

      if (!mounted) {
        return;
      }

      if (_appState.loadError != null) {
        setState(() {
          _startupError = _appState.loadError;
        });
        return;
      }

      setState(() {
        _currentUser = _authService.currentUser;
        _initialized = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openPendingNotificationIfReady();
      });
    } catch (error) {
      debugPrint('AwarevaApp: startup failed: $error');
      if (!mounted) {
        return;
      }
      setState(() {
        _startupError = 'Unable to start Awareva right now. Please try again.';
      });
    }
  }

  @override
  void dispose() {
    _appState.removeListener(_handleAppStateChanged);
    if (_ownsAppState) {
      _appState.dispose();
    }
    super.dispose();
  }

  Future<void> _push(Widget page) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) {
      return Future.value();
    }
    return navigator.push<void>(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _openTopicList() {
    _push(
      TopicListScreen(
        topics: sampleTopics,
        appState: _appState,
        onTopicTap: _openTopicDetail,
      ),
    );
  }

  void _openTopicDetail(Topic topic) {
    _push(
      TopicDetailScreen(
        topic: topic,
        appState: _appState,
        onStartQuiz: () => _openQuiz(topic),
        onQuickReference: () => _openQuickReference(topic),
      ),
    );
  }

  void _openQuiz(Topic topic) {
    final questions = sampleQuestions
        .where((q) => q.topicId == topic.id)
        .toList(growable: false);
    if (questions.isEmpty) {
      return; // Button is disabled in this case; guard anyway.
    }
    _push(
      QuizScreen(
        topic: topic,
        appState: _appState,
        questions: questions,
      ),
    );
  }

  void _openQuickReference(Topic topic) {
    _push(QuickReferenceScreen(topic: topic));
  }

  void _openLogin() {
    _push(
      LoginScreen(
        authService: _authService,
        onSuccess: (user) {
          setState(() => _currentUser = user);
          _navigatorKey.currentState?.popUntil((route) => route.isFirst);
        },
        onCreateAccount: _openRegister,
        onForgotPassword: _openForgotPassword,
      ),
    );
  }

  void _openForgotPassword([String initialEmail = '']) {
    _push(
      ForgotPasswordScreen(
        authService: _authService,
        initialEmail: initialEmail,
        onBackToLogin: () => _navigatorKey.currentState?.pop(),
      ),
    );
  }

  void _openRegister() {
    _push(
      RegisterScreen(
        authService: _authService,
        onSuccess: (user) {
          setState(() => _currentUser = user);
          _navigatorKey.currentState?.popUntil((route) => route.isFirst);
        },
        onSignIn: () => _navigatorKey.currentState?.pop(),
      ),
    );
  }

  Future<void> _signOut() async {
    await _authService.signOut();
    if (!mounted) {
      return;
    }
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() => _currentUser = null);
  }

  Widget _buildHome() {
    if (!_initialized) {
      return SplashScreen(
        key: const ValueKey('splash-screen'),
        errorMessage: _startupError,
        onRetry: _startupError == null ? null : _initialize,
      );
    }

    if (!_useAuthGate) {
      return WelcomeScreen(
        key: const ValueKey('welcome-screen'),
        onExplore: _openTopicList,
        onSignIn: _openLogin,
        onSignOut: _signOut,
        currentUser: _currentUser,
      );
    }

    if (_currentUser != null) {
      return MainShellScreen(
        key: const ValueKey('main-shell-screen'),
        appState: _appState,
        user: _currentUser,
        authService: _authService,
        onUserUpdated: (updated) => setState(() => _currentUser = updated),
        onExploreTopics: _openTopicList,
        onLogout: _signOut,
      );
    }

    return LoginScreen(
      key: const ValueKey('login-screen'),
      authService: _authService,
      onSuccess: (user) {
        setState(() => _currentUser = user);
      },
      onCreateAccount: _openRegister,
      onForgotPassword: _openForgotPassword,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) => MaterialApp(
        title: 'Awareva',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigatorKey,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: _appState.settings.themeMode,
        home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _buildHome(),
        ),
      ),
    );
  }
}
