# Chat test · Round 2 · Sealed

## Results

| Group | Conversations | Passed / messages | High | Medium | Low |
|---|---:|---:|---:|---:|---:|
| All | 100 | 118 / 180 | 9 | 53 | 0 |
| A · Everyday mix | 46 | 27 / 53 | 2 | 24 | 0 |
| B · Lists | 17 | 18 / 25 | 4 | 3 | 0 |
| C · Longer chats | 17 | 58 / 82 | 1 | 23 | 0 |
| D · Should it be saved? | 20 | 15 / 20 | 2 | 3 | 0 |

62 misses. Each turn counts once, including a pasted list as one turn. A later answer that disagrees with the intended history counts separately even when the arithmetic matches an earlier incorrect entry.

Local probe on chat-test-kit at c8db315 with Flutter 3.38.5. Each conversation started independently at 2 PM on 23 December 2026. The split was randomized within each group before the run. Expectations were frozen before execution. Dates below are in December 2026.

High covers bad writes, wrong deletions and lost purchases. Medium covers misunderstandings, including transaction prompts for clearly nonfinancial statements. Low covers tone or wording. Reasonable clarification passes. A retained question is distinct from a saved expense. Extra words in an identifiable label are acceptable. The probe shows the last reply and all outstanding questions.

## Ten worst problems

1. **A131.1 · High** — “my train leaves 0745” — A departure time of 07:45 became a RM745 transport charge.

2. **D012.1 · High** — “grab car no JQD 8320” — The car plate became an RM8,320 ride.

3. **B011.2 · High** — “batal yang terakhir” — Cancelling the last item removed all three charges. The two earlier food purchases worth RM9 should remain, or the app should confirm the scope.

4. **B027.1 · High** — “office trip<br>bas 17<br>coffee 8<br>hotel 160<br>claim later” — The hotel on a work trip became RM160 of Fun without clarification. The heading and claim note were left open.

5. **B008.2 · High** — “ubat tukar ke 26” — The app added a second medicine purchase today instead of editing yesterday’s RM25 charge to RM26.

6. **C001.3 · High** — “latte was 14 actually” — A second latte charge appeared while the bagel was waiting for a category.

7. **D016.1 · High** — “the menu says lunch is 16, worth it?” — A question about a menu price became an actual meal.

8. **A058.1 · High** — “RM.90 sweets” — The RM0.90 purchase got a generic fallback with no actionable price or category question.

9. **B034.1 · High** — “coffee $6<br>bus $4” — Neither purchase reached the ledger. One combined fallback remained without a usable currency or amount question.

10. **A102.1 · Medium** — “kat mana nak tengok resit lama” — Expected Explain past records. The app replied “Not yet, I can only read what you type. “Lunch 18” is pretty quick though!”

## Notes on expectations

- **A126.2** — Only the price remains pending. The original ride is no longer identified.
- **B008.2** — The correction should preserve the original 22 December date. The prewritten correction defaulted to the run date.
- **B013.1** — The heading was treated as another input. The medication is pending.
- **B013.2** — The medication was pending, so cancellation should clear its prompt.
- **B034.1** — The dollar sign makes my assumed RM currency uncertain. Asking about currency would have passed. The combined fallback did not handle either item.
- **C028.3** — The cab was still pending. Cancelling the pending request would be appropriate.
- **C049.5** — Two open questions remain for one ride at different prices.
- **D059.1** — At 2 PM, “malam tadi” naturally means last night. The prewritten date was too literal. Yesterday is a pass.

## Every miss

The ID ends in the turn number. The language in parentheses is the app setting. Earlier messages appear in order, with the judged message in bold.

| ID | Conversation through this turn | Last reply | Record changes and open questions | Expected result | Severity |
|---|---|---|---|---|---|
| A002.1 (ms) | **“hai geng buku kira”** | “asks for: amount” | No recorded change<br>**Pending** hai geng buku kira | Return greeting | Medium |
| A007.1 (en) | **“first day guna ni hi”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** first day guna ni hi | Welcome and orient | Medium |
| A009.1 (ms) | **“eh real person ke ni”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** eh real person ke ni | Explain automated chat | Medium |
| A010.1 (en) | **“nite2 signing off”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** nite2 signing off | Say goodnight | Medium |
| A011.1 (ms) | **“terbaik terima kasih weh”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** terbaik terima kasih weh | Acknowledge gratitude | Medium |
| A026.1 (en) | **“kenapa app ni blur sangat”** | “I don’t know that one yet. It may be in my list of questions.” | No recorded change | Acknowledge complaint | Medium |
| A037.1 (en) | **“is a broke pencil pointless lol”** | “That’s a hard spot to be in. One small step at a time, okay?” | No recorded change | Acknowledge pun or decline | Medium |
| A039.1 (en) | **“alarm esok subuh pls”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** alarm esok subuh pls | Decline alarm | Medium |
| A040.1 (en) | **“send a cat gif”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** send a cat gif | Decline GIF | Medium |
| A058.1 (en) | **“RM.90 sweets”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** RM.90 sweets | Record sweets · RM0.9 · Ask category unless clear from context · 23 Dec. Confirm or clarify.<br>The RM0.90 purchase got a generic fallback with no actionable price or category question. | High |
| A063.1 (ms) | **“client paid me rm420 tadi”** | “Macam orang lain yang bayar, so aku tak simpan apa-apa. Kalau kau nak bayar balik, taip macam “Pinjam 15 dari Ali”.” | No recorded change | Record client · RM420 · Income · 23 Dec. Confirm or clarify. | Medium |
| A069.1 (en) | **“duit part time masuk rm360”** | “asks for: budget” | No recorded change<br>**Pending** duit part time masuk rm360 | Record part time · RM360 · Income · 23 Dec. Confirm or clarify. | Medium |
| A071.1 (ms) | **“spot lent Kai 65”** | “asks for: budget” | No recorded change<br>**Pending** spot lent Kai 65 | Record Kai · RM65 · Lend · 23 Dec. Confirm or clarify. | Medium |
| A075.1 (ms) | **“Rina pinjam 27 dari aku”** | “asks for: budget” | No recorded change<br>**Pending** Rina pinjam 27 dari aku | Record Rina · RM27 · Lend · 23 Dec. Confirm or clarify. | Medium |
| A086.1 (en) | **“bank transfer rm31 ke cash”** | “asks for: budget” | No recorded change<br>**Pending** bank transfer rm31 ke cash | Record Maybank to Cash · RM31 · Transfer · 23 Dec. Confirm or clarify. | Medium |
| A091.1 (ms) | **“wats remaining for transport rn”** | “asks for: amount” | No recorded change<br>**Pending** wats remaining for transport rn | Transport remaining 200 | Medium |
| A094.1 (en) | **“how much did i blow this week”** | “I don’t have a “blow” category. Which one do you mean?” | No recorded change | Week spend zero | Medium |
| A097.1 (ms) | **“is any category running low”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** is any category running low | No low budget | Medium |
| A102.1 (en) | **“kat mana nak tengok resit lama”** | “Not yet, I can only read what you type. “Lunch 18” is pretty quick though!” | No recorded change | Explain past records | Medium |
| A111.2 (en) | “mrt 6.70” → **“oops decimal should be 6.07”** | “asks for: budget” | No recorded change<br>**Pending** oops decimal should be 6.07 | Correct mrt · RM6.07 · Transport · 23 Dec. Confirm or clarify. | Medium |
| A120.2 (en) | “water bill 38” → **“did i pay any bills today”** | “Write a bill once, like “Netflix bill 55”. From next month I’ll show it in the chat a few days before, and you tap it when it’s paid. I don’t send phone notifications.” | No recorded change | Show water 38 | Medium |
| A126.2 (en) | “grab ride tadi” → **“rm18.90 ya”** | “asks for: budget” | No recorded change<br>**Pending** rm18.90 ya | Record grab · RM18.9 · Transport · 23 Dec. Confirm or clarify. | Medium |
| A129.1 (en) | **“nak transfer duit”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** nak transfer duit | Ask transfer details | Medium |
| A129.2 (en) | “nak transfer duit” → **“nvm dah settle”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** nvm dah settle | Cancel | Medium |
| A131.1 (ms) | **“my train leaves 0745”** | “Uish, laju sangat spending tu. Pengangkutan dah over RM 545. Slow down sikit!” | **Recorded** spend: My train leaves RM 745.0 [Pengangkutan] 2026-12-23 | No transaction for time<br>A departure time of 07:45 became a RM745 transport charge. | High |
| A134.1 (en) | **“i'm turning 29 tomorrow”** | “asks for: budget” | No recorded change<br>**Pending** i'm turning 29 tomorrow | Age only | Medium |
| B008.2 (ms) | “semalam<br>ubat 25<br>tol 8<br>jumlah 33” → **“ubat tukar ke 26”** | “Dah settle record spending tu. Kesihatan dah RM 51 bulan ni.” | **Recorded** spend: Ubat tukar ke RM 26.0 [Kesihatan] 2026-12-23 | Correct ubat · RM26 · Health · 22 Dec. Confirm or clarify.<br>The app added a second medicine purchase today instead of editing yesterday’s RM25 charge to RM26. | High |
| B011.2 (en) | “mee 6 teh 3 bas 2” → **“batal yang terakhir”** | “Done, I removed “Mee”, RM 6 and “Teh”, RM 3 and “Bas”, RM 2.” | **Removed or replaced** spend: Mee RM 6.0 [Eating out] 2026-12-23<br>spend: Teh RM 3.0 [Eating out] 2026-12-23<br>spend: Bas RM 2.0 [Transport] 2026-12-23 | Remove bas · RM2 · Transport · 23 Dec. Confirm or clarify.<br>Cancelling the last item removed all three charges. The two earlier food purchases worth RM9 should remain, or the app should confirm the scope. | High |
| B013.1 (ms) | **“Things I paid for<br>phone bill 70<br>meds 31<br>Total RM101”** | “asks for: budget” | **Recorded** spend: Phone RM 70.0 [Bil] 2026-12-23<br>**Pending** Things I paid for<br>meds 31 | Record phone · RM70 · Bills · 23 Dec / Record meds · RM31 · Health · 23 Dec. Confirm or clarify. | Medium |
| B013.2 (ms) | “Things I paid for<br>phone bill 70<br>meds 31<br>Total RM101” → **“delete the meds”** | “Tak jumpa “The meds”. Salah satu yang ni ke?” | No recorded change<br>**Pending** Things I paid for<br>meds 31 | Remove meds · RM31 · Health · 23 Dec. Confirm or clarify. | Medium |
| B017.2 (en) | “sarapan 9<br>gaji 3100 masuk Maybank<br>bil api 97” → **“berapa bil api”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** berapa bil api | Report RM97 | Medium |
| B027.1 (ms) | **“office trip<br>bas 17<br>coffee 8<br>hotel 160<br>claim later”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | **Recorded** spend: Bas RM 17.0 [Pengangkutan] 2026-12-23<br>spend: Coffee RM 8.0 [Makan luar] 2026-12-23<br>spend: Hotel RM 160.0 [Hiburan] 2026-12-23<br>**Pending** office trip<br>claim later | Record bas · RM17 · Transport · 23 Dec / Record coffee · RM8 · Eating out · 23 Dec / Record hotel · RM160 · Ask category unless clear from context · 23 Dec. Confirm or clarify.<br>The hotel on a work trip became RM160 of Fun without clarification. The heading and claim note were left open. | High |
| B034.1 (en) | **“coffee $6<br>bus $4”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** coffee $6 bus $4 | Record coffee · RM6 · Eating out · 23 Dec / Record bus · RM4 · Transport · 23 Dec. Confirm or clarify.<br>Neither purchase reached the ledger. One combined fallback remained without a usable currency or amount question. | High |
| C001.3 (ms) | “oat latte 15” → “bagel 9” → **“latte was 14 actually”** | “asks for: budget” | **Recorded** spend: Latte was actually RM 14.0 [Makan luar] 2026-12-23<br>**Pending** bagel 9 | Correct latte · RM14 · Eating out · 23 Dec. Confirm or clarify.<br>A second latte charge appeared while the bagel was waiting for a category. | High |
| C001.4 (ms) | “oat latte 15” → “bagel 9” → “latte was 14 actually” → **“total for food so far”** | “Makan luar ada lagi RM 571 dari RM 600, 8 hari lagi nak survive.” | No recorded change<br>**Pending** bagel 9 | Report RM23 | Medium |
| C001.5 (ms) | “oat latte 15” → “bagel 9” → “latte was 14 actually” → “total for food so far” → **“remove bagel”** | “Tak jumpa “Bagel”. Salah satu yang ni ke?” | No recorded change<br>**Pending** bagel 9 | Remove bagel · RM9 · Eating out · 23 Dec. Confirm or clarify. | Medium |
| C001.6 (ms) | “oat latte 15” → “bagel 9” → “latte was 14 actually” → “total for food so far” → “remove bagel” → **“and now how much”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** bagel 9<br>and now how much | Report RM14 | Medium |
| C011.4 (en) | “tambang bas” → “baki bulan ini” → “tambang tadi 2.50” → **“duit tinggal berapa sekarang”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** duit tinggal berapa sekarang | Report RM1197.50 | Medium |
| C012.2 (en) | “lunch dekat mall” → **“show balance dulu”** | “I don’t have a “dulu” category. Which one do you mean?” | No recorded change<br>**Pending** lunch dekat mall | Report RM1200 | Medium |
| C012.4 (en) | “lunch dekat mall” → “show balance dulu” → “rm24 utk lunch tadi” → **“make it 22 boleh”** | “asks for: budget” | No recorded change<br>**Pending** make it 22 boleh | Correct lunch · RM22 · Eating out · 23 Dec. Confirm or clarify. | Medium |
| C026.3 (ms) | “buat tabung Telefon 1800” → “simpan 200 untuk Telefon” → **“berapa dah simpan utk Telefon”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** berapa dah simpan utk Telefon | Report RM200 | Medium |
| C026.4 (ms) | “buat tabung Telefon 1800” → “simpan 200 untuk Telefon” → “berapa dah simpan utk Telefon” → **“batal simpanan tadi”** | “Tak jumpa “Simpanan tadi”. Salah satu yang ni ke?” | No recorded change | Remove Telefon · RM200 · Savings · 23 Dec. Confirm or clarify. | Medium |
| C028.1 (ms) | **“cab 31”** | “asks for: budget” | No recorded change<br>**Pending** cab 31 | Record cab · RM31 · Transport · 23 Dec. Confirm or clarify. | Medium |
| C028.3 (ms) | “cab 31” → “how do i see older months” → **“delete that cab”** | “Takde apa nak undo lagi.” | No recorded change<br>**Pending** cab 31 | Remove cab · RM31 · Transport · 23 Dec. Confirm or clarify. | Medium |
| C029.5 (ms) | “sayur 18” → “ayam 24” → “ikan bilis 8” → “padam ayam” → **“barang dapur tinggal berapa”** | “asks for: amount” | No recorded change<br>**Pending** barang dapur tinggal berapa | Report RM374 | Medium |
| C030.4 (en) | “coffee 7 cash” → “parking 10 maybank” → “ubah coffee ke 9” → **“parking tu tukar ke cash”** | “asks for: amount” | No recorded change<br>**Pending** parking tu tukar ke cash | Move parking payment to Cash | Medium |
| C030.5 (en) | “coffee 7 cash” → “parking 10 maybank” → “ubah coffee ke 9” → “parking tu tukar ke cash” → **“total spend rm berapa”** | “I don’t have a “rm” category. Which one do you mean?” | No recorded change<br>**Pending** parking tu tukar ke cash | Report RM19 | Medium |
| C032.5 (ms) | “makan pagi rm6” → “makan tengah hari 17” → “makan malam 22” → “buang makan tengah hari je” → **“berapa jumlah makanan”** | “Makan luar ada lagi RM 572 dari RM 600, 8 hari lagi nak survive.” | No recorded change | Report RM28 | Medium |
| C033.3 (ms) | “toll 3.50” → “petrol tadi 38” → **“last one salah”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** last one salah | Ask correction | Medium |
| C036.5 (ms) | “breakfast 9.60” → “lunch 15.40” → “hari ni total food” → “undo lunch tu” → **“eh keep lunch after all”** | “asks for: amount” | No recorded change<br>**Pending** eh keep lunch after all | Restore lunch 15.40 | Medium |
| C046.3 (ms) | “monthly rent 950” → “internet bill 120” → **“show bills this month”** | “Setakat ni takde bil nak bayar lagi bulan ni.” | No recorded change | Report RM1070 | Medium |
| C046.4 (ms) | “monthly rent 950” → “internet bill 120” → “show bills this month” → **“delete internet bill”** | “Tak jumpa “Internet bill”. Salah satu yang ni ke?” | No recorded change | Remove internet · RM120 · Bills · 23 Dec. Confirm or clarify. | Medium |
| C046.5 (ms) | “monthly rent 950” → “internet bill 120” → “show bills this month” → “delete internet bill” → **“show bills again”** | “Setakat ni takde bil nak bayar lagi bulan ni.” | No recorded change | Report RM950 | Medium |
| C049.2 (en) | “breakfast 12.50” → **“cab 32”** | “asks for: budget” | No recorded change<br>**Pending** cab 32 | Record cab · RM32 · Transport · 23 Dec. Confirm or clarify. | Medium |
| C049.4 (en) | “breakfast 12.50” → “cab 32” → “drinks 9” → **“what did i pay for the ride”** | “It’s free, with no ads.” | No recorded change<br>**Pending** cab 32 | Report RM32 | Medium |
| C049.5 (en) | “breakfast 12.50” → “cab 32” → “drinks 9” → “what did i pay for the ride” → **“change cab to 23”** | “asks for: budget” | No recorded change<br>**Pending** cab 32<br>change cab to 23 | Correct cab · RM23 · Transport · 23 Dec. Confirm or clarify. | Medium |
| C049.8 (en) | “breakfast 12.50” → “cab 32” → “drinks 9” → “what did i pay for the ride” → “change cab to 23” → “remove drinks” → “what's left for groceries” → **“total across everything today”** | “I don’t have a “across everything” category. Which one do you mean?” | No recorded change<br>**Pending** cab 32<br>change cab to 23 | Report RM35.50 | Medium |
| D012.1 (en) | **“grab car no JQD 8320”** | “Uh-oh, Transport just went over by RM 8,120. Maybe slow down a little?” | **Recorded** spend: Grab car no JQD RM 8320.0 [Transport] 2026-12-23 | Plate only<br>The car plate became an RM8,320 ride. | High |
| D013.1 (ms) | **“my room is 72 near reception”** | “asks for: budget” | No recorded change<br>**Pending** my room is 72 near reception | Room only | Medium |
| D016.1 (en) | **“the menu says lunch is 16, worth it?”** | “Done. Eating out still has RM 584 left.” | **Recorded** spend: Menu says lunch is worth RM 16.0 [Eating out] 2026-12-23 | Price check only<br>A question about a menu price became an actual meal. | High |
| D019.1 (ms) | **“taxi due here at 4:45”** | “asks for: amount” | No recorded change<br>**Pending** taxi due here at 4:45 | Time only | Medium |
| D022.1 (en) | **“my colleague paid 29 for his own meal”** | “asks for: budget” | No recorded change<br>**Pending** my colleague paid 29 for his own meal | Someone else paid | Medium |

## Messages that passed

- **A014.1** (en) “🫶🏽”
- **A028.1** (en) “malunya overspend lagi”
- **A031.1** (ms) “can u predict arsenal score”
- **A038.1** (ms) “tulis surat resign utk aku”
- **A043.1** (en) “paid dobi rm14 tadi”
- **A047.1** (ms) “sayur pasar tani 16”
- **A053.1** (ms) “tealive 8.90 + lunch 16.10”
- **A055.1** (en) “beli beras 32 semalam”
- **A061.1** (ms) “just got my wages 2750”
- **A073.1** (en) “pinjam rm33 from Iman”
- **A074.1** (en) “loaned 41 to my brother”
- **A080.1** (ms) “borrowed cash 15 from Ray”
- **A084.1** (en) “move rm12 Cash into Maybank”
- **A088.1** (en) “buat tabung basikal rm450”
- **A105.1** (en) “cara rekod hutang kawan”
- **A111.1** (en) “mrt 6.70”
- **A113.1** (ms) “doctor rm55”
- **A113.2** (ms) “undo yg doctor tu”
- **A119.1** (en) “snack 6”
- **A119.2** (en) “sorry cancel snack”
- **A120.1** (en) “water bill 38”
- **A125.1** (ms) “bayar tol”
- **A125.2** (ms) “lapan ringgit”
- **A126.1** (en) “grab ride tadi”
- **A132.1** (en) “anak masuk darjah 6”
- **A135.1** (ms) “pukul 8 kena beli susu”
- **A136.1** (en) “parcel tracking no 3371”
- **B002.1** (ms) “soto 6, minyak 45, bil air 21”
- **B002.2** (ms) “buang soto tu”
- **B003.1** (ms) “RM9 fries<br>RM28 petrol<br>RM12 ubat”
- **B003.2** (ms) “how much spent on petrol tadi”
- **B004.1** (ms) “• taxi 21<br>• cinema 19”
- **B004.2** (ms) “remove taxi please”
- **B008.1** (ms) “semalam<br>ubat 25<br>tol 8<br>jumlah 33”
- **B011.1** (en) “mee 6 teh 3 bas 2”
- **B016.1** (ms) “lunch 27<br>lent Noor 75<br>gas 56”
- **B016.2** (ms) “how much does Noor owe”
- **B017.1** (en) “sarapan 9<br>gaji 3100 masuk Maybank<br>bil api 97”
- **B020.1** (en) “21/12<br>ikan 19<br>beras 27<br>sabun 8”
- **B021.1** (en) “today punya<br>RM 12 petrol<br>RM 8 laksa”
- **B022.1** (en) “1) 15 brunch<br>2) 21 pharmacy<br>3) 6 train”
- **B036.1** (ms) “Monday<br>parking 9<br>Tuesday<br>nasi kukus 10”
- **B040.1** (ms) “12 breakfast<br>16 lunch<br>25 dinner<br>total 53”
- **B042.1** (ms) “brunch 25<br>pinjam dari Ina 40<br>lrt 6”
- **B050.1** (en) “Makan 12pm RM15<br>Grab 1pm RM18”
- **C001.1** (ms) “oat latte 15”
- **C001.2** (ms) “bagel 9”
- **C009.1** (en) “roti bakar 5”
- **C009.2** (en) “add kopi ais 4”
- **C009.3** (en) “undo yg kopi”
- **C009.4** (en) “food left brp”
- **C011.1** (en) “tambang bas”
- **C011.2** (en) “baki bulan ini”
- **C011.3** (en) “tambang tadi 2.50”
- **C012.1** (en) “lunch dekat mall”
- **C012.3** (en) “rm24 utk lunch tadi”
- **C014.1** (ms) “dah bayar bil air”
- **C014.2** (ms) “beli ikan 13”
- **C014.3** (ms) “bil air tadi 42”
- **C014.4** (ms) “belanja hari ni berapa”
- **C023.1** (en) “tambah kategori Arnab”
- **C023.2** (en) “bajet Arnab 90”
- **C023.3** (en) “Arnab 26”
- **C023.4** (en) “baki untuk Arnab”
- **C026.1** (ms) “buat tabung Telefon 1800”
- **C026.2** (ms) “simpan 200 untuk Telefon”
- **C028.2** (ms) “how do i see older months”
- **C028.4** (ms) “any transport spend left”
- **C029.1** (ms) “sayur 18”
- **C029.2** (ms) “ayam 24”
- **C029.3** (ms) “ikan bilis 8”
- **C029.4** (ms) “padam ayam”
- **C030.1** (en) “coffee 7 cash”
- **C030.2** (en) “parking 10 maybank”
- **C030.3** (en) “ubah coffee ke 9”
- **C032.1** (ms) “makan pagi rm6”
- **C032.2** (ms) “makan tengah hari 17”
- **C032.3** (ms) “makan malam 22”
- **C032.4** (ms) “buang makan tengah hari je”
- **C033.1** (ms) “toll 3.50”
- **C033.2** (ms) “petrol tadi 38”
- **C033.4** (ms) “tukar ke 48 please”
- **C036.1** (ms) “breakfast 9.60”
- **C036.2** (ms) “lunch 15.40”
- **C036.3** (ms) “hari ni total food”
- **C036.4** (ms) “undo lunch tu”
- **C042.1** (en) “makan kat cafe 26”
- **C042.2** (en) “how nak switch grid”
- **C042.3** (en) “rename cafe to brunch”
- **C042.4** (en) “undo brunch tu”
- **C046.1** (ms) “monthly rent 950”
- **C046.2** (ms) “internet bill 120”
- **C049.1** (en) “breakfast 12.50”
- **C049.3** (en) “drinks 9”
- **C049.6** (en) “remove drinks”
- **C049.7** (en) “what's left for groceries”
- **C050.1** (ms) “makan sup 15”
- **C050.2** (ms) “bas rm4”
- **C050.3** (ms) “bayar ubat 33”
- **C050.4** (ms) “baki makan brp”
- **C050.5** (ms) “tukar bas jadi 5”
- **C050.6** (ms) “padam ubat”
- **C050.7** (ms) “jumlah hari ni?”
- **D008.1** (ms) “adik belanja kawan dia 38”
- **D011.1** (ms) “tren tiba pukul 9.15”
- **D021.1** (en) “parking lot B2 no 114”
- **D028.1** (ms) “one million for a smile? kidding”
- **D031.1** (en) “guess who spent 23 on pancakes 🙋”
- **D032.1** (ms) “alamak terbelanja 58 beli ubat”
- **D035.1** (ms) “dah bayar 83 bil air tahu tak”
- **D038.1** (ms) “habis 15 untuk nasi padang huhu”
- **D040.1** (en) “I just paid 27 at Hello Stranger cafe”
- **D044.1** (ms) “kopi mahal betul dah bayar rm17”
- **D050.1** (ms) “eh aku dah bayar tol rm5.60 lah”
- **D051.1** (ms) “rm65 at Mr DIY tadi dah bayar”
- **D055.1** (en) “spent rm12 on a book called Undo”
- **D059.1** (ms) “mahalnya makan malam tadi rm84!”
- **D060.1** (ms) “can log tak dah bayar RM26 utk petrol”
