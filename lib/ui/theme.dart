import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../services/fx.dart';
import 'effects.dart';
import 'format.dart';

const ink = Color(0xFF06281A);
const forest = Color(0xFF06351D);
const forestLight = Color(0xFF14512F);
const green = Color(0xFF007A35);
const live = Color(0xFF1FD963);
const amber = Color(0xFFFFC21A);
const ground = Color(0xFFEEF6F0);
const muted = Color(0xFF4B6156);
const line = Color(0xFFD5E5DA);
const mint = Color(0xFFD9F5E2);
const mintInk = Color(0xFF075C2B);
const navy = Color(0xFF0E2350);
const sky = Color(0xFFE4EBFB);
const honey = Color(0xFFFFF0C2);
const honeyInk = Color(0xFF6B4A00);
const rose = Color(0xFFFBE3E0);
const roseInk = Color(0xFF8E1F15);
const paleGreen = Color(0xFFC5E6D0);

const _head = 'Baloo Bhaijaan 2';
const _body = 'Readex Pro';

TextStyle head(
  double size, {
  Color color = ink,
  int weight = 700,
  double height = 1.3,
}) => TextStyle(
  fontFamily: _head,
  fontSize: size,
  color: color,
  height: height,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  fontVariations: [FontVariation('wght', weight.toDouble())],
);

TextStyle body(
  double size, {
  Color color = ink,
  int weight = 400,
  double height = 1.5,
}) => TextStyle(
  fontFamily: _body,
  fontSize: size,
  color: color,
  height: height,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  fontVariations: [FontVariation('wght', weight.toDouble())],
);

ThemeData appTheme() => ThemeData(
  fontFamily: _body,
  scaffoldBackgroundColor: ground,
  colorScheme: ColorScheme.fromSeed(
    seedColor: green,
    primary: green,
    secondary: amber,
    surface: Colors.white,
  ),
  textTheme: TextTheme(bodyMedium: body(15), bodyLarge: body(16)),
  snackBarTheme: SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: ink,
    contentTextStyle: body(15, color: Colors.white),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: Colors.white,
    titleTextStyle: head(21),
    contentTextStyle: body(15, color: muted),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
  ),
);

const _icons = {
  'cam': '<path d="M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M4 12h16"/>',
  'people': '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.4-3.8 3-6 6.500-6s6.100 2.200 6.500 6M16 4.800a3.500 3.500 0 0 1 0 6.400M18 14.500c2 .8 3.200 2.700 3.500 5.500"/>',
  'text': '<path d="M5 4h14a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1h-8l-5 4v-4H5a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1zM8 8.500h8M8 12.500h5"/>',
  'flag': '<path d="M4 11v3a1 1 0 0 0 1 1h3l8 5V5l-8 5H5a1 1 0 0 0-1 1zM19.500 10a4 4 0 0 1 0 5"/>',
  'gear': '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
  'back': '<path d="M5 12h14M13 6l6 6-6 6"/>',
  'go': '<path d="M14 6l-6 6 6 6"/>',
  'plus': '<path d="M12 5v14M5 12h14"/>',
  'check': '<path d="M5 12.500l4.500 4.500L19 7.500"/>',
  'dbl': '<path d="M2 12.500l4.500 4.500L15 8M11.500 16l1 1L22 7.500"/>',
  'edit': '<path d="M4 20l1-4L16 5l3 3L8 19l-4 1z"/>',
  'trash': '<path d="M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13"/>',
  'img': '<rect x="4" y="5" width="16" height="14" rx="2"/><circle cx="9" cy="10" r="1.500"/><path d="M4.500 17l5-4 3 2.500 3-3.500 4 4"/>',
  'x': '<path d="M6 6l12 12M18 6L6 18"/>',
  'block': '<circle cx="12" cy="12" r="8"/><path d="M6.500 6.500l11 11"/>',
  'alert': '<path d="M12 4l9 16H3L12 4zM12 10v4.500M12 17v.3"/>',
  'file': '<path d="M6 3h8l4 4v14H6V3zM9.500 12l5 5M14.500 12l-5 5"/>',
  'save': '<path d="M12 4v11M7.500 11l4.500 4.500L16.500 11M5 20h14"/>',
  'up': '<path d="M12 16V5M7.500 9L12 4.500 16.500 9M5 20h14"/>',
  'chat': '<path d="M4 20l1.300-4A8 8 0 1 1 8 18.700L4 20z"/>',
  'clock': '<circle cx="12" cy="12" r="8"/><path d="M12 7.500V12l3 2"/>',
  'globe': '<circle cx="12" cy="12" r="8"/><path d="M4 12h16M12 4c5 5 5 11 0 16M12 4c-5 5-5 11 0 16"/>',
  'user': '<circle cx="10" cy="8" r="3.500"/><path d="M3.500 20c.4-3.800 3-6 6.500-6s6.100 2.200 6.500 6M19 7v6M16 10h6"/>',
  'sound': '<path d="M4 10v4h3l5 4V6L7 10H4zM15.500 9.500a3.500 3.500 0 0 1 0 5M18 7a7 7 0 0 1 0 10"/>',
  'touch': '<rect x="8" y="4" width="8" height="16" rx="2"/><path d="M4.500 9v6M19.500 9v6"/>',
  'dots': '<circle cx="12" cy="5" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="12" cy="19" r="1"/>',
};

Widget ic(String name, {double size = 24, Color color = ink, double w = 2}) =>
    SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
      'stroke="#000" stroke-width="$w" stroke-linecap="round" '
      'stroke-linejoin="round">${_icons[name]}</svg>',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );

BorderRadius arch(double top, [double bottom = 14]) => BorderRadius.vertical(
  top: Radius.circular(top),
  bottom: Radius.circular(bottom),
);

/// A rounded, tappable surface.
class Tile extends StatelessWidget {
  const Tile({
    super.key,
    required this.child,
    this.onTap,
    this.color = Colors.white,
    this.radius = const BorderRadius.all(Radius.circular(24)),
    this.padding = EdgeInsets.zero,
    this.label,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tile = Material(
      color: color,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                fx.play(Sound.tap);
                onTap!();
              },
        // The app has its own sound for this.
        enableFeedback: false,
        child: Padding(padding: padding, child: child),
      ),
    );
    final pressed = onTap == null ? tile : Press(child: tile);
    return label == null
        ? pressed
        : Semantics(
            container: true,
            label: label,
            button: true,
            child: pressed,
          );
  }
}

class ArchButton extends StatelessWidget {
  const ArchButton(
    this.icon,
    this.label,
    this.onTap, {
    super.key,
    this.color = Colors.white,
    this.iconColor = ink,
  });
  final String icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: Tile(
      label: label,
      onTap: onTap,
      color: color,
      radius: arch(24),
      child: Center(child: ic(icon, color: iconColor)),
    ),
  );
}

class PlainIcon extends StatelessWidget {
  const PlainIcon(
    this.icon,
    this.label,
    this.onTap, {
    super.key,
    this.color = muted,
  });
  final String icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    icon: ic(icon, size: 21, color: color),
  );
}

class BigButton extends StatelessWidget {
  const BigButton(
    this.text,
    this.onTap, {
    super.key,
    this.icon,
    this.color = amber,
    this.textColor = ink,
    this.height = 58,
    this.size = 19,
    this.busy = false,
  });
  final String text;
  final VoidCallback? onTap;
  final String? icon;
  final Color color;
  final Color textColor;
  final double height;
  final double size;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final fg = onTap == null && !busy ? muted : textColor;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Tile(
        onTap: busy ? null : onTap,
        color: onTap == null && !busy ? line : color,
        radius: BorderRadius.circular(20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height - 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 3, color: fg),
                )
              else if (icon != null)
                ic(icon!, color: fg, w: 2.2),
              if (busy || icon != null) const SizedBox(width: 10),
              Flexible(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: head(size, color: fg, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.color = mint,
    this.textColor = mintInk,
    this.icon,
  });
  final String text;
  final Color color;
  final Color textColor;
  final String? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          ic(icon!, size: 15, color: textColor, w: 2.6),
          const SizedBox(width: 5),
        ],
        Text(text, style: body(13, color: textColor, weight: 600)),
      ],
    ),
  );
}

class Choice extends StatelessWidget {
  const Choice(this.text, this.on, this.onTap, {super.key});
  final String text;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    button: true,
    child: Tile(
      onTap: onTap,
      color: on ? ink : Colors.white,
      radius: BorderRadius.circular(23),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Text(
        text,
        style: body(14, weight: 600, color: on ? Colors.white : ink),
      ),
    ),
  );
}

class Bar extends StatelessWidget {
  const Bar(this.value, {super.key, this.color = green, this.height = 9});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: LinearProgressIndicator(
      value: value,
      minHeight: height,
      color: color,
      backgroundColor: const Color(0xFFD3E6DA),
    ),
  );
}

class Stat extends StatelessWidget {
  const Stat(
    this.count,
    this.text, {
    super.key,
    this.color = Colors.white,
    this.textColor = ink,
  });
  final int count;
  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
    decoration: BoxDecoration(color: color, borderRadius: arch(34, 16)),
    child: Column(
      children: [
        Text(
          '$count',
          style: head(28, color: textColor, weight: 800, height: 1.15),
        ),
        Text(
          text,
          textAlign: TextAlign.center,
          style: body(13, color: textColor),
        ),
      ],
    ),
  );
}

/// A phone number, always left to right.
class Phone extends StatelessWidget {
  const Phone(this.phone, {super.key, this.style});
  final String phone;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(
    prettyPhone(phone),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: style ?? body(17, weight: 600, height: 1.4),
  );
}

InputDecoration fieldDecoration({String? hint}) {
  OutlineInputBorder b(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: c, width: 2),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: body(16, color: muted),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    enabledBorder: b(line),
    focusedBorder: b(green),
  );
}

/// Light status bar icons, for pages with a dark top.
class DarkTop extends StatelessWidget {
  const DarkTop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: child,
  );
}

/// Page with the app's title row, a scrolling body and a fixed bottom panel.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.action,
    this.bottom,
  });
  final String title;
  final String? subtitle;
  final Widget? action;
  final List<Widget> children;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      // Here rather than in the body, so that messages show above it.
      bottomNavigationBar: bottom == null
          ? null
          : Builder(
              builder: (context) => Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  16 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [bottom!],
                ),
              ),
            ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              child: Row(
                children: [
                  ArchButton(
                    'back',
                    'رجوع',
                    () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: head(25, weight: 800, height: 1.25),
                        ),
                        if (subtitle != null)
                          Text(subtitle!, style: body(13, color: muted)),
                      ],
                    ),
                  ),
                  if (action != null) ...[const SizedBox(width: 8), action!],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  20 +
                      (bottom == null
                          ? MediaQuery.paddingOf(context).bottom
                          : 0),
                ),
                children: children,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class Empty extends StatelessWidget {
  const Empty(this.title, this.text, {super.key});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 48),
    child: Column(
      children: [
        Container(
          width: 170,
          height: 176,
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: forest, borderRadius: arch(85, 28)),
          child: Image.asset('assets/images/robot.png', width: 146),
        ),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: head(22)),
        Text(
          text,
          textAlign: TextAlign.center,
          style: body(15, color: muted),
        ),
      ],
    ),
  );
}

/// Rebuilds with fresh data after every change to the stored data.
class Live<T> extends StatefulWidget {
  const Live({
    super.key,
    required this.load,
    required this.builder,
    this.waiting = const Scaffold(body: SizedBox.expand()),
  });
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;
  final Widget waiting;

  @override
  State<Live<T>> createState() => _LiveState<T>();
}

class _LiveState<T> extends State<Live<T>> {
  T? _data;
  var _ready = false;
  var _run = 0;

  @override
  void initState() {
    super.initState();
    repo.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    repo.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final run = ++_run;
    final data = await widget.load();
    if (mounted && run == _run) {
      setState(() {
        _data = data;
        _ready = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      _ready ? widget.builder(context, _data as T) : widget.waiting;
}

void go(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

void replaceWith(BuildContext context, Widget page) =>
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => page));

void say(BuildContext context, String text, {SnackBarAction? action}) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), action: action, persist: false),
      );

Future<bool> confirm(
  BuildContext context,
  String title,
  String text,
  String yes, {
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('رجوع', style: body(16, weight: 600, color: muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              yes,
              style: body(16, weight: 600, color: danger ? roseInk : green),
            ),
          ),
        ],
      ),
    ) ??
    false;

/// Asks for one line of text. [check] returns what is wrong with it, or null.
Future<String?> ask(
  BuildContext context,
  String title,
  String yes, {
  String initial = '',
  bool phone = false,
  String? Function(String)? check,
}) => showDialog<String>(
  context: context,
  builder: (_) => _AskDialog(title, yes, initial, phone, check),
);

class _AskDialog extends StatefulWidget {
  const _AskDialog(this.title, this.yes, this.initial, this.phone, this.check);
  final String title;
  final String yes;
  final String initial;
  final bool phone;
  final String? Function(String)? check;

  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  late final _text = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final v = _text.text.trim();
    final error = v.isEmpty ? 'اكتب حاجة الأول' : widget.check?.call(v);
    if (error != null) return setState(() => _error = error);
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: widget.phone ? TextInputType.phone : TextInputType.text,
      textDirection: widget.phone ? TextDirection.ltr : null,
      style: body(17, weight: 500),
      decoration: fieldDecoration().copyWith(errorText: _error),
      onSubmitted: (_) => _done(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text('رجوع', style: body(16, weight: 600, color: muted)),
      ),
      TextButton(
        onPressed: _done,
        child: Text(widget.yes, style: body(16, weight: 600, color: green)),
      ),
    ],
  );
}

/// A menu that slides up from the bottom. Returns the picked index.
Future<int?> pickFrom(
  BuildContext context,
  String title,
  List<(String, String)> items,
) => showModalBottomSheet<int>(
  context: context,
  backgroundColor: Colors.white,
  isScrollControlled: true,
  constraints: BoxConstraints(
    maxHeight: MediaQuery.sizeOf(context).height * .75,
  ),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  builder: (c) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Text(title, style: head(21)),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (i, (icon, text)) in items.indexed)
                InkWell(
                  onTap: () => Navigator.pop(c, i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        if (icon.isNotEmpty) ...[
                          ic(
                            icon,
                            size: 22,
                            color: icon == 'trash' || icon == 'block'
                                ? roseInk
                                : green,
                          ),
                          const SizedBox(width: 14),
                        ],
                        Expanded(
                          child: Text(text, style: body(16, weight: 500)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  ),
);
