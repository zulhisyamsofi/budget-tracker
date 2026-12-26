# Budget Tracker 0.29.0 • QA report

Public edition. Five findings about file handling and their corresponding test inputs and evidence are withheld. Counts reflect the original run.

## What matters

**I would hold the release for the save and restore issues.** Ordinary daily bookkeeping performed well. In a repeatable run of 2,000 actions, both wallets, the selected budget, Owed, the savings jar, History and the month's recap agreed with an independent calculation after every action. I also checked a Chat spend across those money views that apply to a spend. That is good evidence for the paths tested, without guaranteeing every combination.

**Can someone see the wrong amount? Yes.** When storage refused one write during Pay bill, an RM11 payment including RM1 in fees left the bank untouched and increased the debt from RM10 to RM11. In another test, a successful second entry was on disk but absent on screen after the first save failed. The app warned me in both cases. It did not say which part had been saved.

**Can records be lost?** I did not see ordinary use delete records unexpectedly. Keep a separate backup before replacing data. A failed offline launch alone does not show that records were deleted.

**What to do first**

1. Save Pay bill and any fees together. Make Undo reverse the whole action.
2. After a write fails, reconcile the screen with all writes that finish afterward.
3. Validate the complete backup before replacing anything. Offer an automatic rollback copy.
4. Show the problem rows in an import preview. Flag impossible dates and malformed amounts.
5. Make the first successful web visit save everything needed offline. Indicate when it is ready.

## Scope and evidence

Only commit `088ea587fc84f2df99a7dfd2f1e11b33031fd8b1` was evaluated. Older tags only generated upgrade data. All data were fictional. No live app or Firebase service, manual security testing, source fixes, commits, pushes or issues. Existing suites ran as requested, including their own wording and rules checks. No new wording assessment.

Flutter 3.38.5, Debian x86-64, four CPU quota, 32 GiB memory limit, Java 21, Node 24.22.3, Firebase CLI 15.40.0, Chromium 156.0.8078.79. SQLite 3.46.1 loaded via an existing local library symlink instead of installing development headers. All four download hosts worked. The temporary copy used demo-budget, a dummy API key, Auth 9099 and Firestore 18085 on loopback because 8085 was occupied. I searched the build for the production project name before opening it. Browser checks used a local server with external DNS names blocked. No live admin page was opened.

## Results

Pass, fail and skip are runner outcomes, with repeated runs shown separately. The two baseline rows overlap. A skipped placeholder can represent a whole emulator group. Gaps are described in words because no fixed number of cases was supplied.

|Area and command key|Passed|Failed|Skipped|What ran and what remains|
|---|---:|---:|---:|---|
|Locked packages, clean analysis, release build|3|0|0|Web build warned about CupertinoIcons. No missing glyph was confirmed.|
|Baseline without emulators|597|10|6|Includes five emulator placeholders and the optional film test.|
|Baseline with emulators|628|13|1|Film generation skipped. See isolation note below.|
|Corrected debug configuration without emulators|13|0|2|Bug report and analytics suites. Two emulator placeholders.|
|Corrected debug configuration with emulators|16|1|0|The report capacity test timed out under load and passed alone with a longer timeout (1/0/0).|
|Ledger and parser limits|2|0|0|2,000 steps, seed 290, leap day. Integer totals, 0, 1 sen, negative input, maximum and above.|
|Safety|7|5|0|Empty, truncated, newer, duplicate, negative, 16 MB malformed, valid over existing, four withheld cases, queued refusal.|
|Pay bill and Spendee files|0|3|0|Injected failure and two withheld cases.|
|Import and restore refusal|2|0|0|Pre-write failure, both memory and stored snapshots unchanged.|
|SQLite interruption|1|0|0|SIGKILL to a separate SQLite writer mid-transaction, ten original rows intact. No device power failure.|
|Historical fixture creation|4|0|0|One fixture per requested tag.|
|Database and backup upgrades|8|0|0|Each source wrote both. Checked decoded fields, wallet, leap-day spend and budget.|
|Import helpers|1|2|0|Decimal comma passed. Same two defects as the Spendee files.|
|Scale|3|0|0|Three data sizes, record counts and backup decoding checked.|
|Controller and palette checks|2|0|0|Chat, New Year, 36 categories, emoji and RTL names. Five colour roles × 14 themes checked against 4.5:1.|
|Family additions|3|0|0|Two mixed-language phones, six concurrent clients, two conflicting budgets with a restart and a backlog.|
|Theme sweep|1|0|0|One 320×568 screen with a long Arabic/emoji label across 14 themes.|
|Malay layout sweep|1|2|0|1024×768 passed. 320×568 at 200% overflowed. 568×320 could not find All categories.|
|Accessibility and input|4|2|0|Two label checks, keyboard send and double tap across midnight passed. Two Android target checks failed.|
|Browser scenarios|7|1|0|Online render, tab lock, takeover, warm offline, reconnect, interrupted slow reload and expected cold offline refusal. Offline after only one visit failed.|

**Isolation note.** The temporary config made the injected test project equal to the default. Debug builds then disabled reports and analytics at `lib/data/bug_report.dart:69` and `lib/data/usage.dart:52`. For these suites only, under flutter test, I gave the disabled default a different fictitious ID. Injected clients still used demo-budget locally. The resulting passing checks and isolated capacity rerun are separate from the raw totals. The first analysis included QA scripts, so I repeated it in the clean copy. An early ledger harness called a method documented for non-spends. I corrected the harness to edit spends via spend(edit: ...) before measuring. Neither issue is counted as an app defect.

**Regression coverage.** The repository suites exercise setup, guide, tips, Chat and Grid, adding, editing, removal, undo, unsaved work, categories and colours, budgets, wallet calendars and transfers, Pay later and Pay bill, income, loans, Owed, jars, bills, recap, History, search, family, reactions, automatic backup, backup files, Spendee and Money Manager imports, questions, reports, analytics, appearance, languages, Android update logic, legal and About screens and erase. These were automated cases. The History test emitted a tap warning at `test/history_test.dart:307`. Verify the intended target before relying on that interaction. The baseline does not establish physical phone or complete visual coverage.

### Performance on this machine

One debug Flutter test sample per size, generated at ten entries per day for 365 days per year, concurrent workload. Times in ms rounded, RSS in MiB for the whole test process. Load means opening a native SQLite store and loading the controller. Chat means computing mySpends. Search matched every synthetic label. Save includes one income write. Backup means JSON encoding. These are not screen launch times, frame rates or production benchmarks.

|Rows|Load|Chat list|History|Save|Backup|RSS|
|---:|---:|---:|---:|---:|---:|---:|
|3,650|384|22|80|34|128|200|
|18,250|674|23|83|25|288|222|
|36,500|1,365|99|195|115|679|249|

The six-client run took 3,631 ms including local changes and sync. Two clients with conflicting edits and 365 queued spends plus one other spend converged in 7,078 ms. Both showed 367 sen spent and 78,533 left. This was a local emulator. I did not benchmark family sync at all three history sizes.

## Findings, highest impact first

**BT-05 · High · Reproduced.** With 5000 sen in Bank and 1000 owed, pay 1100 assigning 100 to Fun. Refuse the second storage write. Expect unchanged records or the entire payment. The saved state is Bank 5000, owed 1100, Fun spent 100. There is a warning, but the user now owes more. Commit both entries in one transaction and undo together. Medium. lib/ui/owed.dart 392, lib/data/controller.dart 407–421. See alone-Pay bill atomic.log.

**BT-02 · High · Reproduced.** Queue 10 and 20 sen income, simulate the first write failing once, then wait for both. Expect a warning and the 20 sen that's on disk. The warning appears but the live model shows zero. Retrying the second entry could duplicate it. Reconcile after all pending writes or replay the queue. Medium. lib/data/controller.dart 228–245. See retry-refusal and next save.log.

**BT-08 · Medium · Reproduced.** In a fresh Chromium profile open once online and wait for the screen. Go offline and reload. The app should reopen. Instead navigation failed twice in independent profiles. Cached files included fonts and SQLite but no index. A second online load before going offline worked. Cache a complete version during installation and show offline readiness. Medium. web/flutter_bootstrap.js 31 and web/offline.js 5–22. See network.log, single.log and browser.log.

**BT-09 · Medium · Reproduced.** Malay at 320×568, 200% text. Open Tabung with RM800 saved towards RM2000. The money and goal should fit. The column overflowed 67 pixels. Give the text more room or place below the drawing. Small. lib/ui/savings.dart 313–321. See trace320.log.

**BT-10 · Low · Reproduced.** Run Flutter's Android tap target check at 320×568 before setup and on the empty Chat home. Expected at least 48×48 logical pixels. Language and Restore measured 44 high. Chat, Wallets, Owed, Savings, Settings and All categories were 44 high. Add with details was 46 square. These targets are harder to hit, especially with limited dexterity. Enlarge the interactive bounds. Small. lib/ui/start.dart 76–104, widgets.dart 128–141, app.dart 531–553, home.dart 1124–1135 and 1258. Evidence in targetfalse.log and targettrue.log.

**BT-11 · Low · Reproduced.** In Malay at 568×320 return to Chat after setup and try to open Semua kategori. The portrait path should remain discoverable. Neither the initial test nor the separate retry found the action. lib/ui/home.dart 787–790 omits it below 300 available logical pixels. People may need to rotate to use that shortcut. Other paths may remain. Provide an overflow menu or compact action. Small. See trace568.log and layout.sh.

## Suggested order

**Quick wins.** Reject invalid dates and grouping, enlarge tap targets, and place the savings figures below the jar when needed. Add the malformed file cases and narrow layout runs to CI. Explain which entries saved after a storage error.

**Before Google Play.** Address the first five priorities. Add injected failures at every write boundary for Pay bill, Undo, import and restore. Show a preview with counts, dates and totals before replacing a ledger. Provide a recovery copy. Test real low storage, process death, upgrade, TalkBack, and the signed Android update flow. Use separate demo defaults in CI so report and analytics tests really run.

**Later.** Add a last successful sync indicator, pending-change count, accessible keyboard navigation tests, and repeatable release-mode benchmarks on a modest phone. Include several family history sizes and mixed-version fixtures.

**What works well.** Whole-sen calculations held up in the random run. A refused import and a refused file restore left both stored and visible records unchanged. All tested historical fixtures loaded. Tab exclusion and takeover worked. The two-client scenario kept private wallet names, balances and personal spends out of the shared model while recording the shared wallet deductions correctly. Existing tests cover many English and Malay screens.

**Limits.** No physical Android or iOS device, platform screen reader order, full keyboard navigation, every plural, visual review of every theme on every screen, real disk exhaustion, actual app kill during a write, OS clock/time-zone change, 24-hour invite expiry, multi-day offline wait, actual old-client interoperability, live web-version replacement, admin page or release signing. The network test imposed 1.2 s latency and a brief disconnection, with a cached copy. No sustained low-bandwidth trial. Upgrade data were small, and comparisons used the current decoder plus known expected values. Random operations used a single spending category, two wallets, one loan and one jar. The History comparison used matching spend totals. The independent model did not drive every UI screen. No universal claim about privacy or data loss follows from these cases.

## Commands and artifacts

Public scripts, reruns and representative logs are in tests.zip. See README.md there for working directories, emulator overrides and the order of setup. The checkout remained clean.

```sh
git fetch --tags origin '+refs/heads/*:refs/remotes/origin/*'
git checkout --detach 088ea587fc84f2df99a7dfd2f1e11b33031fd8b1
git clone --depth 1 --branch 3.38.5 https://github.com/flutter/flutter /tmp/flutter
bash /tmp/qa-report/prepare.sh
cd /tmp/bt29
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub -r expanded
cd firebase
npx -y firebase-tools@15.40.0 emulators:exec --project demo-budget "cd .. && flutter test --no-pub -r expanded"
# In the separate sanitized web copy
cd /tmp/btweb
flutter build web --no-pub --release --base-href /budget-tracker/ --no-web-resources-cdn --pwa-strategy=none --no-wasm-dry-run
# browser.py also enforces the production-name scan before navigating
python3 /tmp/qa-report/browser.py
python3 /tmp/qa-report/network.py
python3 /tmp/qa-report/single.py
```

In /tmp/harness the custom test command was `flutter test --no-pub -r expanded qa/NAME_test.dart` with ledger, safety, atomic, refuse, extras, edge, palettes, privacy, widget and layout. Extras and edge ran together. Widget used the QA name filter. The phones and backlog scripts inject new cases into temporary copies of the family suite. Failed custom checks were repeated by name. See old.sh for old fixtures, crash.py for the SQLite interruption, guards.sh for debug config isolation, and trace.sh for layout reruns.
