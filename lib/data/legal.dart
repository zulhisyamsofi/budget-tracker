import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The notes about the app, in short sections. `web/privacy.html` shows the
/// same words at a public address, and a test compares them.
typedef Note = ({String title, String text});

const copyright = '© 2026 zulhisyamsofi. All rights reserved.';

const disclaimer = <Note>[
  (
    title: 'Free, and as it is',
    text:
        'Budget Tracker is a free personal project. It comes as it is, with '
        'no guarantee that it is free of mistakes, always works or suits your '
        'needs.',
  ),
  (
    title: 'Check what matters',
    text:
        'Amounts can be wrong and records can be lost. Compare important '
        'amounts with your bank, and keep a backup. A bill reminder is only a '
        'help, so keep track of due dates yourself.',
  ),
  (
    title: 'Not financial advice',
    text:
        'The app only adds up what you write. It is not connected to your '
        'bank and cannot move money.',
  ),
  (
    title: 'Responsibility',
    text:
        'As far as the law allows, the developer is not responsible for any '
        'loss that comes from using the app or not being able to use it, such '
        'as wrong amounts, lost records or missed bills. This does not take '
        'away rights that the law says you always have.',
  ),
];

const privacy = <Note>[
  (
    title: 'In short',
    text:
        'Your records stay on your device unless you turn on family sharing '
        'or automatic backup. There are no accounts or ads, and nothing is '
        'sold. The app sends anonymous analytics, which you can turn off.',
  ),
  (
    title: 'On your device',
    text:
        'Your wallets, spending, debts, savings and settings are kept here. '
        'The app does not add a lock of its own, so use the lock on your '
        'phone. A backup file that you save is not locked either.',
  ),
  (
    title: 'If you share or back up online',
    text:
        'Records are locked (encrypted) on your device before they are sent, '
        'and the developer does not have the key. They are kept with Google '
        'Firebase in Singapore. What is not locked: random IDs, who is an '
        'owner, which ID added a record, and the number, size and time of '
        'records.',
  ),
  (
    title: 'Analytics',
    text:
        'So that the developer knows how many people use the app, it sends '
        'Google Firebase a random number once a day, with the days it was '
        'opened, its version and language, the kind of device, whether family '
        'sharing and backup are on, and how many errors happened. Never your '
        'name, spending or messages. This is on by default. Turning it off in '
        'Settings, under Analytics, also deletes what was sent.',
  ),
  (
    title: 'What your family sees',
    text:
        'Your name in the family, your reactions, and the categories and '
        'savings you set to Shared, with their bills and spends. Never your '
        'wallets or anything private.',
  ),
  (
    title: 'Who else is contacted',
    text:
        'Sharing and backup use a hidden ID from Google, which handles it in '
        'the United States and keeps IP addresses for a few weeks. The '
        'Android app asks GitHub for new versions. The web app comes from '
        'GitHub, and gets some fonts from Google. Like any website, they can '
        'see your IP address and type of device. Your records are not sent to '
        'GitHub, and only locked ones go to Google.',
  ),
  (
    title: 'If you report a bug',
    text:
        'What you wrote, your screenshot, app version, language, layout and '
        'kind of phone go to Google Firebase. They are not locked, but only '
        'the developer can read them, until they are deleted.',
  ),
  (
    title: 'Deleting',
    text:
        'Erasing or removing the app clears this device only. To delete the '
        'online backup, turn off automatic backup first. If you leave a '
        'family, your family spends stay with the others. A spend you delete '
        'there stays online as a locked copy. When the last person leaves in '
        'the app, all the family’s records are deleted. A few random IDs can '
        'remain.',
  ),
  (
    title: 'Keep your codes',
    text:
        'The developer cannot open your records, find them for you or replace '
        'a lost code.',
  ),
  (
    title: 'Questions',
    text:
        'Ask at github.com/zulhisyamsofi/budget-tracker/issues. Everyone can '
        'read that page, so never post your codes, records or backup file.',
  ),
];

const rights = <Note>[
  (title: copyright, text: 'You may use the app for free for your own budget.'),
  (
    title: 'The code',
    text:
        'The code can be read on GitHub, but it is not open source. Please do '
        'not copy, change, share or sell it, or use it in another app, '
        'without written permission.',
  ),
  (
    title: 'Made by others',
    text:
        'Fonts, emojis and other parts made by other people keep their own '
        'licences. See Open-source licences.',
  ),
];

/// Adds the fonts and emojis to the list of licences. Flutter already lists
/// the packages.
void addLicences() => LicenseRegistry.addLicense(() async* {
  for (final (name, file) in const [
    ('Onest', 'assets/fonts/OFL.txt'),
    ('Noto Emoji', 'assets/fonts/NotoEmoji-OFL.txt'),
    ('Emojibase', 'assets/emoji/emojibase-LICENSE.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      name,
    ], await rootBundle.loadString(file, cache: false));
  }
});
