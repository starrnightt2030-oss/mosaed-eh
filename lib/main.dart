import 'package:material_ui/material_ui.dart';

void main() => runApp(const MosaedApp());

/// Placeholder until the screens are built from the approved design.
class MosaedApp extends StatelessWidget {
  const MosaedApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
        title: 'مساعد ايه',
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: Center(child: Text('مساعد ايه'))),
        ),
      );
}
