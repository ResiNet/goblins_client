import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

import 'game/game_controller.dart';
import 'session/session_store.dart';
import 'transport/socketio_transport.dart';
import 'ui/home_page.dart';
import 'ui/room_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GoblinsApp());
}

class GoblinsApp extends StatefulWidget {
  const GoblinsApp({super.key});
  @override
  State<GoblinsApp> createState() => _GoblinsAppState();
}

class _GoblinsAppState extends State<GoblinsApp> with WidgetsBindingObserver {
  late final GameController controller = GameController(
    transport: SocketIoTransport(),
    store: SecureSessionStore(),
  );
  StreamSubscription<List<ConnectivityResult>>? _net;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller.init();
    // Al volver la red, reconecta sin esperar al siguiente reintento.
    _net = Connectivity().onConnectivityChanged.listen(
          (r) => controller.onNetworkChanged(r.any((e) => e != ConnectivityResult.none)),
        );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      controller.setForeground(state == AppLifecycleState.resumed);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _net?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: "Goblin's Gambit",
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.green,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        home: ListenableBuilder(
          listenable: controller,
          builder: (_, __) => controller.session == null
              ? HomePage(controller: controller)
              : RoomPage(controller: controller),
        ),
      );
}
