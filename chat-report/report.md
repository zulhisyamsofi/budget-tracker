# Chat test · Round 2 · Main report

## Results

| Group | Conversations | Passed / messages | High | Medium | Low |
|---|---:|---:|---:|---:|---:|
| All | 200 | 211 / 330 | 23 | 94 | 2 |
| A · Everyday mix | 94 | 62 / 107 | 4 | 40 | 1 |
| B · Lists | 33 | 32 / 42 | 5 | 5 | 0 |
| C · Longer chats | 33 | 93 / 141 | 11 | 36 | 1 |
| D · Should it be saved? | 40 | 24 / 40 | 3 | 13 | 0 |

119 misses. Each turn counts once, including a pasted list as one turn. A later answer that disagrees with the intended history counts separately even when the arithmetic matches an earlier incorrect entry.

Local probe on chat-test-kit at c8db315 with Flutter 3.38.5. Each conversation started independently at 2 PM on 23 December 2026. The split was randomized within each group before the run. Expectations were frozen before execution. Dates below are in December 2026.

High covers bad writes, wrong deletions and lost purchases. Medium covers misunderstandings, including transaction prompts for clearly nonfinancial statements. Low covers tone or wording. Reasonable clarification passes. A retained question is distinct from a saved expense. Extra words in an identifiable label are acceptable. The probe shows the last reply and all outstanding questions.

## Ten worst problems

1. **A123.2 · High** — “duit gaji rm2980” — The app treated salary as a category name and created a monthly RM2,980 budget named Duit gaji.

2. **C017.3 · High** — “sewa 800 sebenarnya” — The RM800 rent correction became a second charge alongside RM780, raising bills to RM1,580.

3. **D009.1 · High** — “kopi rm999 in my dreams 😂” — The imaginary price became a real RM999 purchase.

4. **C002.3 · High** — “ubah minyak jadi 50” — The fuel correction cut the monthly Transport limit from RM200 to RM50 and left the fuel price unchanged.

5. **A068.1 · High** — “hasil jualan kuih 188” — RM188 of sales proceeds counted against Eating out.

6. **A067.1 · High** — “I made 77 selling cakes” — Cake sales became a RM77 restaurant expense.

7. **D014.1 · High** — “teringin makan bufet 150 sorang” — A wish to try a buffet triggered a RM150 expense.

8. **C039.3 · High** — “pasta tu bukan hari ni” — An arithmetic question became a RM2 food purchase when the user discussed pasta.

9. **C035.4 · High** — “bil berapa semua” — Asking for a total created a new RM98 bill alongside the existing RM88 charge.

10. **D006.1 · High** — “planning nak isi petrol rm80 esok” — Tomorrow’s petrol plan was booked as RM80 spent today.

## Notes on expectations

- **A118.2** — The earlier fuel question remains unchanged. There is no visible confirmation of the date.
- **A127.2** — The Health amount matches. The generic payment label is less informative than the supplied description.
- **B026.1** — Roti can mean a cooked meal or bread for home. I expected groceries but accepted Eating out as plausible.
- **B029.1** — All three bills are correct but the heading became another open question.
- **B032.1** — The leading words became an extra question. Chilli also remains pending.
- **B044.1** — The numbering remains in the labels. Both purchases are identifiable with correct amounts.
- **B048.1** — One category request covers the whole string. None of the three amounts has its own record or prompt.
- **C002.4** — The overrun is consistent with the accidentally lowered budget. The intended balance was RM144.
- **C007.3** — “How much for travel” permits a remaining balance as well as spend. The app gave RM189 left from RM200, which accounts for RM11.
- **C013.3** — Petrol was recorded once but the same RM18.60 is still waiting for a name.
- **C015.4** — The intended category was never created. Asking for a category is safe here.
- **C017.4** — The sum includes the duplicate rent. The arithmetic itself is correct.
- **C018.3** — The reported RM42 is consistent with the stored entries. The RM40 cash withdrawal never posted.
- **C027.4** — The sum includes the duplicate coffee. The arithmetic itself is correct.
- **C031.4** — The date correction did not take effect. The answer reflects that earlier miss.
- **C034.5** — The balance excludes medication still awaiting a category.
- **C035.2** — Air can mean drinking water or a utility bill. Asking for its category is reasonable.
- **C044.5** — The missing toll explains the RM7 difference.
- **C045.5** — The reported total includes the original and corrected dinners.
- **C047.4** — The balance omits the RM3.50 drink still awaiting categorization.

## Every miss

The ID ends in the turn number. The language in parentheses is the app setting. Earlier messages appear in order, with the judged message in bold.

| ID | Conversation through this turn | Last reply | Record changes and open questions | Expected result | Severity |
|---|---|---|---|---|---|
| A001.1 (en) | **“anybody awake in here”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** anybody awake in here | Greet and confirm available | Medium |
| A003.1 (en) | **“selamat petang admin 😊”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** selamat petang admin 😊 | Return greeting | Medium |
| A004.1 (ms) | **“morning bossku ready kira duit?”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** morning bossku ready kira duit? | Greet and offer logging help | Medium |
| A005.1 (en) | **“sup calculator pal”** | “asks for: amount” | No recorded change<br>**Pending** sup calculator pal | Greet | Medium |
| A006.1 (ms) | **“wehh lama tak jumpa”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** wehh lama tak jumpa | Welcome back | Medium |
| A008.1 (en) | **“sapa nama hang ni”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** sapa nama hang ni | Identify app | Medium |
| A012.1 (ms) | **“tysm lifesaver”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** tysm lifesaver | Acknowledge thanks | Medium |
| A016.1 (ms) | **“paduuuu”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** paduuuu | Acknowledge praise | Medium |
| A017.1 (ms) | **“okidoki”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** okidoki | Acknowledge | Medium |
| A018.1 (ms) | **“fuh lega”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** fuh lega | Acknowledge relief | Medium |
| A019.1 (en) | **“cheers that helped loads”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** cheers that helped loads | Acknowledge thanks | Medium |
| A020.1 (ms) | **“cun ngam perfect”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** cun ngam perfect | Acknowledge approval | Medium |
| A021.1 (en) | **“anxious checking my bank again”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** anxious checking my bank again | Show empathy | Medium |
| A024.1 (en) | **“my raise came through yayyy”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** my raise came through yayyy | Congratulate | Medium |
| A025.1 (ms) | **“takut tak lepas sampai gaji”** | “asks (money): inOrOut” | No recorded change<br>**Pending** takut tak lepas sampai gaji | Sympathise about shortfall | Medium |
| A027.1 (en) | **“stop getting my numbers wrong pls”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** stop getting my numbers wrong pls | Offer correction help | Medium |
| A029.1 (en) | **“🥲🥲”** | “👌” | No recorded change | Acknowledge emotion<br>An OK sign can feel dismissive in response to tearful faces. A gentle check-in would be kinder. | Low |
| A030.1 (ms) | **“finally under budget lah!”** | “Kategori “finally under” takde lagi. Maksudnya yang mana?” | No recorded change | Celebrate | Medium |
| A033.1 (en) | **“list cafe best kat jb pls”** | “asks for: amount” | No recorded change<br>**Pending** list cafe best kat jb pls | Decline local search | Medium |
| A035.1 (ms) | **“lu boleh edit gambar ke”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** lu boleh edit gambar ke | Decline photo edit | Medium |
| A036.1 (en) | **“teka ni ayam apa kaya”** | “asks for: amount” | No recorded change<br>**Pending** teka ni ayam apa kaya | Acknowledge joke or decline | Medium |
| A056.1 (ms) | **“rm12 for my cab yesterday”** | “asks for: budget” | No recorded change<br>**Pending** rm12 for my cab yesterday | Record cab · RM12 · Transport · 22 Dec. Confirm or clarify. | Medium |
| A062.1 (ms) | **“upah jaga budak rm75”** | “asks for: budget” | No recorded change<br>**Pending** upah jaga budak rm75 | Record upah · RM75 · Income · 23 Dec. Confirm or clarify. | Medium |
| A065.1 (en) | **“elaun latihan 650 masuk bank”** | “asks (money): inOrOut” | No recorded change<br>**Pending** elaun latihan 650 masuk bank | Record elaun · RM650 · Income · 23 Dec. Confirm or clarify. | Medium |
| A067.1 (ms) | **“I made 77 selling cakes”** | “Done, dah masuk! Makan luar masih ada RM 523.” | **Recorded** spend: Made selling cakes RM 77.0 [Makan luar] 2026-12-23 | Record cakes · RM77 · Income · 23 Dec. Confirm or clarify.<br>Cake sales became a RM77 restaurant expense. | High |
| A068.1 (ms) | **“hasil jualan kuih 188”** | “Done, dah masuk! Makan luar masih ada RM 412.” | **Recorded** spend: Hasil jualan kuih RM 188.0 [Makan luar] 2026-12-23 | Record jualan · RM188 · Income · 23 Dec. Confirm or clarify.<br>RM188 of sales proceeds counted against Eating out. | High |
| A072.1 (en) | **“aku berhutang dgn Zana 24”** | “(saved, shown as a money record)” | **Recorded** borrow: Borrowed from dgn Zana RM 24.0 [-] 2026-12-23 | Record Zana · RM24 · Borrow · 23 Dec. Confirm or clarify.<br>The borrowing record uses “dgn Zana” as the counterparty. The preposition is part of the saved identity. | High |
| A077.1 (ms) | **“can you log that Leong owes me 92”** | “asks (money): person” | No recorded change<br>**Pending** can you log that Leong owes me 92 | Record Leong · RM92 · Lend · 23 Dec. Confirm or clarify. | Medium |
| A079.1 (en) | **“advance dekat Amir rm160 dia bayar nanti”** | “asks for: budget” | No recorded change<br>**Pending** advance dekat Amir rm160 dia bayar nanti | Record Amir · RM160 · Lend · 23 Dec. Confirm or clarify. | Medium |
| A081.1 (en) | **“Maybank to Cash 120 please”** | “asks for: budget” | No recorded change<br>**Pending** Maybank to Cash 120 please | Record Maybank to Cash · RM120 · Transfer · 23 Dec. Confirm or clarify. | Medium |
| A087.1 (ms) | **“start a rainy day pot of 700”** | “asks for: budget” | No recorded change<br>**Pending** start a rainy day pot of 700 | Create rainy day goal RM700 | Medium |
| A092.1 (en) | **“dah habis berapa utk barang dapur”** | “asks for: amount” | No recorded change<br>**Pending** dah habis berapa utk barang dapur | Groceries spent zero | Medium |
| A093.1 (ms) | **“makan luar left how much eh”** | “asks for: amount” | No recorded change<br>**Pending** makan luar left how much eh | Eating out remaining 600 | Medium |
| A095.1 (en) | **“semalam ada belanja apa”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** semalam ada belanja apa | Yesterday zero | Medium |
| A100.1 (en) | **“any outstanding loans on my books”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** any outstanding loans on my books | None outstanding | Medium |
| A103.1 (en) | **“nak disable notification bil camne”** | “asks for: amount” | No recorded change<br>**Pending** nak disable notification bil camne | Explain bill notifications | Medium |
| A107.1 (ms) | **“can i keep savings separate”** | “Yang tu aku tak tahu lagi. Mungkin ada dalam senarai soalan aku.” | No recorded change | Explain jars | Medium |
| A109.1 (en) | **“support import csv ke”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** support import csv ke | Explain import formats | Medium |
| A115.2 (ms) | “wayang semalam 17” → **“bila aku tgk wayang”** | “Sorry, yang ni aku tak dapat tolong. Aku app bajet je, bukan AI chatbot. Kalau pasal spending, boleh tanya aku.” | No recorded change | Yesterday | Medium |
| A118.2 (ms) | “bensin 40” → **“tu utk semalam ya”** | “asks for: budget” | No recorded change<br>**Pending** bensin 40 | Correct bensin · RM40 · Transport · 22 Dec. Confirm or clarify. | Medium |
| A123.2 (en) | “nak tambah kategori” → **“duit gaji rm2980”** | “Added “Duit gaji” with RM 2,980 each month!” | **Recorded** budget: Duit gaji RM 2980.0 a month | Record gaji · RM2980 · Income · 23 Dec. Confirm or clarify.<br>The app treated salary as a category name and created a monthly RM2,980 budget named Duit gaji. | High |
| A124.2 (ms) | “new wallet please” → **“how much have i used up”** | “Kategori “up” takde lagi. Maksudnya yang mana?” | No recorded change | Zero spend | Medium |
| A128.2 (ms) | “bil telefon” → **“tunggu jap”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** tunggu jap | Pause | Medium |
| A130.2 (en) | “refund rm17” → **“what can you track for me”** | “Sorry, I can’t help with that one. I’m a budget app, not an AI chatbot. Happy to help with your spending, though.” | No recorded change<br>**Pending** refund rm17 | Explain capabilities | Medium |
| A137.1 (en) | **“could spend 90 on shoes next week”** | “asks for: budget” | No recorded change<br>**Pending** could spend 90 on shoes next week | Hypothetical only | Medium |
| B001.2 (en) | “bagel 12<br>bus 3.40” → **“correct bus fare to 2.40”** | “asks for: budget” | **Recorded** spend: Correct bus fare RM 2.4 [Transport] 2026-12-23<br>**Pending** bagel 12 | Correct bus · RM2.4 · Transport · 23 Dec. Confirm or clarify.<br>The RM3.40 charge remained and RM2.40 was added as a separate bus fare. | High |
| B006.2 (en) | “spend hari ni:<br>kopi o 2.20<br>mrt 5<br><br>lunch 13” → **“total so far brp”** | “You have RM 1,179.80 left, with 8 days to go.” | No recorded change | Report RM20.20 | Medium |
| B010.2 (en) | “bread 4 eggs 9 chicken 18” → **“eggs were actually 8”** | “Got it! You have RM 361 left for Groceries.” | **Recorded** spend: Eggs were actually RM 8.0 [Groceries] 2026-12-23 | Correct eggs · RM8 · Groceries · 23 Dec. Confirm or clarify.<br>Both egg prices count. The correction raised the grocery total to RM39 instead of reducing it to RM30. | High |
| B015.2 (ms) | “RM6 pau, rm9 coffee, rm8 train” → **“train semalam actually”** | “asks for: amount” | No recorded change<br>**Pending** train semalam actually | Correct train · RM8 · Transport · 22 Dec. Confirm or clarify. | Medium |
| B019.1 (ms) | **“22 Dec 2026<br>cab 14<br>ramen 31”** | “asks for: budget” | **Recorded** spend: Ramen RM 31.0 [Makan luar] 2026-12-23<br>**Pending** 22 Dec 2026<br>cab 14 | Record cab · RM14 · Transport · 22 Dec / Record ramen · RM31 · Eating out · 22 Dec. Confirm or clarify.<br>The date became a pending item. Ramen was booked a day late, and the cab is still pending. | High |
| B029.1 (ms) | **“belanja hari ini<br>bil air 34<br>bil internet 99<br>bil elektrik 108<br>jumlah rm241”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | **Recorded** spend: Air RM 34.0 [Bil] 2026-12-23<br>spend: Internet RM 99.0 [Bil] 2026-12-23<br>spend: Elektrik RM 108.0 [Bil] 2026-12-23<br>**Pending** belanja hari ini | Record air · RM34 · Bills · 23 Dec / Record internet · RM99 · Bills · 23 Dec / Record elektrik · RM108 · Bills · 23 Dec. Confirm or clarify. | Medium |
| B032.1 (en) | **“tadi beli<br>  bawang 4<br>  cili 6<br>  ikan 21”** | “asks for: budget” | **Recorded** spend: Bawang RM 4.0 [Groceries] 2026-12-23<br>spend: Ikan RM 21.0 [Groceries] 2026-12-23<br>**Pending** tadi beli<br>cili 6 | Record bawang · RM4 · Groceries · 23 Dec / Record cili · RM6 · Groceries · 23 Dec / Record ikan · RM21 · Groceries · 23 Dec. Confirm or clarify. | Medium |
| B035.1 (ms) | **“makan 21 semalam<br>makan 15 hari ni”** | “Rasanya nombor tu bukan duit, so aku tak simpan apa-apa. Kalau memang spend, taip dengan RM, macam “Makan RM 8”.” | **Recorded** spend: Makan RM 21.0 [Makan luar] 2026-12-22 | Record makan · RM21 · Eating out · 22 Dec / Record makan · RM15 · Eating out · 23 Dec. Confirm or clarify.<br>The RM15 meal for today was rejected as a nonmoney number. Only yesterday’s meal survived. | High |
| B045.1 (en) | **“yday rm4 toll<br>hari ni rm5 toll”** | “Noted! That leaves RM 191 for Transport.” | **Recorded** spend: Yday toll RM 4.0 [Transport] 2026-12-23<br>spend: Toll RM 5.0 [Transport] 2026-12-23 | Record toll · RM4 · Transport · 22 Dec / Record toll · RM5 · Transport · 23 Dec. Confirm or clarify.<br>The first toll was dated today despite the yday marker. Both tolls now fall on the same date. | High |
| B048.1 (en) | **“breakfast 14 &#124; parking 3 &#124; dinner 38”** | “asks for: budget” | No recorded change<br>**Pending** breakfast 14 &#124; parking 3 &#124; dinner 38 | Record breakfast · RM14 · Eating out · 23 Dec / Record parking · RM3 · Transport · 23 Dec / Record dinner · RM38 · Eating out · 23 Dec. Confirm or clarify. | Medium |
| C002.3 (ms) | “minyak 48” → “tol pagi 6” → **“ubah minyak jadi 50”** | “Done! Pengangkutan sekarang RM 50 sebulan. Pengangkutan dah over RM 4 bulan ni.” | **Removed or replaced** budget: Pengangkutan RM 200.0 a month<br>**Recorded** budget: Pengangkutan RM 50.0 a month | Correct minyak · RM50 · Transport · 23 Dec. Confirm or clarify.<br>The fuel correction cut the monthly Transport limit from RM200 to RM50 and left the fuel price unchanged. | High |
| C002.4 (ms) | “minyak 48” → “tol pagi 6” → “ubah minyak jadi 50” → **“berapa baki pengangkutan”** | “Pengangkutan dah over RM 4 bulan ni.” | No recorded change | Report RM144 | Medium |
| C003.3 (ms) | “grab to office 13” → “breakfast kat sana 7” → **“grab tu yesterday”** | “asks for: amount” | No recorded change<br>**Pending** grab tu yesterday | Correct grab · RM13 · Transport · 22 Dec. Confirm or clarify. | Medium |
| C003.4 (ms) | “grab to office 13” → “breakfast kat sana 7” → “grab tu yesterday” → **“today punya total?”** | “Kategori “punya” takde lagi. Maksudnya yang mana?” | No recorded change<br>**Pending** grab tu yesterday | Report RM7 | Medium |
| C004.3 (ms) | “pharmacy run 42” → “take that back” → **“did i spend anything at all”** | “Kategori “anything” takde lagi. Maksudnya yang mana?” | No recorded change | Zero | Medium |
| C007.5 (ms) | “train 11” → “lunch near station 20” → “how much for travel” → “delete the train entry” → **“what's the day's total”** | “Sorry, yang ni aku tak dapat tolong. Aku app bajet je, bukan AI chatbot. Kalau pasal spending, boleh tanya aku.” | No recorded change | Report RM20 | Medium |
| C008.3 (ms) | “ubat 32” → “teksi 9” → **“ubat tu semalam”** | “asks for: amount” | No recorded change<br>**Pending** ubat tu semalam | Correct ubat · RM32 · Health · 22 Dec. Confirm or clarify. | Medium |
| C008.4 (ms) | “ubat 32” → “teksi 9” → “ubat tu semalam” → **“semalam habis berapa”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** semalam habis berapa | Report RM32 | Medium |
| C010.3 (en) | “gas bill 64” → “grocery store 51” → **“fix gas bill to 46”** | “Noted. You’ve spent RM 110 on Bills this month.” | **Recorded** spend: Fix gas RM 46.0 [Bills] 2026-12-23 | Correct gas bill · RM46 · Bills · 23 Dec. Confirm or clarify.<br>A correction left the RM64 bill and added RM46, inflating the bills total by RM64. | High |
| C010.4 (en) | “gas bill 64” → “grocery store 51” → “fix gas bill to 46” → **“sum of my bills”** | “asks for: amount” | No recorded change<br>**Pending** sum of my bills | Report RM46 | Medium |
| C013.3 (ms) | “paid 18.60” → “what's your name btw” → **“the 18.60 was petrol”** | “asks for: name” | **Recorded** spend: Petrol RM 18.6 [Pengangkutan] 2026-12-23<br>**Pending** paid 18.60 | Record petrol · RM18.6 · Transport · 23 Dec. Confirm or clarify. | Medium |
| C015.3 (en) | “new category pls” → “how nak log income” → **“nama kategori tu Skincare”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** nama kategori tu Skincare | Create Skincare | Medium |
| C016.2 (en) | “had brunch” → **“forget the brunch”** | “asks for: amount” | No recorded change<br>**Pending** forget the brunch | Cancel | Medium |
| C017.2 (ms) | “sewa rumah 780” → **“alah silap”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** alah silap | Ask what to change | Medium |
| C017.3 (ms) | “sewa rumah 780” → “alah silap” → **“sewa 800 sebenarnya”** | “Okay noted! Bulan ni dah RM 1,580 untuk Bil.” | **Recorded** spend: Sewa sebenarnya RM 800.0 [Bil] 2026-12-23 | Correct sewa · RM800 · Bills · 23 Dec. Confirm or clarify.<br>The RM800 rent correction became a second charge alongside RM780, raising bills to RM1,580. | High |
| C017.4 (ms) | “sewa rumah 780” → “alah silap” → “sewa 800 sebenarnya” → **“jumlah bil bulan ni”** | “Bulan ini: dah spend RM 1,580 untuk Bil.<br>Sewa sebenarnya 800<br>Sewa rumah 780” | No recorded change | Report RM800 | Medium |
| C018.1 (ms) | **“cash withdrawal 40”** | “asks for: budget” | No recorded change<br>**Pending** cash withdrawal 40 | Record Maybank to Cash · RM40 · Transfer · 23 Dec. Confirm or clarify. | Medium |
| C018.3 (ms) | “cash withdrawal 40” → “makan rm8 cash” → **“cash balance brapa”** | “Tunai ada RM 42.” | No recorded change<br>**Pending** cash withdrawal 40 | Report RM82 | Medium |
| C018.5 (ms) | “cash withdrawal 40” → “makan rm8 cash” → “cash balance brapa” → “undo makan je” → **“cash balance lepas undo”** | “Kategori “cash lepas undo” takde lagi. Maksudnya yang mana?” | No recorded change<br>**Pending** cash withdrawal 40 | Report RM90 | Medium |
| C019.4 (ms) | “loaned Ken 90” → “train 7.50” → “does Ken owe anything” → **“he returned 30 today”** | “asks for: budget” | No recorded change<br>**Pending** he returned 30 today | Record Ken · RM30 · Received repayment · 23 Dec. Confirm or clarify. | Medium |
| C019.5 (ms) | “loaned Ken 90” → “train 7.50” → “does Ken owe anything” → “he returned 30 today” → **“how much is outstanding now”** | “asks for: budget” | No recorded change<br>**Pending** he returned 30 today | Report RM60 | Medium |
| C020.2 (en) | “pinjam 60 daripada Ida” → **“duit tu utk apa eh”** | “Hmm, I didn’t get that. Try “Lunch 18” or “Undo”, or ask “What can you do?”” | No recorded change<br>**Pending** duit tu utk apa eh | Clarify purpose unknown | Medium |
| C020.4 (en) | “pinjam 60 daripada Ida” → “duit tu utk apa eh” → “bayar balik Ida 20” → **“baki hutang Ida”** | “Nobody owes you anything.” | No recorded change | Report RM40 | Medium |
| C025.3 (ms) | “add a jar called Bali target 1500” → “save 80 to Bali” → **“how much more for Bali”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** how much more for Bali | Report RM1420 | Medium |
| C027.3 (en) | “kopi rm10” → “thanks ya boss” → **“eh coffee tu rm8 je”** | “Noted! That leaves RM 582 for Eating out.” | **Recorded** spend: Eh coffee RM 8.0 [Eating out] 2026-12-23 | Correct kopi · RM8 · Eating out · 23 Dec. Confirm or clarify.<br>Switching from kopi to coffee left both RM10 and RM8 in the ledger. | High |
| C027.4 (en) | “kopi rm10” → “thanks ya boss” → “eh coffee tu rm8 je” → **“show today spending”** | “Today: RM 18 spent.<br>Kopi 10<br>Eh coffee 8” | No recorded change | Report RM8 | Medium |
| C031.3 (ms) | “cinema 21” → “popcorn 10” → **“both yesterday please”** | “asks for: budget” | No recorded change<br>**Pending** popcorn 10 | Backdate both to 22 Dec | Medium |
| C031.4 (ms) | “cinema 21” → “popcorn 10” → “both yesterday please” → **“how much yesterday then”** | “Semalam: takde spending langsung.” | No recorded change<br>**Pending** popcorn 10 | Report RM31 | Medium |
| C034.2 (en) | “doctor 120” → **“medication 24”** | “asks for: budget” | No recorded change<br>**Pending** medication 24 | Record medication · RM24 · Health · 23 Dec. Confirm or clarify. | Medium |
| C034.5 (en) | “doctor 120” → “medication 24” → “did i go over my health budget” → “set health to 200 a month” → **“health left now?”** | “Health has RM 80 left of RM 200, with 8 days to go.” | No recorded change<br>**Pending** medication 24 | Report RM56 | Medium |
| C035.3 (en) | “bil elektrik rm88” → “dah bayar air 23” → **“yang pertama tu 98”** | “asks for: budget” | No recorded change<br>**Pending** dah bayar air 23<br>yang pertama tu 98 | Correct elektrik · RM98 · Bills · 23 Dec. Confirm or clarify. | Medium |
| C035.4 (en) | “bil elektrik rm88” → “dah bayar air 23” → “yang pertama tu 98” → **“bil berapa semua”** | “asks for: budget” | **Recorded** spend: Yang pertama RM 98.0 [Bills] 2026-12-23<br>**Pending** dah bayar air 23 | Report RM121<br>Asking for a total created a new RM98 bill alongside the existing RM88 charge. | High |
| C037.2 (ms) | “groceries 71” → **“sorry that was fuel”** | “Okay, sekarang nama dia “Fuel”.” | **Removed or replaced** spend: Groceries RM 71.0 [Barang dapur] 2026-12-23<br>**Recorded** spend: Fuel RM 71.0 [Barang dapur] 2026-12-23 | Recategorise 71 to Transport<br>The app renamed the item Fuel but kept the RM71 charge in Groceries. | High |
| C037.3 (ms) | “groceries 71” → “sorry that was fuel” → **“how much did i spend on gas”** | “Kategori “gas” takde lagi. Maksudnya yang mana?” | No recorded change | Report RM71 | Medium |
| C038.2 (ms) | “teh ais 4” → **“saya marah ni”** | “Simpati dengan kau. Jaga diri baik-baik hari ni ya.” | No recorded change | Acknowledge frustration<br>The reply expresses sympathy but sounds like a condolence. Acknowledge the anger directly. | Low |
| C039.2 (en) | “pasta 33” → **“what is 2 plus 2 ah”** | “asks for: budget” | No recorded change<br>**Pending** what is 2 plus 2 ah | Decline or answer arithmetic | Medium |
| C039.3 (en) | “pasta 33” → “what is 2 plus 2 ah” → **“pasta tu bukan hari ni”** | “Noted! That leaves RM 565 for Eating out.” | **Recorded** spend: What is plus 2 ah RM 2.0 [Eating out] 2026-12-23 | Ask date<br>An arithmetic question became a RM2 food purchase when the user discussed pasta. | High |
| C039.4 (en) | “pasta 33” → “what is 2 plus 2 ah” → “pasta tu bukan hari ni” → **“semalam lah”** | “Moved! “What is plus 2 ah” is under Yesterday now.” | **Removed or replaced** spend: What is plus 2 ah RM 2.0 [Eating out] 2026-12-23<br>**Recorded** spend: What is plus 2 ah RM 2.0 [Eating out] 2026-12-22 | Correct pasta · RM33 · Eating out · 22 Dec. Confirm or clarify.<br>The date correction moved the spurious arithmetic entry and left the pasta untouched. | High |
| C040.3 (ms) | “borrowed 43 from Nina” → “borrowed 15 from Mo” → **“who do i need to repay”** | “Type “Ali bayar balik 50” atau “Bayar balik Mei 30”. Atau tap “Hutang dah dibayar” kat Hutang.” | No recorded change | Nina 43 and Mo 15 | Medium |
| C040.5 (ms) | “borrowed 43 from Nina” → “borrowed 15 from Mo” → “who do i need to repay” → “paid Nina back 43” → **“who's left to pay”** | “Sorry, yang ni aku tak dapat tolong. Aku app bajet je, bukan AI chatbot. Kalau pasal spending, boleh tanya aku.” | No recorded change | Mo 15 | Medium |
| C043.2 (ms) | “bought coffee for 16” → **“that's too much huh”** | “Eh, tak faham la. Cuba macam “Nasi lemak 8” atau “Undo”, atau tanya “Boleh buat apa?”” | No recorded change<br>**Pending** that's too much huh | Acknowledge feeling | Medium |
| C043.3 (ms) | “bought coffee for 16” → “that's too much huh” → **“how much can i still spend on eating out”** | “Bulan ini: dah spend RM 16 untuk Makan luar.<br>Coffee 16” | No recorded change | Report RM584 | Medium |
| C043.4 (ms) | “bought coffee for 16” → “that's too much huh” → “how much can i still spend on eating out” → **“make the coffee 13”** | “Noted! Tinggal RM 571 untuk Makan luar.” | **Recorded** spend: Make the coffee RM 13.0 [Makan luar] 2026-12-23 | Correct coffee · RM13 · Eating out · 23 Dec. Confirm or clarify.<br>The correction added RM13 while keeping the old RM16 coffee. | High |
| C044.2 (ms) | “minyak 65 semalam” → **“tol 7 hari ini”** | “Rasanya nombor tu bukan duit, so aku tak simpan apa-apa. Kalau memang spend, taip dengan RM, macam “Makan RM 8”.” | No recorded change | Record tol · RM7 · Transport · 23 Dec. Confirm or clarify.<br>Today’s RM7 toll was rejected as a nonmoney number. | High |
| C044.5 (ms) | “minyak 65 semalam” → “tol 7 hari ini” → “berapa semalam” → “padam minyak semalam” → **“baki pengangkutan skrg”** | “Pengangkutan ada lagi RM 200 dari RM 200, 8 hari lagi nak survive.” | No recorded change | Report RM193 | Medium |
| C045.4 (ms) | “lunch rm14 paid Maybank” → “cash out 70 dari bank” → “rm9 dinner tunai” → **“dinner tu change to 11”** | “Okay, dah tolak dari Makan luar. Baki RM 566.” | **Recorded** spend: Dinner tu change RM 11.0 [Makan luar] 2026-12-23 | Correct dinner · RM11 · Eating out · 23 Dec. Confirm or clarify.<br>The app kept both RM9 and RM11 for one dinner. | High |
| C045.5 (ms) | “lunch rm14 paid Maybank” → “cash out 70 dari bank” → “rm9 dinner tunai” → “dinner tu change to 11” → **“how much spent today ya”** | “Hari ini: dah spend RM 34.<br>Lunch 14<br>Dinner tu change 11<br>Dinner 9” | No recorded change | Report RM25 | Medium |
| C047.4 (ms) | “nasi 9.90” → “air tebu 3.50” → “silap nasi sepatutnya 10.90” → **“baki makan sekarang”** | “Makan luar ada lagi RM 589.10 dari RM 600, 8 hari lagi nak survive.” | No recorded change<br>**Pending** air tebu 3.50 | Report RM585.60 | Medium |
| D001.1 (ms) | **“dentist appointment at 10:30”** | “asks for: amount” | No recorded change<br>**Pending** dentist appointment at 10:30 | Time only | Medium |
| D002.1 (ms) | **“umur abah dah 63”** | “asks for: budget” | No recorded change<br>**Pending** umur abah dah 63 | Age only | Medium |
| D003.1 (ms) | **“myvi merah plate VBB 4276 tu”** | “asks for: budget” | No recorded change<br>**Pending** myvi merah plate VBB 4276 tu | Plate only | Medium |
| D005.1 (en) | **“kalau ada rm700 nak beli jam”** | “asks for: budget” | No recorded change<br>**Pending** kalau ada rm700 nak beli jam | Wish only | Medium |
| D006.1 (en) | **“planning nak isi petrol rm80 esok”** | “Done. Transport still has RM 120 left.” | **Recorded** spend: Planning nak isi petrol esok RM 80.0 [Transport] 2026-12-23 | Plan only<br>Tomorrow’s petrol plan was booked as RM80 spent today. | High |
| D007.1 (en) | **“saw a keyboard for RM219 but left it there”** | “asks for: budget” | No recorded change<br>**Pending** saw a keyboard for RM219 but left it there | Looked only | Medium |
| D009.1 (en) | **“kopi rm999 in my dreams 😂”** | “Uh-oh, Eating out just went over by RM 399. Maybe slow down a little?” | **Recorded** spend: Kopi in my dreams 😂 RM 999.0 [Eating out] 2026-12-23 | Joke only<br>The imaginary price became a real RM999 purchase. | High |
| D010.1 (ms) | **“my little boy is 7 today”** | “asks for: budget” | No recorded change<br>**Pending** my little boy is 7 today | Age only | Medium |
| D014.1 (en) | **“teringin makan bufet 150 sorang”** | “Done. Eating out still has RM 450 left.” | **Recorded** spend: Teringin makan bufet sorang RM 150.0 [Eating out] 2026-12-23 | Wish only<br>A wish to try a buffet triggered a RM150 expense. | High |
| D015.1 (en) | **“nak beli game rm59 next payday”** | “asks (money): inOrOut” | No recorded change<br>**Pending** nak beli game rm59 next payday | Plan only | Medium |
| D018.1 (ms) | **“if only ada RM5000 jatuh dari langit lol”** | “asks for: budget” | No recorded change<br>**Pending** if only ada RM5000 jatuh dari langit lol | Joke only | Medium |
| D020.1 (en) | **“anak sulung baru 13 bulan”** | “asks for: budget” | No recorded change<br>**Pending** anak sulung baru 13 bulan | Age only | Medium |
| D024.1 (ms) | **“survey je harga kasut rm230 tadi”** | “asks for: budget” | No recorded change<br>**Pending** survey je harga kasut rm230 tadi | Looked only | Medium |
| D025.1 (en) | **“i wish i could afford that 330 bag”** | “asks for: budget” | No recorded change<br>**Pending** i wish i could afford that 330 bag | Wish only | Medium |
| D026.1 (en) | **“esok nak derma 25”** | “asks for: budget” | No recorded change<br>**Pending** esok nak derma 25 | Plan only | Medium |
| D027.1 (ms) | **“new phone rm890 masih dalam cart”** | “asks for: budget” | No recorded change<br>**Pending** new phone rm890 masih dalam cart | Cart only | Medium |

## Messages that passed

- **A013.1** (en) “tq dah clear dah”
- **A015.1** (en) “🤣🤣”
- **A022.1** (ms) “aku boros betul minggu ni”
- **A023.1** (ms) “wallet aku crying rn”
- **A032.1** (en) “tolong carikan jodoh”
- **A034.1** (en) “explain quantum physics simply”
- **A041.1** (ms) “rm6.40 kaya toast”
- **A042.1** (ms) “isi minyak motor 9”
- **A044.1** (en) “Dentist £oops RM85”
- **A045.1** (ms) “sarapan kat warung 7.80”
- **A046.1** (en) “RM 26.90 for my movie ticket”
- **A048.1** (ms) “rm3.20 lrt balik office”
- **A049.1** (en) “supper w mum cost me 44”
- **A050.1** (ms) “bayar bil elektrik 113.25”
- **A051.1** (ms) “croissant rm 11 and latte 13”
- **A052.1** (en) “ubat batuk rm19, tambang bas 4”
- **A054.1** (en) “28 parking for the whole day”
- **A057.1** (en) “salon rambut 65 tadi”
- **A059.1** (en) “renew wifi bill 129”
- **A060.1** (en) “karipap 3 ringgit je”
- **A064.1** (ms) “rm1300 salary to Maybank”
- **A066.1** (en) “dapat bonus kerja 950 cash”
- **A070.1** (ms) “commission received rm245.90”
- **A076.1** (ms) “i owe pakcik rm86”
- **A078.1** (ms) “saya pinjam duit Wani 110”
- **A082.1** (ms) “masukkan tunai 35 ke Maybank”
- **A083.1** (en) “withdraw 90 dari Maybank”
- **A085.1** (ms) “keluarkan duit 180 dari Maybank”
- **A089.1** (en) “nak save 60 for concert”
- **A090.1** (en) “put aside 180 for my wedding”
- **A096.1** (ms) “today total spend brp ya”
- **A098.1** (en) “berapa baki duit tunai aku”
- **A099.1** (en) “maybank balance skrg pls”
- **A101.1** (ms) “hw do i reset my data”
- **A104.1** (ms) “can i use this on another phone”
- **A106.1** (ms) “how nak join family group”
- **A108.1** (ms) “mana nak ubah nama kategori”
- **A110.1** (en) “how do i log a transfer here”
- **A112.1** (en) “mee kari 9”
- **A112.2** (en) “silap harga jadi 11”
- **A114.1** (en) “bus fare 13”
- **A114.2** (en) “how much transport money now”
- **A115.1** (ms) “wayang semalam 17”
- **A116.1** (en) “beli groceries rm95”
- **A116.2** (en) “baki groceries skrg?”
- **A117.1** (en) “ramen 34”
- **A117.2** (en) “rename that to sushi”
- **A118.1** (ms) “bensin 40”
- **A121.1** (en) “train ticket”
- **A121.2** (en) “how do i change currency”
- **A122.1** (ms) “rm47.80”
- **A122.2** (ms) “lupakan je lah”
- **A123.1** (en) “nak tambah kategori”
- **A124.1** (ms) “new wallet please”
- **A127.1** (en) “made a payment of 36”
- **A127.2** (en) “pharmacy meds”
- **A128.1** (ms) “bil telefon”
- **A130.1** (en) “refund rm17”
- **A133.1** (en) “bilik hotel no 216 check in”
- **A138.1** (en) “umur kucing aku 4 tahun”
- **A139.1** (en) “makan kat meja 14 ya”
- **A140.1** (en) “5 days till payday!”
- **B001.1** (en) “bagel 12<br>bus 3.40”
- **B005.1** (en) “1. beras 28<br>2. telur 11<br>3. sayur 7”
- **B005.2** (en) “telur sebenarnya 13”
- **B006.1** (en) “spend hari ni:<br>kopi o 2.20<br>mrt 5<br><br>lunch 13”
- **B007.1** (en) “yesterday<br>tea 6<br>parking 12”
- **B007.2** (en) “what did i pay for parking yesterday”
- **B009.1** (en) “makan pagi 7<br>petrol 65 yesterday”
- **B009.2** (en) “today spend je”
- **B010.1** (en) “bread 4 eggs 9 chicken 18”
- **B012.1** (ms) “- dinner 48<br>- grab 11<br>- parking 7”
- **B012.2** (ms) “grab tu rm13”
- **B014.1** (en) “nasi kerabu 11<br>teh ais<br>tambang teksi 22”
- **B014.2** (en) “teh ais tu 3.50”
- **B015.1** (ms) “RM6 pau, rm9 coffee, rm8 train”
- **B018.1** (en) “movie 32, makan 24, toll 4.80”
- **B023.1** (en) “* tol 3.60<br>* minyak 33<br>* cuci kereta 12”
- **B024.1** (ms) “Grab RM19 / makan RM11 / movie RM20”
- **B025.1** (en) “tea 2.50<br><br><br>cake 15<br><br>”
- **B026.1** (en) “RM10 roti<br>RM7 susu<br>RM5 gula<br>RM28 ayam”
- **B028.1** (ms) “burger 13 + chips 5 + soda 4 = 22”
- **B030.1** (en) “petrol 55<br>salary 4000<br>kopi 9”
- **B031.1** (en) “gym 70<br>train fare<br>lunch 24”
- **B033.1** (ms) “2.50 teh tarik, 17 lunch, 4.50 tol”
- **B037.1** (en) “- apples 12<br>- oranges 10<br>- milk 9<br>- rice 30<br>- bread 5<br>- eggs 14”
- **B038.1** (ms) “milo 4; mi goreng 8; air kosong 0.50”
- **B039.1** (en) “touch n go parking 7<br>klinik 45<br>movie ticket 22”
- **B041.1** (ms) “sarapan 5<br>bas 2<br>teh 3<br>tol 4<br>minyak 50<br>ubat 20<br>beras 25<br>sayur 6<br>ikan 18<br>wayang 15<br>makan malam 17<br>teksi 13”
- **B043.1** (ms) “pizza 26<br>pizza 26”
- **B044.1** (ms) “catatan rabu:<br>1 nasi ayam 10<br>2 minyak 35”
- **B046.1** (en) “pharmacy: 17.60<br>bus: 3.00<br>coffee: 6.40”
- **B047.1** (en) “makan 18,50<br>teksi 14,20”
- **B049.1** (en) “beli ubat 38 dan buah 9 dan telur 16”
- **C002.1** (ms) “minyak 48”
- **C002.2** (ms) “tol pagi 6”
- **C003.1** (ms) “grab to office 13”
- **C003.2** (ms) “breakfast kat sana 7”
- **C004.1** (ms) “pharmacy run 42”
- **C004.2** (ms) “take that back”
- **C004.4** (ms) “bus home 4”
- **C005.1** (en) “nasi goreng 10”
- **C005.2** (en) “sebenarnya rm12”
- **C005.3** (en) “baki makan luar berapa”
- **C005.4** (en) “terima kasih dik”
- **C006.1** (ms) “movie 29”
- **C006.2** (ms) “eh wrong amount”
- **C006.3** (ms) “rm25 je”
- **C006.4** (ms) “how much fun spending”
- **C007.1** (ms) “train 11”
- **C007.2** (ms) “lunch near station 20”
- **C007.3** (ms) “how much for travel”
- **C007.4** (ms) “delete the train entry”
- **C008.1** (ms) “ubat 32”
- **C008.2** (ms) “teksi 9”
- **C010.1** (en) “gas bill 64”
- **C010.2** (en) “grocery store 51”
- **C013.1** (ms) “paid 18.60”
- **C013.2** (ms) “what's your name btw”
- **C013.4** (ms) “transport balance please”
- **C015.1** (en) “new category pls”
- **C015.2** (en) “how nak log income”
- **C015.4** (en) “Skincare rm28”
- **C016.1** (en) “had brunch”
- **C016.3** (en) “paid 14 for a movie”
- **C016.4** (en) “change movie to 18”
- **C017.1** (ms) “sewa rumah 780”
- **C018.2** (ms) “makan rm8 cash”
- **C018.4** (ms) “undo makan je”
- **C019.1** (ms) “loaned Ken 90”
- **C019.2** (ms) “train 7.50”
- **C019.3** (ms) “does Ken owe anything”
- **C020.1** (en) “pinjam 60 daripada Ida”
- **C020.3** (en) “bayar balik Ida 20”
- **C021.1** (ms) “salary 2500 Maybank”
- **C021.2** (ms) “lunch tadi rm21”
- **C021.3** (ms) “brp total income”
- **C021.4** (ms) “change lunch to rm12 pls”
- **C022.1** (en) “set groceries budget to 520”
- **C022.2** (en) “milk 8”
- **C022.3** (en) “rice 26”
- **C022.4** (en) “how much grocery budget remains”
- **C022.5** (en) “undo the milk”
- **C024.1** (en) “food budget rm720 ya”
- **C024.2** (en) “dinner 78 cash”
- **C024.3** (en) “balance makan luar?”
- **C024.4** (en) “edit dinner jadi 58”
- **C024.5** (en) “balance now for food”
- **C025.1** (ms) “add a jar called Bali target 1500”
- **C025.2** (ms) “save 80 to Bali”
- **C025.4** (ms) “put 20 more in Bali”
- **C027.1** (en) “kopi rm10”
- **C027.2** (en) “thanks ya boss”
- **C031.1** (ms) “cinema 21”
- **C031.2** (ms) “popcorn 10”
- **C034.1** (en) “doctor 120”
- **C034.3** (en) “did i go over my health budget”
- **C034.4** (en) “set health to 200 a month”
- **C035.1** (en) “bil elektrik rm88”
- **C035.2** (en) “dah bayar air 23”
- **C037.1** (ms) “groceries 71”
- **C037.4** (ms) “remove that 71”
- **C038.1** (ms) “teh ais 4”
- **C038.3** (ms) “macam mana nak padam rekod”
- **C038.4** (ms) “padam teh ais”
- **C039.1** (en) “pasta 33”
- **C040.1** (ms) “borrowed 43 from Nina”
- **C040.2** (ms) “borrowed 15 from Mo”
- **C040.4** (ms) “paid Nina back 43”
- **C041.1** (en) “beri pinjam Saufi 32”
- **C041.2** (en) “beli telur 13”
- **C041.3** (en) “Saufi bayar balik 12”
- **C041.4** (en) “Saufi hutang berapa lagi”
- **C043.1** (ms) “bought coffee for 16”
- **C044.1** (ms) “minyak 65 semalam”
- **C044.3** (ms) “berapa semalam”
- **C044.4** (ms) “padam minyak semalam”
- **C045.1** (ms) “lunch rm14 paid Maybank”
- **C045.2** (ms) “cash out 70 dari bank”
- **C045.3** (ms) “rm9 dinner tunai”
- **C047.1** (ms) “nasi 9.90”
- **C047.2** (ms) “air tebu 3.50”
- **C047.3** (ms) “silap nasi sepatutnya 10.90”
- **C048.1** (ms) “mrt fare”
- **C048.2** (ms) “can i use malay here”
- **C048.3** (ms) “tambang mrt tadi rm5.40”
- **C048.4** (ms) “undo mrt tadi”
- **D004.1** (en) “meet at hotel room 405”
- **D017.1** (en) “kakak bayar minyak 66 guna duit dia”
- **D023.1** (en) “bilik kuliah nombor 109”
- **D029.1** (en) “kereta plat WXY 912”
- **D030.1** (en) “dinner jam 7 at klcc”
- **D033.1** (en) “lol kena charge parking rm11 tadi”
- **D034.1** (ms) “Thanks Coffee 12”
- **D036.1** (ms) “ouch dentist tadi rm210 sia”
- **D037.1** (ms) “would you believe my taxi cost me 39?”
- **D039.1** (en) “bye duit rm45 beli movie tickets”
- **D041.1** (en) “duit habis rm36 kat Kedai Bahagia”
- **D042.1** (ms) “paid rm22 untuk buku 'No Thanks'”
- **D043.1** (en) “oops spent 16 on bubble tea again”
- **D045.1** (en) “sedih lah rm38 gone for petrol”
- **D046.1** (ms) “can you record my RM8 bus ticket?”
- **D047.1** (ms) “saya dah beli beras 39 boleh catat?”
- **D048.1** (ms) “just paid 31 untuk ubat demam 😷”
- **D049.1** (ms) “paid 15 for Who Am I cinema ticket”
- **D052.1** (en) “why did i just spend rm33 on doughnuts 😭”
- **D053.1** (ms) “beli durian rm76 tadi puas hati”
- **D054.1** (en) “my lunch kat Good Morning Cafe rm19”
- **D056.1** (en) “dah bayar RM28 kat Klinik Salam”
- **D057.1** (en) “happy gila dapat grab fare rm6 dah bayar”
- **D058.1** (en) “yes i did pay 140 for internet”
