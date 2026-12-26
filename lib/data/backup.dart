import 'dart:convert';

import 'language.dart';
import 'models.dart';

const _app = 'budget-tracker';

/// 2 added the wallet side of family records, 3 moves between wallets, 4 pay
/// later wallets.
const _version = 4;

String encodeBackup(Iterable<Item> items, DateTime now) =>
    const JsonEncoder.withIndent(' ').convert({
      'app': _app,
      // Without a pay later wallet, an older app reads all of it.
      'version': items.any((i) => i is Wallet && i.later) ? _version : 3,
      'savedAt': now.toIso8601String(),
      'items': [
        for (final item in items)
          {'table': item.table, 'id': item.id, 'data': item.toJson()},
      ],
    });

/// Checks the whole file before anything is replaced. Throws a
/// [FormatException] whose message can be shown to the person.
List<Item> decodeBackup(String text) {
  final notOurs = FormatException(tr('This file is not a budget backup.'));
  final damaged = FormatException(
    tr('This backup is damaged, so nothing was changed.'),
  );
  Object? root;
  try {
    root = jsonDecode(text);
  } on FormatException {
    throw notOurs;
  }
  if (root is! Map<String, Object?> || root['app'] != _app) throw notOurs;
  final version = root['version'];
  if (version is! int) throw damaged;
  if (version > _version) {
    throw FormatException(
      tr('This backup is from a newer version. Update the app first.'),
    );
  }
  final rows = root['items'];
  if (rows is! List) throw damaged;
  final items = <Item>[];
  try {
    for (final row in rows) {
      if (row case {
        'table': final String table,
        'id': final String id,
        'data': final Map<String, Object?> data,
      }) {
        items.add(itemFromJson(table, id, data));
      } else {
        throw damaged;
      }
    }
  } on FormatException {
    throw damaged;
  }
  // Every entry must point at things that are in the same file.
  final known = {for (final i in items) '${i.table} ${i.id}'};
  bool has(String table, String? id) =>
      id == null || known.contains('$table $id');
  final ok =
      known.length == items.length &&
      items.whereType<Wallet>().isNotEmpty &&
      items.every((i) => i is! Member && i is! Reaction && believable(i)) &&
      items.whereType<Entry>().every(
        (e) =>
            has('wallet', e.wallet) &&
            has('budget', e.budget) &&
            has('bill', e.bill) &&
            has('debt', e.debt) &&
            has('jar', e.jar) &&
            has('wallet', e.to) &&
            _complete(e),
      );
  if (!ok) throw damaged;
  return items;
}

/// Whether [e] has what its kind needs. Without it, the money leaves the wallet
/// and shows nowhere else. A wallet can stop being a pay later one, so an extra
/// into any wallet is fine.
bool _complete(Entry e) =>
    switch (e.kind) {
      Kind.spend => e.budget != null,
      Kind.lend ||
      Kind.borrow ||
      Kind.paidBack ||
      Kind.payBack => e.debt != null,
      Kind.save || Kind.unsave => e.jar != null,
      Kind.income || Kind.toFamily || Kind.fromFamily || Kind.move => true,
    } &&
    (e.kind == Kind.move
        ? e.to != null && e.extra <= e.sen
        : e.to == null && e.extra == 0);
