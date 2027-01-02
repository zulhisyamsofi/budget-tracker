# Budget Tracker

A simple budget app for one person or a family. Write what you spend, such as `Lunch 18`, and your
budgets answer.

**[Download for Android](https://github.com/zulhisyamsofi/budget-tracker/releases)** ·
**[Open the web app](https://zulhisyamsofi.github.io/budget-tracker/)**

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/screens/chat.png" width="250" alt="Home screen as a chat: spends are sent like messages and the Eating out budget replies with what is left"><br><b>Chat</b><br>Your budgets reply with what is left.</td>
    <td align="center" width="33%"><img src="docs/screens/categories.png" width="250" alt="All categories: one coloured card for each, with what is left of its budget"><br><b>Categories</b><br>Each in the colour you pick.</td>
    <td align="center" width="33%"><img src="docs/screens/family.png" width="250" alt="Family chat with spends from two people, each with an emoji reaction from the other"><br><b>Family</b><br>One budget, shared by all of you.</td>
  </tr>
</table>

## What it does

- **Budgets** for each month, with what is left and a reminder when one runs low.
  You start with no categories: add your own and pick their colours, or let the chat suggest one. Hold one to
  delete it. The six used most stay in front.
- **A recap** when each month ends, with what you spent and which budgets you kept.
- **History** of every month, with a search.
- **Bill reminders** for the bills you pay each month, recorded with one tap.
- **Wallets** for your bank accounts and cash, and moving money between them.
- **Pay later wallets** and credit cards: what you spend shows as owed until you pay it back.
- **More than spends in the chat:** write `Salary 5000`, `Lent Ali 50` or `Withdrew 200`, in English or
  Malay.
- **Just ask in the chat:** write `Undo`, `Change it to 20`, `New category Pets`, `Food budget 600` or
  `How much is left for food?`, and it does it or answers.
  It also knows the app: ask `How do I add a category?` or `Where is my history?`, and one tap takes you there.
- **A short walkthrough** in nine steps, with pretend money. Skip it, or play it again from Settings.
- **Questions and answers** in Settings, with a search. The chat answers the same questions.
- **Family sharing** without accounts. Each category and savings jar is Private or Shared. Members see
  what is spent in the shared ones, and who paid, never each other's wallets or anything private. React to
  each other's spends with any emoji.
- **Who owes who**, until the debt is paid.
- **Savings jars** that fill up as you pour money in.
- **Automatic backup**, if you turn it on: a locked copy online, and a code that brings everything back
  on a new phone.
- **Import (Beta)** of your records from Spendee or Money Manager.
- **Report a bug** in Settings, with a screenshot if you have one.
- **English or Malay**, for each phone, so a family can mix.
- **Your look**: any colour for your messages, the replies and the background, in light or dark.

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/screens/setup.png" width="250" alt="Setting up wallets: Maybank with 1,200, cash with 80 and SPayLater with 50 owed"><br><b>Easy start</b><br>Add your wallets one by one.</td>
    <td align="center" width="33%"><img src="docs/screens/undo.png" width="250" alt="Undo the spending, typed in the chat, which answers that it removed Lunch, RM 18"><br><b>Undo</b><br>Just ask, and it is gone.</td>
    <td align="center" width="33%"><img src="docs/screens/new-category.png" width="250" alt="The chat adds a category named Pets with RM 200 each month, then takes Pet food 30 from it"><br><b>New category</b><br>Make one without leaving the chat.</td>
  </tr>
</table>

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/screens/ask.png" width="250" alt="The chat asks which category to take Flowers 40 from, with a button for each one"><br><b>Not sure?</b><br>The chat asks you.</td>
    <td align="center" width="33%"><img src="docs/screens/owed.png" width="250" alt="Debts: Farid owes you, and you owe Dan and a pay later wallet"><br><b>Owed</b><br>Tap when a debt is paid.</td>
    <td align="center" width="33%"><img src="docs/screens/jar.png" width="250" alt="A savings jar for a Langkawi trip, filled to RM 1,800 of 3,000"><br><b>Savings</b><br>Watch the jar fill up.</td>
  </tr>
</table>

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/screens/recap.png" width="250" alt="December recap: RM 3,210 spent, RM 670 under plan, 5 of 6 budgets kept"><br><b>Recap</b><br>See which budgets you kept.</td>
    <td align="center" width="33%"><img src="docs/screens/bills.png" width="250" alt="The chat lists the bills still to pay, with Claude just paid and Rent left"><br><b>Bills</b><br>Tap one when you have paid it.</td>
    <td align="center" width="33%"><img src="docs/screens/history.png" width="250" alt="History of January: spends by day, with a search box and a button for each category"><br><b>History</b><br>Tap the big number to look back.</td>
  </tr>
</table>

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/screens/chat-dark.png" width="250" alt="The chat home screen in dark mode"><br><b>Chat, dark</b><br>Or let it follow your phone.</td>
    <td align="center" width="33%"><img src="docs/screens/malay.png" width="250" alt="The chat in Malay, answering spends such as Nasi lemak 8"><br><b>Bahasa Melayu</b><br>Switch language in Settings.</td>
    <td align="center" width="33%"><img src="docs/screens/appearance.png" width="250" alt="Appearance settings with light or dark, and a colour each for your messages, the replies and the background"><br><b>Appearance</b><br>Pick your own colours.</td>
  </tr>
</table>

The names and amounts in these pictures are made up.

## Get the app

- **Android:** download the newest `.apk` from
  [Releases](https://github.com/zulhisyamsofi/budget-tracker/releases) and open it. To update, install
  the new one over the old one. Do not uninstall first, because that removes your records.
- **iPhone:** open the [web app](https://zulhisyamsofi.github.io/budget-tracker/) in Safari, then
  Share, Add to Home Screen.

Your own records stay on the device, unless you turn on the automatic backup. Family records and the
backup are encrypted on the device before they are sent. Settings can also save a backup file, which is
not encrypted.

## Working on it

Flutter 3.38.5.

```sh
flutter pub get
flutter analyze
flutter test
```

`SHOTS=/some/folder flutter test test/app_test.dart` also saves a picture of each screen
(set `FLUTTER_ROOT` to see the icons).
`FILM=/some/folder flutter test test/motion_test.dart` saves every frame of the animations.

- `lib/data/`: money rules, storage and backup. Amounts are whole sen, and every balance is
  worked out from the list of entries, never stored.
  `money_parser.dart` reads money in, loans and moves from a chat message, before `spend_parser.dart`
  takes the rest as spends. These are always private.
  `order_parser.dart` comes before both and reads requests, such as `Undo that`, with word lists on the
  phone. `orders.dart` does them and keeps each with its answer and what it changed, so that it can be
  taken back. A new kind of request needs a line in `test/orders_test.dart`, also for messages that look
  like it but are spends.
  `guide.dart` has the answers to questions about the app, such as `How do I add a category?`, and the
  words that lead to each. A new answer needs a few ways to ask it in `test/guide_test.dart`, which also
  types every example that an answer gives.
  `ideas.dart` and `tips.dart` choose the question or the tip under the newest message: one a day, each once.
- `lib/ui/`: the screens. `palette.dart` works out every colour from the three that people pick.
  `motion.dart` holds the animations that every screen shares. All of them stop for someone who asked
  their phone for less motion.
- `lib/data/family/`: family sharing. Records are encrypted on the phone, then kept in Firebase.
  Each phone signs in anonymously. There are no accounts.
- `web/sqlite3.wasm` belongs to the `sqlite3` package version in `pubspec.lock`. Update both together.
- `tool/icons.py` draws the app icons.
- `tool/emoji.py` makes the font with the emojis the app uses, and the list and font of every emoji
  to react with. Run it after using a new one.

### Languages

The code holds the English texts: `tr('{name} added', {'name': name})`. `lib/data/malay.dart` has the
Malay for each. A test fails when one is missing, or when a name in braces differs. To add a language,
add a file like it, and a line in `lib/data/language.dart`. The language belongs to the phone, like the
colours. The usual categories and the first cash wallet are saved in English (`savedName`) and shown in
each person's language (`name`), so a family can mix languages. Never save or compare `name`.

### Automatic backup

`lib/data/cloud_backup.dart` sends a packed and encrypted copy a few seconds after the last change, and when
the app is left or opened again. The backup code is the only key, and is kept only on the device. It leads
to `backups/{id}` in Firestore, with up to seven copies in `copies`: one for each of the last days with
changes. After a restore the backup belongs to the new device, and the rules refuse the old one. The copy of
a family owner also holds their family recovery code.

### Analytics and admin page

`lib/data/usage.dart` counts phones, for the page in `web/admin/`, live at `/admin/` next to the web app.
Once a day a phone writes one record to `phones/{random number}`, without signing in, so it can't be
linked to a family or a backup. It is on by default, from the moment the
first wallets are set up. Settings, Analytics turns it off and deletes the record. Only release builds count. Anything new it sends must first be in the
privacy note, and in the rules, which refuse every other field.

Anyone can open the admin page, but only accounts listed in `admins` can read numbers. In the Firebase
console, once:

1. Authentication, Sign-in method: turn on Google.
2. Authentication, Settings, Authorised domains: add `zulhisyamsofi.github.io`.
3. Firestore, Rules: publish `firebase/firestore.rules`.
4. Sign in on the admin page. It shows the ID of the account. In Firestore, add a collection `admins`
   with a document that has this ID.

Anyone could send made-up counts, as with any count without accounts. They can't read or change others'.

### Bug reports

Settings, Report a bug puts a report in `reports/{00 to 99}` in Firestore, screenshot included, for the admin
page. The kinds of bugs and the limits are in `lib/data/bug_report.dart` and in `firebase/firestore.rules`.
When all 100 places are taken, new reports are refused until some are deleted on the admin page.

### Family sharing

What is private is in the `items` table and what is shared in `family`. They stay apart in storage, in
backups and online. Only the screens join them, in `joinBooks` (`lib/data/book.dart`). A private category
with the same id as a shared one has `~` before it there, which is never saved. My side of a shared spend,
with the wallet, is a private record with the same id. Everything that saves goes through `Controller._apply`,
which puts each record on its own side.

Members can have different versions of the app. A record that a version can't read is skipped with a
message, and fetched after the update (`Family.behind`). So give a new kind of record a new table or
`Kind` name, and never change what an existing field means. A record that changes no amount, such as a
reaction, is an "extra" (`Family._extra`): older versions pass it by without a message.

`firebase/firestore.rules` decides who may read and write. After a change, paste it into the Firebase
console (Firestore Database, Rules, Publish). The project's web `apiKey` and `projectId` go in
`lib/data/family/config.dart`. They are public by design. Never add a service account key.

The family tests need the Firebase emulators and Java, and are skipped without them:

```sh
cd firebase
npx firebase-tools@15.40.0 emulators:exec --project demo-budget "cd .. && flutter test"
```

## Releasing

Raise `version` in `pubspec.yaml` and `appVersion` in `lib/data/version.dart` first. The number after
`+` must go up each time.

**Android.** The signing key is not in this repository. Copy `key.properties` into `android/`, with
`storeFile`, `storePassword` and `keyAlias`, then run `flutter build apk --release`. Always use the
same key: Android refuses an update signed with another one, and removing the app removes its records.
Then add the `.apk` to a new release, tagged with the version, such as `v0.6.0`. Android phones
look there when the app is opened, at most once an hour, and offer a newer version. They need exactly
that kind of tag. This request says nothing about the person or their records.

**Web.** `.github/workflows/web.yml` tests each push to `main`. While the repository is public, it
also publishes to GitHub Pages (Settings, Pages, Source: GitHub Actions).

## Legal notes

[Privacy, disclaimer and copyright](https://zulhisyamsofi.github.io/budget-tracker/privacy.html). The app
is free and comes as it is, with no guarantees. The code can be read here but is not open source: see
[LICENSE](LICENSE). The words are in `lib/data/legal.dart` and `web/privacy.html`; change both together.
