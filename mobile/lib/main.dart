import 'package:material_ui/material_ui.dart';

import 'api/session.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await session.load();
  runApp(App(session: session));
}

class App extends StatelessWidget {
  const App({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KeepItSimple',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.isLoggedIn
            ? HomePage(key: ValueKey(session.user!.id), session: session)
            : LoginPage(session: session),
      ),
    );
  }
}
