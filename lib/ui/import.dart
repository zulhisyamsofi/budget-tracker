import 'dart:math';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/old_app.dart';
import '../data/old_import.dart';
import '../data/table_file.dart';
import 'family.dart';
import 'scope.dart';
import 'widgets.dart';

/// How to get the file out of each app.
List<String> _steps(OldApp app) => switch (app) {
  OldApp.spendee => [
    tr('In the Spendee phone app, open Settings or More, then Export data.'),
    tr('Choose all wallets, the longest period, and CSV.'),
    tr('Save the files on this phone, then choose them all here.'),
  ],
  OldApp.moneyManager => [
    tr('In Money Manager, open More, then Backup.'),
    tr('Choose the export to Excel, not the backup file.'),
    tr('Save the file on this phone, then choose it here.'),
  ],
};

enum _Step { check, categories, wallets }

/// Brings in records from another budget app, one question at a time.
class ImportSheet extends StatefulWidget {
  const ImportSheet({super.key});
  @override
  State<ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<ImportSheet> {
  OldApp? _app;
  String? _problem;
  List<Rows> _sheets = const [];
  OldImport? _import;
  var _dayFirst = true;
  var _step = _Step.check;

  /// What was filled in right after the file was read.
  Object? _before;
  var _placesBefore = '';

  /// The category whose place is being chosen.
  String? _category;
  final _rates = <String, TextEditingController>{};
  final _amounts = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final c in [..._rates.values, ..._amounts.values]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _typed([String text = '']) =>
      TextEditingController(text: text)..addListener(() => setState(() {}));

  /// Nothing is saved here. It only reads.
  void _read() {
    final data = Scope.of(context).data;
    final old = readOldApp(_sheets, now: data.now, dayFirst: _dayFirst);
    if (old == null) {
      _problem = tr(
        'This is not an export from Spendee or Money Manager. Please check the steps above.',
      );
      return;
    }
    if (old.records.isEmpty) {
      _problem = tr('There are no records in this file.');
      return;
    }
    final last = _import;
    final next = OldImport(old, data);
    // The dates were turned around. What was chosen stays.
    if (last != null) next.into.addAll(last.into);
    for (final code in next.rates.keys) {
      _rates.putIfAbsent(code, _typed);
    }
    for (final key in next.wallets) {
      final wallet = next.known(key);
      _amounts.putIfAbsent(
        key,
        () => _typed(
          wallet == null || data.hidden || data.personal.balance(wallet.id) < 0
              ? ''
              : amount(data.personal.balance(wallet.id)),
        ),
      );
    }
    _import = next;
    if (last == null) {
      _before = _edits;
      _placesBefore = _places;
    }
  }

  Future<void> _choose() async {
    final files = await Scope.of(context).files.readTables();
    if (files == null || !mounted) return;
    setState(() => _problem = null);
    // Lets the button say that it is working.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (!mounted) return;
    setState(() {
      try {
        _sheets = [for (final file in files) ...readTables(file)];
        _read();
      } on NotATable catch (e) {
        _problem = e.backup
            ? tr(
                'This is a backup file, which only its own app can open. Please choose the export instead.',
              )
            : e.oldExcel
            ? tr(
                'This is an old kind of Excel file. Open it in Google Sheets or Excel, save it as .xlsx or .csv, and choose that.',
              )
            : tr('This file could not be read.');
      } catch (_) {
        _problem = tr('This file could not be read.');
      }
    });
  }

  void _save() {
    final scope = Scope.of(context);
    final data = scope.data;
    final import = _import!;
    for (final MapEntry(:key, :value) in _amounts.entries) {
      import.now[key] = value.text.trim().isEmpty ? null : parseSen(value.text);
    }
    final count = import.fresh;
    final undo = data.addOld(import.items());
    Navigator.pop(context);
    scope.notice.show(
      count == 1
          ? tr('1 record added')
          : tr('{count} records added', {'count': amount(count * 100)}),
      undo,
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = _import == null
        ? null
        : _category != null
        ? 'category'
        : _step.name;
    return PopScope(
      canPop: _app == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      // Each step starts at its top.
      child: KeyedSubtree(
        key: ValueKey('$_app $step'),
        child: switch (step) {
          null when _app == null => _apps(),
          null => _guide(_app!),
          'category' => _place(_import!, _category!),
          'categories' => _categories(_import!),
          'wallets' => _wallets(_import!),
          _ => _check(_import!),
        },
      ),
    );
  }

  Future<void> _back() async {
    // Going back to the file forgets where the categories should go.
    if (_import != null &&
        _category == null &&
        _step == _Step.check &&
        _places != _placesBefore) {
      if (!await mayDiscard(context) || !mounted) return;
    }
    _stepBack();
  }

  void _stepBack() => setState(() {
    if (_category != null) {
      _category = null;
    } else if (_import == null) {
      _app = null;
      _problem = null;
    } else if (_step == _Step.check) {
      _import = null;
    } else {
      _step = _Step.check;
    }
  });

  /// Where categories go, as text.
  String get _places => '${_import?.into}';

  /// All that can be filled in, to see if closing would lose something.
  Object get _edits => (
    _places,
    _dayFirst,
    [
      for (final c in [..._rates.values, ..._amounts.values]) c.text,
    ].join('|'),
  );

  Widget _backLink() => Center(child: LinkButton(tr('Back'), onTap: _back));

  Widget _apps() => SheetFrame(
    title: tr('Which app are you coming from?'),
    children: [
      Quiet(
        tr('Your old spends, income, wallets and categories can come along.'),
        size: 17,
      ),
      for (final app in OldApp.values)
        RowCard(
          app.title,
          icon: Icons.chevron_right_rounded,
          onTap: () => setState(() => _app = app),
        ),
    ],
  );

  Widget _guide(OldApp app) {
    final p = Scope.of(context).palette;
    return SheetFrame(
      title: tr('Get your file from {app}', {'app': app.title}),
      children: [
        for (final (i, text) in _steps(app).indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.theirs,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${i + 1}',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.onTheirs,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    text,
                    style: TextStyle(fontSize: 17, color: p.ink),
                  ),
                ),
              ),
            ],
          ),
        if (app == OldApp.spendee)
          Quiet(
            tr('Free Spendee accounts can export up to the last 365 days.'),
          ),
        if (_problem case final problem?) ProblemCard(problem),
        WebButton(
          app == OldApp.spendee
              ? tr('Choose the files')
              : tr('Choose the file'),
          action: _choose,
        ),
        Quiet(
          tr('Read on this phone only, and not sent anywhere.'),
          align: TextAlign.center,
        ),
        _backLink(),
      ],
    );
  }

  Widget _check(OldImport import) {
    final p = Scope.of(context).palette;
    final data = Scope.of(context).data;
    final old = import.old;
    final own = import.into.values.where((id) => id == null).length;
    final left = [
      if (old.unread > 0)
        tr('rows we could not read ({count})', {'count': old.unread}),
      if (old.halves > 0)
        tr('transfers without their other wallet ({count})', {
          'count': old.halves,
        }),
      if (old.later > 0)
        tr('records dated after today ({count})', {'count': old.later}),
    ];
    String day(OldRecord r) {
      final name = dayName(dayKey(r.when), data.now);
      return name == tr('Today') || name == tr('Yesterday')
          ? name.toLowerCase()
          : name;
    }

    Widget total(OldKind kind, String name) =>
        Expanded(child: _Count(name, import.count(kind)));
    return SheetFrame(
      title: tr('Here is what we found'),
      edits: _edits,
      before: _before,
      ownBack: true,
      children: [
        Quiet(
          tr('From {app}, {from} to {to}', {
            'app': old.app.title,
            'from': day(old.records.first),
            'to': day(old.records.last),
          }),
          size: 17,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            total(OldKind.spend, tr('Spends')),
            total(OldKind.income, tr('Money in')),
            total(OldKind.move, tr('Moves')),
          ],
        ),
        if (import.uses.isNotEmpty)
          RowCard(
            import.uses.length == 1
                ? tr('1 category')
                : tr('{count} categories', {'count': import.uses.length}),
            sub: own == 0
                ? tr('All fit the ones here')
                : tr('{count} will be added as new', {'count': own}),
            icon: Icons.chevron_right_rounded,
            onTap: () => setState(() => _step = _Step.categories),
          ),
        if (old.unsureDates)
          Labelled(
            tr('Is 03/04 in this file 3 April or 4 March?'),
            Choice(
              {true: tr('3 April'), false: tr('4 March')},
              _dayFirst,
              (first) => setState(() {
                _dayFirst = first;
                _read();
              }),
            ),
          ),
        for (final MapEntry(key: code, value: typed) in _rates.entries)
          if (import.rates.containsKey(code))
            Field(
              tr('1 {code} is how many ringgit?', {'code': code}),
              typed,
              hint: tr('One rate for all of them'),
              money: true,
            ),
        if (import.again > 0)
          Quiet(
            tr('{count} are here already and will not be added twice.', {
              'count': amount(import.again * 100),
            }),
          ),
        if (left.isNotEmpty)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Quiet(
              tr('Left out: {reasons}.', {'reasons': left.join(', ')}),
            ),
          ),
        BigButton(
          import.fresh == 0 ? tr('Nothing new to add') : tr('Next'),
          colour: p.mine,
          ink: p.onMine,
          onTap: import.fresh == 0 || !_ratesRead(import)
              ? null
              : () => setState(() => _step = _Step.wallets),
        ),
        _backLink(),
      ],
    );
  }

  bool _ratesRead(OldImport import) {
    for (final code in import.rates.keys) {
      import.rates[code] = double.tryParse(
        _rates[code]!.text.trim().replaceAll(',', '.'),
      );
    }
    return import.ready;
  }

  Widget _categories(OldImport import) {
    final p = Scope.of(context).palette;
    return SheetFrame(
      title: tr('Categories'),
      edits: _edits,
      before: _before,
      ownBack: true,
      children: [
        Quiet(tr('Tap one to put its spends somewhere else.'), size: 17),
        Column(
          spacing: 6,
          children: [
            for (final key in import.categories)
              RowCard(
                import.categoryName(key),
                sub: switch (import.into[key]) {
                  null => tr('New category'),
                  _ => tr('Goes to {name}', {'name': import.targetName(key)}),
                },
                value: amount(import.uses[key]! * 100),
                onTap: () => setState(() => _category = key),
              ),
          ],
        ),
        BigButton(tr('Done'), colour: p.mine, ink: p.onMine, onTap: _back),
      ],
    );
  }

  Widget _place(OldImport import, String key) => SheetFrame(
    title: import.categoryName(key),
    edits: _edits,
    before: _before,
    ownBack: true,
    children: [
      Labelled(
        tr('Where should these spends go?'),
        Chips<String>(
          {
            '': tr('Keep as its own'),
            for (final b in import.budgets) b.id: b.name,
          },
          import.into[key] ?? '',
          (id) => setState(() {
            import.into[key] = id.isEmpty ? null : id;
            _category = null;
          }),
        ),
      ),
      _backLink(),
    ],
  );

  Widget _wallets(OldImport import) {
    final p = Scope.of(context).palette;
    final hidden = Scope.of(context).data.hidden;
    final ok = import.wallets.every((key) {
      final text = _amounts[key]!.text.trim();
      return text.isEmpty || parseSen(text) != null;
    });
    return SheetFrame(
      title: tr('What is in each wallet today?'),
      edits: _edits,
      before: _before,
      ownBack: true,
      children: [
        Quiet(
          tr('Old apps don’t export this. A rough amount is fine.'),
          size: 17,
        ),
        for (final key in import.wallets)
          // What is owed on a pay later wallet is put right in Wallets.
          if (!(import.known(key)?.later ?? false))
            Field(
              import.known(key)?.name ?? import.walletName(key),
              _amounts[key]!,
              hint: import.known(key) == null
                  ? amount(max(0, import.sumOf(key)))
                  : hidden
                  ? '••••'
                  : '0',
              money: true,
            ),
        Quiet(
          tr(
            'Left empty, a new wallet shows what the file adds up to, and one you already have stays as it is.',
          ),
        ),
        BigButton(
          import.fresh == 1
              ? tr('Add 1 record')
              : tr('Add {count} records', {
                  'count': amount(import.fresh * 100),
                }),
          colour: p.mine,
          ink: p.onMine,
          onTap: ok ? _save : null,
        ),
        _backLink(),
      ],
    );
  }
}

/// How many there are of something. Three fit side by side, also in big text.
class _Count extends StatelessWidget {
  const _Count(this.label, this.count);
  final String label;
  final int count;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          fit(Quiet(label, size: 16)),
          fit(Text(amount(count * 100), style: big(26).copyWith(color: p.ink))),
        ],
      ),
    );
  }
}
