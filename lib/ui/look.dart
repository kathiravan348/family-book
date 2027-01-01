/// The colours, letters and small parts every screen shares.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

abstract final class C {
  static const page = Color(0xFFFCFAFB), white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF241019), sub = Color(0xFF67505B), line = Color(0xFFE8DDE2);
  static const maroon = Color(0xFF6A1436), maroon2 = Color(0xFF7F2147), rose = Color(0xFFF7E8ED);

  /// A lighter step of the maroon, for the smaller bars in a chart.
  static const maroon3 = Color(0xFFA86F88);
  static const pink = Color(0xFFB9839A), onMaroon = Color(0xFFF3D9E2), edge = Color(0xFFCBB6C0);
  static const gold = Color(0xFFF7B32B), goldPale = Color(0xFFFEF1D3);
  static const blue = Color(0xFF1B5E9E), bluePale = Color(0xFFE3EEF8);
  static const red = Color(0xFFB3261E), redPale = Color(0xFFFBE6E4);
}

ThemeData look() {
  final scheme = ColorScheme.fromSeed(seedColor: C.maroon).copyWith(
    primary: C.maroon,
    onPrimary: C.white,
    secondary: C.gold,
    onSecondary: C.ink,
    surface: C.page,
    onSurface: C.ink,
    error: C.red,
    outline: C.edge,
    outlineVariant: C.line, //
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Anek',
    scaffoldBackgroundColor: C.page,
    dividerColor: C.line,
    appBarTheme: const AppBarTheme(
      backgroundColor: C.maroon,
      foregroundColor: C.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: TextStyle(
        fontFamily: 'Anek',
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: C.white,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.gold,
        foregroundColor: C.ink,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Anek', fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.maroon,
        minimumSize: const Size.fromHeight(54),
        side: const BorderSide(color: C.maroon, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Anek', fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: C.maroon,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: 'Anek', fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.white,
      labelStyle: const TextStyle(color: C.sub, fontSize: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.edge),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.edge),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.maroon, width: 2),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.page,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.ink,
      behavior: SnackBarBehavior.floating,
      actionTextColor: C.gold,
      contentTextStyle: TextStyle(fontFamily: 'Anek', fontSize: 16, color: C.white),
    ),
  );
}

const big = TextStyle(fontSize: 60, height: 1.05, fontWeight: FontWeight.w600);
const head = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);
const mid = TextStyle(fontSize: 17, fontWeight: FontWeight.w500);
const small = TextStyle(fontSize: 14, color: C.sub);
const money = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);

/// Tells the person something short at the bottom of the screen.
void say(BuildContext context, String text, {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        persist: false,
        action: action == null ? null : SnackBarAction(label: action, onPressed: onAction!),
      ),
    );
}

Future<bool> sure(BuildContext context, String title, String body, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.page,
        title: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        content: Text(body, style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;

/// All | Ravi | Priya ...
class People extends StatelessWidget {
  const People({super.key, required this.names, required this.chosen, required this.onPick});

  /// Id and name, with the empty id for All.
  final List<(String, String)> names;
  final String chosen;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: names.length,
      separatorBuilder: (_, _) => const SizedBox(width: 6),
      itemBuilder: (_, i) {
        final on = names[i].$1 == chosen;
        return Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? C.gold : Colors.transparent,
            shape: StadiumBorder(side: BorderSide(color: on ? C.gold : C.pink, width: 1.5)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onPick(names[i].$1),
              child: Container(
                alignment: Alignment.center,
                constraints: const BoxConstraints(minWidth: 48),
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: Text(
                  names[i].$2,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: on ? C.ink : C.white,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Two or more words side by side; the chosen one is filled.
class Switcher extends StatelessWidget {
  const Switcher({super.key, required this.names, required this.at, required this.onPick});
  final List<String> names;
  final int at;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: C.rose, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        for (final (i, name) in names.indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == at,
              child: Material(
                color: i == at ? C.maroon : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onPick(i),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: i == at ? C.white : C.maroon,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A small square with a picture in it.
class Pic extends StatelessWidget {
  const Pic(this.icon, {super.key, this.blue = false});
  final IconData icon;
  final bool blue;
  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: blue ? C.bluePale : C.rose,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 22, color: blue ? C.blue : C.maroon),
  );
}

class Letter extends StatelessWidget {
  const Letter(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 20,
      backgroundColor: C.rose,
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: const TextStyle(
          fontFamily: 'Anek',
          color: C.maroon,
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
      ),
    ),
  );
}

/// "Category   Groceries   >"
class FieldRow extends StatelessWidget {
  const FieldRow(this.label, this.value, {super.key, this.onTap, this.faded = false});
  final String label, value;
  final VoidCallback? onTap;
  final bool faded;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: C.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(label, style: const TextStyle(fontSize: 16, color: C.sub)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: faded ? FontWeight.w400 : FontWeight.w500,
                color: faded ? C.sub : C.ink,
              ),
            ),
          ),
          if (onTap != null) const Icon(Icons.chevron_right, color: C.sub, size: 22),
        ],
      ),
    ),
  );
}

/// The top of a page with amounts that stay covered until someone taps Show.
class CoveredTop extends StatelessWidget {
  const CoveredTop({
    super.key,
    required this.label,
    required this.amount,
    required this.shown,
    required this.onTap,
    this.below = const [],
  });
  final String label, amount;
  final bool shown;
  final VoidCallback onTap;
  final List<Widget> below;
  @override
  Widget build(BuildContext context) => Container(
    color: C.maroon,
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 15, color: C.onMaroon)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      amount,
                      style: const TextStyle(
                        fontSize: 34,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: C.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(78, 48),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontFamily: 'Anek',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: onTap,
              child: Text(shown ? 'Hide' : 'Show'),
            ),
          ],
        ),
        ...below,
      ],
    ),
  );
}

/// Parts of a whole side by side. What they mean is written next to it.
class PartsBar extends StatelessWidget {
  const PartsBar(this.parts, {super.key});
  final List<(int, Color)> parts;
  @override
  Widget build(BuildContext context) {
    final whole = parts.fold(0, (s, p) => s + p.$1);
    final seen = [
      for (final (n, color) in parts)
        if (n > 0 && (n * 1000 / whole).round() > 0) ((n * 1000 / whole).round(), color),
    ];
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 16,
          child: Row(
            children: [
              for (final (i, p) in seen.indexed) ...[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  flex: p.$1,
                  child: ColoredBox(color: p.$2, child: const SizedBox.expand()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.color = C.goldPale, this.icon});
  final String text;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null)
          Padding(padding: const EdgeInsets.only(right: 12, top: 1), child: Icon(icon, size: 20)),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 16, height: 1.35))),
      ],
    ),
  );
}

/// Before a page to choose from opens over a form. Otherwise the keyboard comes
/// up again when it closes, and covers the buttons below.
void putKeyboardAway() => FocusManager.instance.primaryFocus?.unfocus();

/// Lets the person choose one line. Returns null if they close it.
Future<T?> choose<T>(
  BuildContext context,
  String title,
  List<(T, String, IconData?)> lines, {
  T? now,
  List<Widget> below = const [],
}) {
  putKeyboardAway();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                children: [
                  for (final (value, text, icon) in lines)
                    Semantics(
                      selected: value == now,
                      child: InkWell(
                        onTap: () => Navigator.pop(c, value),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 54),
                          child: Row(
                            children: [
                              if (icon != null) ...[Pic(icon), const SizedBox(width: 12)],
                              Expanded(child: Text(text, style: mid)),
                              if (value == now) const Icon(Icons.check, color: C.maroon),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Always in sight, however long the list is.
            if (below.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: below),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Asks for a name or a note. Returns null if the person closes it.
Future<String?> askWords(
  BuildContext context,
  String label, {
  String start = '',
  int max = 60,
}) async {
  putKeyboardAway();
  final box = TextEditingController(text: start);
  final got = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(c).bottom + 20),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: box,
              autofocus: true,
              maxLength: max,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (s) => Navigator.pop(c, s),
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(labelText: label),
            ),
            const SizedBox(height: 10),
            FilledButton(onPressed: () => Navigator.pop(c, box.text), child: const Text('Done')),
          ],
        ),
      ),
    ),
  );
  return got?.trim();
}

const _pics = <String, IconData>{
  'groceries': Icons.shopping_basket_outlined, 'eating': Icons.restaurant, //
  'travel': Icons.local_gas_station_outlined, 'school': Icons.school_outlined,
  'health': Icons.medication_outlined, 'clothes': Icons.checkroom, 'bills': Icons.bolt,
  'rent': Icons.key_outlined, 'home': Icons.home_repair_service_outlined,
  'fun': Icons.celebration_outlined, 'other': Icons.more_horiz,
  'helpers': Icons.cleaning_services_outlined, 'children': Icons.toys_outlined,
  'elders': Icons.elderly, 'personal': Icons.content_cut,
  'festivals': Icons.volunteer_activism_outlined, 'insurance': Icons.shield_outlined,
  'gadgets': Icons.smartphone, 'taxes': Icons.account_balance_outlined, 'pets': Icons.pets,
  'people': Icons.handshake_outlined, 'businessin': Icons.storefront_outlined,
  'sidework': Icons.work_outline, 'farmin': Icons.agriculture_outlined,
  'dividend': Icons.trending_up, 'giftin': Icons.redeem, 'refund': Icons.undo,
  'sold': Icons.sell_outlined, 'benefit': Icons.school_outlined,
  'salary': Icons.payments_outlined, 'pension': Icons.elderly, 'bonus': Icons.card_giftcard,
  'interest': Icons.percent, 'rentin': Icons.house_outlined, 'otherin': Icons.add_card,
};
IconData picFor(String category) => _pics[category] ?? Icons.sell_outlined;

/// Lets only digits be typed, shown with Indian commas.
class RupeeTyping extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    var d = now.text.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (d.length > 10) return old;
    if (d.length > 3) {
      final tail = d.substring(d.length - 3);
      d = '${d.substring(0, d.length - 3).replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},')},$tail';
    }
    return TextEditingValue(
      text: d,
      selection: TextSelection.collapsed(offset: d.length),
    );
  }
}

int readRupees(String s) => int.tryParse(s.replaceAll(',', '')) ?? 0;

/// A box for typing an amount.
class RupeeField extends StatelessWidget {
  const RupeeField(
    this.controller,
    this.label, {
    super.key,
    this.onChanged,
    this.autofocus = false,
    this.help,
  });
  final String? help;
  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    onChanged: onChanged,
    keyboardType: TextInputType.number,
    inputFormatters: [RupeeTyping()],
    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    decoration: InputDecoration(
      labelText: label,
      prefixText: '₹ ',
      helperText: help,
      helperMaxLines: 2,
    ),
  );
}
