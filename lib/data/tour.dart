import 'controller.dart';
import 'family/config.dart';
import 'models.dart';
import 'store.dart';

/// Where someone who just set up the app is: at [ready], then maybe in the
/// [chat], and then nowhere. People from before this, and those who restored
/// a backup or came with records from another app, never have it.
enum Tour { ready, chat }

/// The three things to try in the chat, worked out from the records.
enum TourStep { spend, budget, end }

extension Touring on Controller {
  Tour? get tour => Tour.values.asNameMap()[settings['tour']];

  void startTour() => set('tour', Tour.chat.name);
  void endTour() => set('tour', 'done');

  /// Shows "You're all set". Someone who chose a family is that once they are
  /// in one, or when they turn to their own side.
  bool get justSetUp => tour == Tour.ready && (!familySpace || shared);

  /// Null when there is nothing to guide. Someone who went on by themselves
  /// needs no more of it.
  TourStep? tourStep({required bool asksForBudget}) {
    if (tour != Tour.chat) return null;
    return switch (book.entries.where(canChange).length) {
      0 => TourStep.spend,
      1 => asksForBudget ? TourStep.budget : TourStep.end,
      _ => null,
    };
  }

  /// The app with pretend money, to try things in. Nothing in it is saved or
  /// sent.
  Controller practice() =>
      Controller(
          _Nowhere(),
          clock: () => now,
          config: const ServiceConfig(project: '', apiKey: ''),
        )
        ..setUp([
          (name: wallets.first.savedName, sen: 320000),
          (name: cashName, sen: 18000),
        ])
        ..startTour();
}

/// Keeps nothing.
class _Nowhere implements Store {
  @override
  Future<List<Item>> load() async => [];
  @override
  Future<void> write({
    Iterable<Item> put = const [],
    Iterable<Item> remove = const [],
    bool clear = false,
  }) async {}
  @override
  Future<void> together(Future<void> Function() act) => act();
  @override
  Future<List<FamilyRow>> loadFamily() async => [];
  @override
  Future<void> writeFamily({
    Iterable<FamilyRow> rows = const [],
    Map<String, Object?>? link,
    bool clear = false,
  }) async {}
  @override
  Future<Map<String, Object?>> loadLink() async => {};
  @override
  Future<Map<String, Object?>> loadBackup() async => {};
  @override
  Future<void> writeBackup(Map<String, Object?> state) async {}
  @override
  Future<Map<String, Object?>> loadUsage() async => {};
  @override
  Future<void> writeUsage(Map<String, Object?> state) async {}
  @override
  Future<void> close() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
