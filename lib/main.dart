import 'dart:ui';

import 'package:flutter/material.dart';

import 'data/language.dart';
import 'data/controller.dart';
import 'data/legal.dart';
import 'data/open_native.dart'
    if (dart.library.js_interop) 'data/open_web.dart';
import 'data/store.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  addLicences();
  // Until the settings are read.
  language =
      Language.of(PlatformDispatcher.instance.locale.languageCode) ?? language;
  runApp(const Opening());
}

/// Errors still go where they went before.
void _countErrors(Controller data) {
  final screen = FlutterError.onError;
  FlutterError.onError = (details) {
    data.usage.failed(details.exception);
    screen?.call(details);
  };
  final rest = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    data.usage.failed(error);
    return rest?.call(error, stack) ?? false;
  };
}

/// Opens the saved data, and says so plainly when it can't.
class Opening extends StatefulWidget {
  const Opening({super.key});
  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> {
  late Future<Controller> _data = _open();

  Future<Controller> _open() async {
    final data = Controller(Store(await openExecutor()));
    await data.load();
    _countErrors(data);
    return data;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.data case final data?) return BudgetApp(data: data);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFF4F5F0),
          body: Center(
            child: snapshot.hasError
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 16,
                      children: [
                        Text(
                          tr(
                            'Your saved budget could not be opened. Nothing was deleted. In a browser, private browsing can cause this.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        FilledButton(
                          onPressed: () => setState(() {
                            _data = _open();
                          }),
                          child: Text(tr('Try again')),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      );
    },
  );
}
