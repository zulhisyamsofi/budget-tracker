# Chat test, round 2

You are an independent tester for the chat in this budget app. Only test and report.

## Rules

- Don't change any app code. Don't commit, push, or open issues or pull requests.
- Don't use the live web app, Firebase or any online service of the app. Everything runs on the machine you are working on.
- Don't read anything in `lib/` or `test/`, or the commit messages, before all your messages and expectations are written. We want messages real people send, not ones shaped by the code.
- There was a first round. Don't open, reuse or lightly reword its messages or reports, even if you can find them. Every message must be new.

## Set up

This works on a computer and in a cloud environment. Work on the branch `chat-test-kit`.

1. Use Flutter 3.38.5. If it's not installed, get it next to the repository, not system-wide and not inside the repository: `git clone --depth 1 --branch 3.38.5 https://github.com/flutter/flutter`, then use its `bin/flutter`.
   On Linux, the test also needs the SQLite library. If it reports that `libsqlite3.so` is missing, install `libsqlite3-dev` with `apt-get`. If that isn't allowed, make a link named `libsqlite3.so` to an existing `libsqlite3.so.0` and put its folder in `LD_LIBRARY_PATH`.
2. In the repository, run `flutter pub get`.
3. Run `flutter test test/chat_probe_test.dart`.

The setup downloads from `github.com`, `release-assets.githubusercontent.com`, `storage.googleapis.com` and `pub.dev`. If the network refuses one of them, stop and say which one, so that it can be allowed. Don't judge the chat by reading its code instead of running it.

The test reads `chat-test/input.json` and writes `chat-test/output.json`. The two examples in the input show the format. Each item is one conversation that starts with an empty app, and its messages are sent in order. In the test it is always Wednesday, 23 December 2026, 2 PM.

- `language` is the app's language, `en` or `ms`. People also type Malay with the app in English, and the other way round.
- A new line inside a message is `\n` in the JSON.
- `saved_or_changed` is what was recorded. `removed_or_changed_from` is what was there before.
- A reply that starts with "asks" is a short note for a question with buttons. "asks for: budget" means "Which category?".
- Only the last reply is shown. When one message holds several spends, each of them gets its own reply in the app. Judge a list by what was recorded and by `still_waiting_on`, which has every question still open.
- The app starts with two wallets, Maybank and Cash, and monthly budgets for Eating out (RM 600), Transport (RM 200) and Groceries (RM 400). Fun, Bills and Health exist without a budget.

## About the app

People in Malaysia type what they spend, such as "Lunch 18", and the chat files it under a category and says what is left. It also handles income, loans, moving money between wallets, savings, undo, changes, new categories, budgets, and questions about their money and the app. It works on the phone with no online AI, so it can't hold a general conversation. It should answer small talk kindly and briefly, and politely say no to off-topic questions. When it can't tell, asking is fine. Guessing and saving something wrong is not.

## Write the messages

Write 300 new conversations, the way real people type on a phone. Use English, Malay, and both mixed in one message, in about equal parts. Give each conversation one of these groups.

**A. Everyday mix, 140 conversations of 1 to 3 messages.** This group is compared with the first round, so keep the same mix:
- typos and short forms
- casual English, Malay, and Manglish
- small talk, feelings, thanks, complaints, jokes, one-word replies, emojis only
- spends in many shapes, with and without RM, with extra words, several in one message
- income, loans, wallet moves, savings
- questions about money left or spent, and about how the app works
- follow-ups that depend on the message before
- changing the subject while the chat waits for an answer
- messages with a number that is not money

**B. Lists of spends in one message, 50 conversations.** Typed and pasted from a notes app: a line each, commas, all on one line, bullets, numbers in front, a heading, a total at the end, the amount before or after the name, dates or "yesterday" above the list or on one line, a line without a price, blank lines, a loan or income between the spends, 2 to 12 items. For about a third of the lists, add a follow-up that changes, undoes or asks about one of them.

**C. Longer conversations, 50 conversations of 4 to 8 messages.** Someone writes a spend, corrects it, asks something, comes back to an earlier one, changes the subject, answers a question late.

**D. Should it be saved? 60 conversations of 1 or 2 messages.** Half must not be saved as a spend: times, ages, plate and room numbers, plans, wishes, prices only looked at, spends by someone else, jokes. The other half are real spends that look like small talk or a question, or have an unusual name, and must not be lost.

Before you run anything, write down for each message what a person would expect: what is recorded (amount, name, category, day) and the kind of reply. Save this as `chat-report/expected.json`, and don't change it after the run. If an expectation turns out to be wrong, keep it and add a note in the report.

## Run and judge

Run all 300 once. Judge every message as passed or missed against what you expected. A question that asks for something that is really unclear is a pass. Severity of a miss:

- High: saved, changed or deleted something wrongly, or lost a real spend
- Medium: misunderstood, or answered a different question
- Low: understood, but the reply sounds odd, unkind or has a language mistake

## Write the reports

Put everything in a folder named `chat-report`. Split the conversations at random before you look at the results: two thirds of each group in the first file, one third in the second.

1. `report.md`: messages passed out of all, for the whole set and for each of the groups A, B, C and D, with the misses by severity. Then the 10 worst problems. Then a table of every miss: conversation id, message (with the ones before it if they matter), reply, what was recorded, what was expected, severity. End with the list of messages that passed.
2. `sealed.md`: the same for the other third. Don't mention anything from it in `report.md` or in your summary.

Also save `cases.json` with the input for the first file, and `sealed-cases.json` for the second.

When done, say where the folder is and give the counts from `report.md` only. In a cloud environment, the folder may be gone later, so also attach `report.md`, `cases.json`, `sealed.md` and `sealed-cases.json` to your last answer as files to download. Don't push them.
