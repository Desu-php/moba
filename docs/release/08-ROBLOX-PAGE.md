# War of the Shinobi · страница Roblox

2 января 2027 · [Паспорт сборки](08-RELEASE-CANDIDATE.md) · [Раскадровки](08-STORE-MEDIA/README.md) · [Откат](08-ROLLBACK.md)

## Решение на 2 января 2027 года

**Жанр сохранён. Игра закрыта.** Поля ниже зафиксированы после выбора жанра, до согласования текстов новой версии. В [истории](https://create.roblox.com/dashboard/creations/experiences/10777385746/places/104539598284440/version-history) опубликована №57, позже видны №58 и №59 без отметки публикации. В №57 игроки ждут выбора хоста. Общий поиск и тренировки относятся к следующей версии. Номер места, сопоставление скриптов и результаты проверок см. в [паспорте](08-RELEASE-CANDIDATE.md).

| Поле | Сейчас в Roblox | Предлагается | Версия | Основание |
|---|---|---|---|---|
| Имя | До смены жанра в Basic Settings и списке мест War of the Shinobi. В Game details и на странице с Русский* видно «Война шиноби». После смены жанра русское значение появилось и в Basic Settings | Проверить и при необходимости вернуть War of the Shinobi в основу. Для отдельного RU оставить «Война шиноби» | Обе | Поля стартового места и игры связаны. Запись русского значения в основу может поменять имя везде |
| Языки | Source Language English. Supported Languages и Target Languages пусты. В Information для US и UK нет переведённого содержимого | Оставить EN. Согласовать 18 переводов карточки | Обе | Русское отображение не доказывает существование ручного перевода. Переход по EN возвращает ту же русскую страницу. Отдельный предпросмотр EN и поле локализации промо не подтверждены |
| Описание | 262/1000, тест вдвоём, два героя, три линии и управление на ПК | До обновления карты возможен только явно помеченный анонс. При выходе взять новый комплект | №57 → V4 | В №57 уже 10 героев, выбор режима у хоста. В V4 первый вход из Конохи |
| Promotional text | Пусто, максимум 25 | Для анонса Next update, в RU «Новое в следующей версии». На выходе Train without a queue и «Тренируйся без очереди» | №57 → V4 | Тренировочные круги появились позже №57 |
| Genre / Subgenre | Сохранены **Action → Battlegrounds & Fighting** | Оставить до пересмотра после 01.02.2027 | Обе | Повторно прочитаны оба значения после обновления |
| Иконка, обложки, видео | Стандартная заглушка, списки Home и Detail пусты. В Videos нет видимого ролика | Ничего не загружать. [План съёмки](08-STORE-MEDIA/README.md) | V4 | Для финальных файлов нет видимых решений модерации и подтверждённого допуска |
| Доступ и места | Private для доступа и охвата. Playtest, Early testers по умолчанию, Playtesters и Public выключены. 10 мест и Automatic | Без изменений | Обе | Локальные 30 мест не определяют облачный лимит |
| Платформы и цена | Desktop, Mobile, Tablet. Console и VR отключены. Free to Play | Без изменений | Обе | [Advanced settings](https://create.roblox.com/dashboard/creations/experiences/10777385746/advanced-settings). Управление и тесты устройств описаны в [05](05-MOBILE-UX.md) |
| Возраст и география | All ages и All regions. На странице Content May Vary • Ages 16+. До выбора жанра IARC Not started | Не менять доступ и охват. Отправка требует отдельного решения | Каждая версия отдельно | [Content rating](https://create.roblox.com/dashboard/creations/experiences/10777385746/content-rating) требует имя, описание и жанр. После выбора жанра форма стала доступна. Ответы хранятся отдельно |

### Почему Action

В обоих режимах игрок сам двигается, наводит технику и атакует. На Арене счёт зависит от убийств. В Долине команды должны разрушить трон, но игрок всё время управляет одним бойцом. Ближайший вариант **Strategy** подходит планированию атаки по линии, однако плохо описывает дуэль и уклонение на Арене. Оба основных жанра присутствуют в списке. [Классификация Roblox](https://create.roblox.com/docs/production/publishing/experience-genres) относит бой двух или нескольких персонажей к Battlegrounds & Fighting.

**Цена решения.** 02.01.2027 [Game details](https://create.roblox.com/dashboard/creations/experiences/10777385746/game-details) до сохранения показывал «Genres can only be changed every 3 months». В документации указан интервал 30 дней. После записи обе категории заблокированы с точным уведомлением «Changes restricted until Feb 1, 2027». В самой форме Game details видимые тексты до и после выбора пары совпали. При отдельной проверке Basic Settings и GetProductInfoAsync по стартовому Place обнаружено русское имя вместо первоначального английского. При сохранении жанра имя вручную не правили. При любом последующем сохранении проверять обе формы и исходное значение места. Немедленный возврат к пустому жанру не гарантирован. Roblox может изменить классификацию после проверки. Жанр влияет на поиск и рекомендации. Сам по себе он не открывает игру.

Сохранение допустимо только по отдельному подтверждению и при совпадении ID и прежних значений. Перечитать поля после обновления. Если форма одновременно меняет имя, описание или иные поля, остановиться. При необходимости вернуть предыдущие тексты по [процедуре возврата](08-ROLLBACK.md), сохранив точный исходник, промо и список локалей перед изменением. Не дублировать запись в месте и в игре.

## Новая версия · 19 языков

**Целевая сборка — `e00981e`.** Это основной комплект для выпуска. Вместо текста о старом лобби он объясняет, где попробовать героя без очереди и как победить в каждом режиме. Тренировочный круг предшествует выбору героя. Поиск соперников может быть приостановлен, тренировочные боты не заполняют PvP. В Конохе доступны общий поиск и два фильтра. Для выбора стороны в Долине есть круги по обе стороны дороги. Копировать первую строку отдельно не нужно, она открывает Description. Внешний вид на телефоне зависит от ширины экрана.

**До смены карты.** Пока опубликована №57, доступен только вариант анонса после отдельного решения. В каждой локали поставить заголовок анонса перед Description с пустой строкой (два LF). Промострока в основе — Next update, в RU при наличии поля — «Новое в следующей версии». Остальные локали до релиза наследуют основную промостроку. Без согласования анонса не записывать эти поля. Для №57 самого по себе действительны имена и жанр. Ранее предложенный текст про хоста снят с согласования.

**При выходе.** После проверки доступности новой карты по разрешению убрать заголовки анонса и взять поля ниже без префиксов. Источник — English. В Add Language 02.01.2027 были 45 вариантов, из них 18 отмечены Auto Translation Supported. Здесь английский и все 18 из этой группы. Выбор основан на поддержке перевода в Roblox, это не статистика популярности. 18 локалей совпадают с игровым каталогом кандидата. Нидерландский добавлен только для карточки, названия режимов там на английском. В остальных использованы названия режимов из каталога игры. Испанский нейтральный, португальский бразильский. Вне RU сохранено английское имя.

Лимиты взяты из основной формы. Промо переводить только при наличии поля. Считаются символы UTF-16, включая LF между абзацами, без завершающего переноса. Переводы подготовлены без вычитки носителями. Перед выпуском проверить вёрстку на телефоне и направление арабского текста. Не включать автоперевод игрового интерфейса при редактировании страницы.

| Код и язык | Name / 50 | Promotional text / 25 | Первая строка | Description / 1000 | С анонсом / 1000 |
|---|---:|---:|---:|---:|---:|
| en · English | 18 | 21 | 46 | 575 | 595 |
| ru · Русский | 12 | 22 | 46 | 556 | 580 |
| es · Español | 18 | 22 | 48 | 608 | 637 |
| pt · Português | 18 | 15 | 50 | 606 | 630 |
| fr · Français | 18 | 22 | 53 | 691 | 722 |
| de · Deutsch | 18 | 23 | 57 | 660 | 680 |
| it · Italiano | 18 | 19 | 47 | 643 | 671 |
| pl · Polski | 18 | 18 | 59 | 634 | 660 |
| tr · Türkçe | 18 | 25 | 64 | 580 | 606 |
| id · Bahasa Indonesia | 18 | 19 | 52 | 579 | 604 |
| vi · Tiếng Việt | 18 | 24 | 47 | 586 | 610 |
| th · ไทย | 18 | 21 | 49 | 502 | 517 |
| ja · 日本語 | 18 | 12 | 24 | 277 | 289 |
| ko · 한국어 | 18 | 14 | 34 | 339 | 350 |
| zh-cn · 简体中文 | 18 | 6 | 19 | 211 | 218 |
| zh-tw · 繁體中文 | 18 | 5 | 19 | 211 | 218 |
| ar · العربية | 18 | 16 | 50 | 516 | 535 |
| hi · हिन्दी | 18 | 24 | 57 | 614 | 630 |
| nl · Nederlands | 18 | 21 | 44 | 655 | 678 |

### Запуск · en · English

Заголовок анонса для закрытой страницы

```text
In the next update
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 21/25

```text
Train without a queue
```

Первая строка для телефона · 46

```text
Start in Konoha with training or Quick battle!
```

Description · 575/1000

```text
Start in Konoha with training or Quick battle!

Step into a training circle at the village entrance. Pick one of 10 heroes and practice your combos without queuing. Face 1 bot in the Valley or 3 in the Arena.

Shinobi Arena is a free-for-all. Grab scrolls and swap artifacts mid-fight. Score the most kills in 10 minutes to win.

Valley of the End pits two teams against each other in a single lane. Protect your minions, knock down the tower and push through to the enemy throne. Destroy it to win.

When matchmaking is available, search both modes at once or pick just one.
```

### Запуск · ru · Русский

Заголовок анонса для закрытой страницы

```text
В следующем обновлении
```

Name · 12/50

```text
Война шиноби
```

Promotional text · 22/25

```text
Тренируйся без очереди
```

Первая строка для телефона · 46

```text
Из Конохи — на тренировку или в «Быстрый бой»!
```

Description · 556/1000

```text
Из Конохи — на тренировку или в «Быстрый бой»!

Встань в тренировочный круг у входа в деревню. Выбери одного из 10 героев и отработай комбо без очереди. В Долине тебя ждёт 1 бот, на Арене — 3.

Арена шиноби — каждый сам за себя. Подбирай свитки и меняй артефакты прямо в бою. Победит тот, кто наберёт больше всего убийств за 10 минут.

Долина Завершения — две команды, одна линия. Прикрой союзных бойцов, разрушь башню и пробейся к вражескому трону. Уничтожь его, чтобы победить.

Когда поиск доступен, ищи соперников сразу в обоих режимах или выбери один.
```

### Запуск · es · Español

Заголовок анонса для закрытой страницы

```text
En la próxima actualización
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 22/25

```text
Entrena sin hacer fila
```

Первая строка для телефона · 48

```text
¡Desde Konoha, entrena o elige «Batalla rápida»!
```

Description · 608/1000

```text
¡Desde Konoha, entrena o elige «Batalla rápida»!

Entra en un círculo de entrenamiento a la entrada de la aldea. Elige a uno de los 10 héroes y practica tus combos sin hacer fila. Te espera 1 bot en el Valle y 3 en la Arena.

Arena shinobi — Todos contra todos. Recoge pergaminos y cambia de artefacto en plena batalla. Gana quien consiga más bajas en 10 minutos.

Valle del Fin — Dos equipos, un solo carril. Protege a tus tropas, derriba la torre y ábrete paso hasta el trono enemigo. Destrúyelo para ganar.

Cuando el emparejamiento esté disponible, busca rivales en ambos modos a la vez o elige solo uno.
```

### Запуск · pt · Português

Заголовок анонса для закрытой страницы

```text
Na próxima atualização
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 15/25

```text
Treine sem fila
```

Первая строка для телефона · 50

```text
Em Konoha, vá treinar ou escolha “Batalha rápida”!
```

Description · 606/1000

```text
Em Konoha, vá treinar ou escolha “Batalha rápida”!

Entre em um círculo de treino na entrada da vila. Escolha um dos 10 heróis e pratique seus combos sem fila. Você enfrenta 1 bot no Vale e 3 na Arena.

Arena Shinobi — É cada um por si. Pegue pergaminhos e troque de artefato em pleno combate. Vence quem conseguir mais abates em 10 minutos.

Vale do Fim — Duas equipes, uma só rota. Proteja suas tropas, derrube a torre e abra caminho até o trono inimigo. Destrua o trono para vencer.

Quando a busca por partidas estiver disponível, procure adversários nos dois modos ao mesmo tempo ou escolha apenas um.
```

### Запуск · fr · Français

Заголовок анонса для закрытой страницы

```text
Dans la prochaine mise à jour
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 22/25

```text
Entraînement sans file
```

Первая строка для телефона · 53

```text
À Konoha, entraîne-toi ou choisis « Combat rapide » !
```

Description · 691/1000

```text
À Konoha, entraîne-toi ou choisis « Combat rapide » !

Rejoins un cercle d’entraînement à l’entrée du village. Choisis l’un des 10 héros et travaille tes combos sans passer par la file d’attente. Affronte 1 bot dans la Vallée et 3 dans l’Arène.

Arène des shinobis — Chacun pour soi ! Ramasse des parchemins et change d’artefact en plein combat. Le joueur qui réalise le plus d’éliminations en 10 minutes gagne.

Vallée de la Fin — Deux équipes, une seule voie. Protège tes troupes, détruis la tour et fraye-toi un chemin jusqu’au trône ennemi. Détruis-le pour gagner.

Quand la recherche de partie est disponible, cherche des adversaires dans les deux modes à la fois ou choisis-en un seul.
```

### Запуск · de · Deutsch

Заголовок анонса для закрытой страницы

```text
Im nächsten Update
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 23/25

```text
Üben ohne Warteschlange
```

Первая строка для телефона · 57

```text
Starte in Konoha dein Training oder wähle „Schnellkampf“!
```

Description · 660/1000

```text
Starte in Konoha dein Training oder wähle „Schnellkampf“!

Betritt am Dorfeingang einen Trainingskreis. Wähle einen von 10 Helden und übe deine Kombos ohne Warteschlange. Im Tal kämpfst du gegen 1 Bot, in der Arena gegen 3.

Shinobi-Arena — Jeder gegen jeden. Sammle Schriftrollen und wechsle mitten im Kampf dein Artefakt. Wer in 10 Minuten die meisten Kills erzielt, gewinnt.

Tal des Endes — Zwei Teams, eine Lane. Beschütze deine Truppen, zerstöre den Turm und kämpfe dich zum gegnerischen Thron durch. Zerstöre ihn, um zu gewinnen.

Wenn die Spielersuche verfügbar ist, kannst du in beiden Modi gleichzeitig nach Gegnern suchen oder einen Modus auswählen.
```

### Запуск · it · Italiano

Заголовок анонса для закрытой страницы

```text
Nel prossimo aggiornamento
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 19/25

```text
Allenati senza code
```

Первая строка для телефона · 47

```text
A Konoha, allenati o scegli «Battaglia rapida»!
```

Description · 643/1000

```text
A Konoha, allenati o scegli «Battaglia rapida»!

Entra in un cerchio di allenamento all’ingresso del villaggio. Scegli uno dei 10 eroi e prova le tue combo senza fare la coda. Affronta 1 bot nella Valle e 3 nell’Arena.

Arena shinobi — Tutti contro tutti. Raccogli pergamene e cambia artefatto nel vivo dello scontro. Vince chi ottiene più uccisioni in 10 minuti.

Valle dell'Epilogo — Due squadre, una sola corsia. Proteggi le tue truppe, abbatti la torre e fatti strada fino al trono nemico. Distruggilo per vincere.

Quando la ricerca di partite è disponibile, cerca avversari in entrambe le modalità contemporaneamente o scegline una sola.
```

### Запуск · pl · Polski

Заголовок анонса для закрытой страницы

```text
W następnej aktualizacji
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 18/25

```text
Trenuj bez kolejki
```

Первая строка для телефона · 59

```text
W wiosce Konoha zacznij trening lub wybierz „Szybka walka”!
```

Description · 634/1000

```text
W wiosce Konoha zacznij trening lub wybierz „Szybka walka”!

Wejdź do kręgu treningowego przy wejściu do wioski. Wybierz jednego z 10 bohaterów i ćwicz kombinacje ciosów bez czekania w kolejce. W Dolinie czeka na ciebie 1 bot, a na Arenie 3.

Arena shinobi — Każdy na każdego. Zbieraj zwoje i zmieniaj artefakty w trakcie walki. Wygrywa ten, kto zdobędzie najwięcej zabójstw w ciągu 10 minut.

Dolina Końca — Dwie drużyny, jedna aleja. Osłaniaj sojusznicze oddziały, zburz wieżę i przebij się do wrogiego tronu. Zniszcz go, by wygrać.

Gdy wyszukiwanie meczów jest dostępne, szukaj rywali w obu trybach naraz lub wybierz jeden z nich.
```

### Запуск · tr · Türkçe

Заголовок анонса для закрытой страницы

```text
Bir sonraki güncellemede
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 25/25

```text
Sıra beklemeden antrenman
```

Первая строка для телефона · 64

```text
Konoha’da antrenmana başla ya da “Hızlı savaş” seçeneğine dokun!
```

Description · 580/1000

```text
Konoha’da antrenmana başla ya da “Hızlı savaş” seçeneğine dokun!

Köyün girişindeki antrenman çemberlerinden birine gir. 10 kahramandan birini seç ve sıra beklemeden kombo çalış. Vadide 1 bot, arenada ise 3 bot seni bekliyor.

Şinobi Arenası — Herkes kendi başına. Parşömenleri topla ve savaş sırasında eserini değiştir. 10 dakikada en çok rakip öldüren kazanır.

Son Vadi — İki takım, tek koridor. Dost birlikleri koru, kuleyi yık ve düşman tahtına doğru ilerle. Kazanmak için tahtı yok et.

Eşleştirme açıkken iki modda aynı anda rakip arayabilir ya da tek bir mod seçebilirsin.
```

### Запуск · id · Bahasa Indonesia

Заголовок анонса для закрытой страницы

```text
Di pembaruan berikutnya
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 19/25

```text
Latihan tanpa antre
```

Первая строка для телефона · 52

```text
Dari Konoha, pilih latihan atau “Pertarungan cepat”!
```

Description · 579/1000

```text
Dari Konoha, pilih latihan atau “Pertarungan cepat”!

Masuk ke lingkaran latihan di gerbang desa. Pilih satu dari 10 hero dan asah kombo tanpa antre. Hadapi 1 bot di Lembah atau 3 bot di Arena.

Di Arena Shinobi, semua jadi lawan. Ambil gulungan dan ganti artefak sambil bertarung. Pemain dengan kill terbanyak dalam 10 menit menang.

Di Lembah Akhir, dua tim bertarung di satu jalur. Kawal minion timmu, robohkan menara, lalu terobos hingga ke takhta musuh. Hancurkan takhta untuk menang.

Saat pencarian lawan tersedia, cari lawan di kedua mode sekaligus atau pilih salah satu.
```

### Запуск · vi · Tiếng Việt

Заголовок анонса для закрытой страницы

```text
Trong bản cập nhật tới
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 24/25

```text
Luyện tập không xếp hàng
```

Первая строка для телефона · 47

```text
Từ Konoha, vào luyện tập hoặc chọn “Đấu nhanh”!
```

Description · 586/1000

```text
Từ Konoha, vào luyện tập hoặc chọn “Đấu nhanh”!

Bước vào vòng luyện tập ở cổng làng. Chọn một trong 10 tướng và luyện combo mà không phải xếp hàng. Bạn sẽ đấu với 1 bot ở Thung lũng hoặc 3 bot ở Đấu trường.

Đấu trường Shinobi — ai cũng là đối thủ. Nhặt cuộn thư và đổi cổ vật ngay trong trận. Ai có nhiều mạng hạ gục nhất trong 10 phút sẽ thắng.

Thung lũng Tận Cùng — hai đội, một đường. Hộ tống lính phe mình, phá trụ rồi tiến đến ngai vàng của địch. Phá hủy ngai vàng để chiến thắng.

Khi tính năng tìm trận mở, bạn có thể tìm đối thủ ở cả hai chế độ cùng lúc hoặc chọn một chế độ.
```

### Запуск · th · ไทย

Заголовок анонса для закрытой страницы

```text
ในอัปเดตถัดไป
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 21/25

```text
ฝึกได้เลยไม่ต้องรอคิว
```

Первая строка для телефона · 49

```text
จากโคโนฮะ ไปฝึกซ้อมหรือเลือก “ต่อสู้ด่วน” ได้เลย!
```

Description · 502/1000

```text
จากโคโนฮะ ไปฝึกซ้อมหรือเลือก “ต่อสู้ด่วน” ได้เลย!

เข้าไปในวงฝึกซ้อมตรงทางเข้าหมู่บ้าน เลือกฮีโร่จากทั้งหมด 10 ตัว แล้วฝึกคอมโบได้โดยไม่ต้องรอคิว ที่หุบเขามีบอต 1 ตัว ส่วนอารีนามี 3 ตัว

อารีนานินจา — ทุกคนคือคู่ต่อสู้ เก็บคัมภีร์และเปลี่ยนวัตถุโบราณระหว่างต่อสู้ ใครสังหารได้มากที่สุดใน 10 นาทีเป็นผู้ชนะ

หุบเขาสิ้นสุด — สองทีม หนึ่งเลน คุ้มกันครีปฝ่ายเรา ทำลายป้อมแล้วบุกไปให้ถึงบัลลังก์ศัตรู ทำลายบัลลังก์เพื่อคว้าชัย

เมื่อเปิดให้ค้นหาคู่ต่อสู้ จะค้นหาพร้อมกันทั้งสองโหมดหรือเลือกแค่โหมดเดียวก็ได้
```

### Запуск · ja · 日本語

Заголовок анонса для закрытой страницы

```text
次回のアップデートで
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 12/25

```text
順番待ちなしで練習しよう
```

Первая строка для телефона · 24

```text
木ノ葉の里からトレーニングか「クイック対戦」へ！
```

Description · 277/1000

```text
木ノ葉の里からトレーニングか「クイック対戦」へ！

里の入り口にある練習用の円に入り、10人のヒーローからひとりを選ぼう。順番待ちなしでコンボを練習できる。相手は谷ならボット1体、アリーナなら3体だ。

忍アリーナでは自分以外の全員が敵だ。巻物を拾い、戦いながら神器を交換しよう。10分間で最も多くの敵を倒せば勝利！

終末の谷では、ふたつのチームがひとつのレーンで激突。味方のミニオンを守り、タワーを壊して敵の玉座まで攻め込もう。玉座を破壊すれば勝利だ。

マッチングが利用できるときは、両モードで同時に対戦相手を探すことも、ひとつに絞ることもできる。
```

### Запуск · ko · 한국어

Заголовок анонса для закрытой страницы

```text
다음 업데이트에서
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 14/25

```text
대기 없이 바로 훈련하세요
```

Первая строка для телефона · 34

```text
나뭇잎 마을에서 훈련을 시작하거나 ‘빠른 대전’에 도전하세요!
```

Description · 339/1000

```text
나뭇잎 마을에서 훈련을 시작하거나 ‘빠른 대전’에 도전하세요!

마을 입구의 훈련 원 안에 들어가 영웅 10명 중 한 명을 고르세요. 대기 없이 콤보를 연습할 수 있어요. 계곡에서는 봇 1명, 아레나에서는 봇 3명을 상대해요.

닌자 아레나에서는 나를 뺀 모두가 적이에요. 두루마리를 줍고 전투 중에 유물을 교체하세요. 10분 동안 적을 가장 많이 처치한 플레이어가 승리해요.

종말의 계곡에서는 두 팀이 하나의 공격로에서 맞붙어요. 아군 미니언을 지키며 포탑을 무너뜨리고 적의 왕좌까지 진격하세요. 왕좌를 파괴하면 승리해요.

매칭이 열리면 두 모드에서 동시에 상대를 찾거나 한 모드만 선택할 수 있어요.
```

### Запуск · zh-cn · 简体中文

Заголовок анонса для закрытой страницы

```text
下次更新时
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 6/25

```text
训练无需排队
```

Первая строка для телефона · 19

```text
从木叶出发，去训练或加入“快速对战”！
```

Description · 211/1000

```text
从木叶出发，去训练或加入“快速对战”！

走进村口的训练圈，从10名英雄中任选一名，无需排队就能练习连招。山谷里有1个机器人等你挑战，竞技场里有3个。

忍者竞技场里，除了你，人人都是对手。拾取卷轴，边战斗边更换神器。10分钟内击杀数最多的玩家获胜。

终结之谷里，两支队伍在同一条路线上交锋。掩护己方小兵，摧毁防御塔，一路攻到敌方王座前。摧毁王座即可获胜。

开放匹配时，你可以同时在两种模式中寻找对手，也可以只选一种。
```

### Запуск · zh-tw · 繁體中文

Заголовок анонса для закрытой страницы

```text
下次更新時
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 5/25

```text
訓練免排隊
```

Первая строка для телефона · 19

```text
從木葉出發，去訓練或加入「快速對戰」！
```

Description · 211/1000

```text
從木葉出發，去訓練或加入「快速對戰」！

走進村口的訓練圈，從10名英雄中任選一名，不用排隊就能練習連招。山谷裡有1個機器人等你挑戰，競技場裡有3個。

忍者競技場裡，除了你，人人都是對手。拾取卷軸，邊戰鬥邊更換神器。10分鐘內擊殺數最多的玩家獲勝。

終結之谷裡，兩支隊伍在同一條路線上交鋒。掩護我方小兵，摧毀防禦塔，一路攻到敵方王座前。摧毀王座即可獲勝。

開放配對時，你可以同時在兩種模式中尋找對手，也可以只選一種。
```

### Запуск · ar · العربية

Заголовок анонса для закрытой страницы

```text
في التحديث القادم
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 16/25

```text
تدرّب بلا انتظار
```

Первая строка для телефона · 50

```text
انطلق من كونوها إلى التدريب أو اختر «معركة سريعة»!
```

Description · 516/1000

```text
انطلق من كونوها إلى التدريب أو اختر «معركة سريعة»!

قف في دائرة التدريب عند مدخل القرية. اختر بطلك من بين 10 أبطال وتمرّن على تسديد ضربات متتالية بلا انتظار. كم روبوتًا ستواجه؟ 1 في الوادي و3 في الحلبة.

في حلبة الشينوبي، الجميع خصومك. التقط اللفائف وبدّل القطع الأثرية أثناء القتال. يفوز من يحقق أكبر عدد من القتلات خلال 10 دقائق.

في وادي النهاية يتواجه فريقان في مسار واحد. احمِ جنودك واهدم البرج وشقّ طريقك إلى عرش العدو. دمّر العرش لتفوز.

عندما يتاح البحث عن خصوم، يمكنك البحث في النمطين معًا أو اختيار أحدهما.
```

### Запуск · hi · हिन्दी

Заголовок анонса для закрытой страницы

```text
अगले अपडेट में
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 24/25

```text
बिना कतार के अभ्यास करें
```

Первая строка для телефона · 57

```text
कोनोहा से अभ्यास के लिए निकलें या “त्वरित मुकाबला” चुनें!
```

Description · 614/1000

```text
कोनोहा से अभ्यास के लिए निकलें या “त्वरित मुकाबला” चुनें!

गाँव के प्रवेश द्वार पर बने अभ्यास घेरे में खड़े हों। 10 नायकों में से एक को चुनें और बिना कतार में लगे कॉम्बो का अभ्यास करें। घाटी में 1 बॉट और अखाड़े में 3 बॉट आपका इंतज़ार कर रहे हैं।

शिनोबी अखाड़ा — यहाँ हर कोई आपका विरोधी है। लड़ते हुए स्क्रॉल उठाएँ और अवशेष बदलें। जो 10 मिनट में सबसे ज़्यादा किल करेगा, वही जीतेगा।

अंत की घाटी — दो टीमें, एक लेन। अपने सैनिकों को बचाते हुए दुश्मन का टावर गिराएँ और उसके सिंहासन तक पहुँचें। जीतने के लिए सिंहासन तोड़ दें।

जब मैच खोजने की सुविधा उपलब्ध हो, तो दोनों मोड में एक साथ विरोधी खोजें या कोई एक मोड चुनें।
```

### Запуск · nl · Nederlands

Заголовок анонса для закрытой страницы

```text
In de volgende update
```

Name · 18/50

```text
War of the Shinobi
```

Promotional text · 21/25

```text
Train zonder wachtrij
```

Первая строка для телефона · 44

```text
Ga in Konoha trainen of kies ‘Quick battle’!
```

Description · 655/1000

```text
Ga in Konoha trainen of kies ‘Quick battle’!

Stap bij de dorpsingang in een trainingscirkel. Kies een van de 10 helden en oefen je combo’s zonder wachtrij. In de vallei neem je het op tegen 1 bot en in de arena tegen 3.

Shinobi Arena — Iedereen tegen iedereen. Verzamel boekrollen en wissel tijdens het gevecht van artefact. Wie in 10 minuten de meeste kills maakt, wint.

Valley of the End — Twee teams, één lane. Bescherm je troepen, vernietig de toren en vecht je een weg naar de vijandelijke troon. Vernietig de troon om te winnen.

Als matchmaking beschikbaar is, kun je in beide speltypen tegelijk naar tegenstanders zoeken of één speltype kiezen.
```

## Архив вариантов A и B для V4 · 31 декабря 2026

**Основа нового комплекта — вариант A.** Лимиты Name, Promotional text и Description повторно прочитаны в Game details 02.01.2027. Считаются пробелы, пунктуация и LF без завершающего перевода строки. Для первой строки отдельного поля и предела нет. Она уже входит в Description. Видимая часть зависит от устройства. На экране переводов проверить лимиты RU повторно при добавлении языка.

| Вариант | Name / 50 | Promotional text / 25 | Первая строка | Description / 1000 |
|---|---:|---:|---:|---:|
| A · RU | 12 | 19 | 44 | 578 |
| A · EN | 18 | 21 | 43 | 611 |
| B · RU | 12 | 16 | 50 | 537 |
| B · EN | 18 | 20 | 47 | 531 |

### A · RU

Name · только в переводе RU

```text
Война шиноби
```

Promotional text

```text
Тренировка с ботами
```

Первая строка для телефона

```text
Начни с тренировки или выбери «Быстрый бой».
```

Description

```text
Начни с тренировки или выбери «Быстрый бой».

В Конохе у входа два тренировочных круга. Встань в один из них и выбери героя. Играй без очереди против одного бота в Долине или трёх на Арене.

На Арене шиноби каждый сам за себя. Успей схватить артефакт и набери больше всех убийств за 10 минут.

В Долине Завершения две команды сражаются на одной линии. Пусти союзных бойцов вперёд, снеси башню и уничтожь вражеский трон.

Когда поиск доступен, нажми «Быстрый бой», чтобы искать соперников в обоих режимах. Чтобы выбрать сторону в Долине, встань в круг слева или справа от дороги.
```

### A · EN

Name · базовое поле

```text
War of the Shinobi
```

Promotional text

```text
Practice against bots
```

Первая строка для телефона

```text
Start with training or choose Quick battle.
```

Description

```text
Start with training or choose Quick battle.

Look for two training circles at the entrance to Konoha. Step into one and pick a hero. Face one bot in the Valley or three in the Arena without waiting for other players.

Shinobi Arena is a free-for-all. Race to grab an artifact and score the most kills in 10 minutes.

In Valley of the End, two teams fight in a single lane. Let your minions go first, take down the tower and destroy the enemy throne.

When matchmaking is available, choose Quick battle to search both modes. To pick a side in the Valley, step into a circle on the left or right side of the road.
```

Вариант B от 31.12 оставлен для будущего группового теста. Используются те же два имени. На первый выпуск выбран A.

### B · RU

Первая строка уже входит в описание. В поле Promotional text вставить только эту фразу.

```text
В бой с друзьями
```

Описание

```text
Выбери героя и реши с друзьями, кто пойдёт первым.

В Долине Завершения две команды сражаются на одной линии. Атакуй башню вместе с волной своих бойцов, пока друг оттесняет защитников. Для победы разрушьте вражеский трон.

На Арене шиноби даже друзья становятся соперниками. Рискнёшь забрать артефакт, пока за ним охотится другой игрок? Побеждает тот, кто за 10 минут наберёт больше всех убийств.

Хотите играть за одну команду? Соберите группу из 2–5 игроков. В деревне каждому нужно открыть «Любой режим» и выбрать «Долина Завершения».
```

### B · EN

Первая строка уже входит в описание. В поле Promotional text вставить только эту фразу.

```text
Team up with friends
```

Описание

```text
Pick your hero and decide who leads the charge.

In Valley of the End, a single lane leads to the enemy throne. Push with your minions while a friend holds off the defenders. Break through the tower and destroy the throne to win.

In Shinobi Arena, even friends are rivals. Will you grab the artifact or wait for another player to make the first move? Whoever gets the most kills in 10 minutes wins.

Want to fight on the same side? Form a party of 2–5, then have everyone open Any mode in the village and choose Valley of the End.
```

### Сменные строки

Вставлять только при совпадении набора форматов с принятой картой. В основную версию A размер боя можно не добавлять. Замена последнего абзаца B для выбора кругами работает и на V3. При отсутствии общего поиска в A заменить также первую и последнюю строки. В №57 у хоста другая панель. Все замены в таблице ниже относятся только к версии с деревней.

| Где | RU | EN |
|---|---|---|
| Размеры | Арена на 2, 4, 6 или 8 игроков. Долина от 1×1 до 5×5. | Play Arena with 2, 4, 6 or 8 players, or the Valley from 1v1 to 5v5. |
| A, начало без кнопки | Попробуй героя в бою с ботами. | Try a hero against bots. |
| A, финал без кнопки | Для боя с игроками встань в круг выбранного режима. | Step into a match circle to face other players. |
| B, финал без фильтра | Для совместной атаки встаньте на свободные круги одной стороны в одном ряду Долины. | To fight together, choose open circles on the same side of the same Valley row. |

## Основания для текстов V4 от 31 декабря 2026

Срез `e907e49` обозначен как V3, сборки 04–05 `fe3d251` и 04–06 `87e1687` как V4. «Открыта» означает доступ в интерфейсе и разрешение сервером на конкретной сборке. Это не описание облачной версии 57. При старте выделяем один общий вход и два фильтра. В V4 точный выбор сохранён, крупные составы не рекламируем как основной способ найти первую игру.

| Функция | Есть в сборке | Открыта на старте V4 | Можно упоминать | Источник в дереве кандидата |
|---|---|---|---|---|
| Деревня и круги | V3, V4 | Да, 50 боевых мест и 2 отдельных входа в тренировку | Да, без обещания вместимости матча по числу кругов | `Config/VillageLobby`, `HostLobbyController`, `VillageService` |
| «Быстрый бой» | Только V4 | Да, одиночный вход и согласованный выбор группы | Только для проверенной V4. Нет гарантии времени или автостарта с ботами | `HostLobbyController`, `QuickPlay`, `VillageQueue.validSearch`, `Matchmaking.reduce` |
| Арена шиноби | V3, V4 | Каждый за себя, 2, 4, 6, 8 | Да. 600 с, больше убийств, затем меньше смертей, затем больше урона. Полное равенство лидеров даёт ничью | `Battlefields`, `MatchSizes`, `ArenaRules.better/rank`, `ArenaService`, `ArenaLootService` |
| Долина Завершения | V3, V4 | Одна линия, 1×1, 2×2, 3×3, 4×4, 5×5 | Да. Уничтожить трон противника. Круг определяет сторону | `VillageLobby`, `VillageService`, `LobbyTicket`, `MatchService` |
| Группа друзей | V3, V4 с разными правилами | В V4 фильтр Долины для группы до пяти человек, согласие каждого. «Любой режим» допускает бой друг против друга | Совместная тактика. Фильтр одной стороны только V4, без гарантии доставки. На разных кругах можно намеренно разделиться | `VillageParty`, `VillageQueue`, `Matchmaking`, `LobbyTransport` |
| Тренировки | V3, V4 | Долина против одного бота, Арена против трёх. Вход по одному | Да. Условия боя те же, соревновательных наград нет | `MatchSizes.Training`, `LobbyTicket`, `TrainingBots`, `AccountService.finish` |
| Выбор героя | V3, V4 | В списке десять, выбор после подбора | Да, без обещания конкретной лицензии или состава навсегда | `HeroSelectionController.heroes` и проверка `HeroService` по `HeroConfig.Heroes` |
| Сенсорное управление | V3, V4 | Телефоны, планшеты и ПК включены на странице | Наличие управления подтверждено. Удобство, стабильность и FPS на реальных устройствах ещё проверяются | `TouchSkills`, `InputController`, тесты интерфейса 05 и Advanced settings |
| Classic | Код сохранён | Закрыт | Нет | `Battlefields.classicInLobby=false`, фильтр `LobbyTicket`, нет размеров в `MatchSizes` |

Проверки прошли локально на двух поколениях подбора. По [плану запуска](04-FAST-MATCHMAKING.md) оба тренировочных круга доступны сразу, через 30 с ожидания подбор также предлагает тренировку. Клиент рисует круги из `VillageLobby.Pads`, а вызов `QuickPlay` для одиночного входа передаёт Any. Сервер проверяет заявку и состав, приёмник сверяет режим с карточками, размер, уникальность пользователей и принадлежность пришедшего. В обоих направлениях приняты 9 точных форматов и 2 тренировочных билета. Один участник поиска не начал бой сам через 30 секунд, потребовался явный выбор тренировки. Когда заявки поступили одновременно, двое попали на Арену. Из трёх двое начали бой, третий остался в очереди. Четверо попали в Долину 2×2. Это примеры подбора, без обещания, что следующая группа получит тот же результат.

## История проверки Creator Dashboard

Проверено без сохранения 30.12.2026. [Обзор игры](https://create.roblox.com/dashboard/creations/experiences/10777385746/overview) и [стартовое место](https://create.roblox.com/dashboard/creations/experiences/10777385746/places/104539598284440/configure) указывают на одну игру. В таблице зафиксированы наблюдения, без снимков и данных аккаунта.

| Раздел | Фактическое состояние | Действие при отдельном согласовании |
|---|---|---|
| [Game details](https://create.roblox.com/dashboard/creations/experiences/10777385746/game-details) | Видимое имя «Война шиноби» (12/50), промострока пустая, русское описание 262/1000 про тест вдвоём, двух героев, три линии, клавиатуру и мышь | Сверить базовый английский текст и отображение RU. Оставить написание War of the Shinobi |
| Basic Settings места | Имя War of the Shinobi. То же старое русское описание. Интерфейс предупреждает о связи имени и описания с игрой | Не обновлять дважды. После одной операции перечитать оба представления и страницу обычного клиента |
| [Localization](https://create.roblox.com/dashboard/creations/experiences/10777385746/localization/translation) | Source Language English. В Information для English US и UK нет переведённого содержимого, Target Languages пуст. Отдельная RU-запись не подтверждена | Не считать русскую подпись Dashboard сохранённым переводом. Проверить предпросмотр обеих локалей после переноса |
| Категория | Genre без выбранного значения, Subgenre None. Интерфейс предупреждает об интервале 3 месяца | Предлагаю **Action → Battlegrounds & Fighting**. Обе карты построены вокруг боя героев, на Арене важен счёт, в Долине есть командная цель |
| [Manage audience](https://create.roblox.com/dashboard/creations/experiences/10777385746/manage-audience) | Overview показывает Private для доступа и охвата. В Manage access выбран Playtest, Early testers включён по умолчанию, Playtesters выключен, Public выключен | При существующем доступе закрытый тест ограничен кругом допущенных. Владелец отдельно решает, кого добавлять |
| [Advanced settings](https://create.roblox.com/dashboard/creations/experiences/10777385746/advanced-settings) | All ages, All regions, Free to Play. Desktop, Mobile и Tablet включены. Console и VR выключены. Access control for places — Fully Open | Это фильтры игры. Приватность, проверки возраста, рейтинг и региональные решения платформы действуют отдельно. Перед изменением допуска проверить все телепорты |
| [Content rating](https://create.roblox.com/dashboard/creations/experiences/10777385746/content-rating) | Global (Default) — Content May Vary. IARC Not started. Dashboard просит заполнить имя, описание и жанр до анкеты. Итоговых локальных рейтингов нет | Владелец проверяет содержание, частоту боёв и визуальные эффекты, ответы и перечень регионов в Preview. Нельзя обещать доступ всем возрастам и странам |
| [Access места](https://create.roblox.com/dashboard/creations/experiences/10777385746/places/104539598284440/access) | Maximum Visitor Count **10**, Social Slots Automatic | Цель деревни 30 после проверки совместимой карты и вывода старого лобби. Размер матча остаётся отдельным |
| [Icon](https://create.roblox.com/dashboard/creations/experiences/10777385746/places/104539598284440/icon), [Thumbnails](https://create.roblox.com/dashboard/creations/experiences/10777385746/places/104539598284440/thumbnails) | В превью стандартная заглушка. В Home Page и Experience Detail Page пользовательских обложек не показано. Видео отсутствует. Явного решения модерации по будущим изображениям нет | Получить согласование точных кадров для карточки и отдельно рекламы. Проверить модерацию каждого файла и обе поверхности |
| [Permissions → Assets](https://create.roblox.com/dashboard/creations/experiences/10777385746/permissions) | Из 101 записи 92 Audio. Множество ID совпало с 78 в HeroVoice, 12 в NagatoAudio и двумя голосовыми пакетами. Включены оба звука с прежними ошибками Studio из `PERFORMANCE-07` | Технический доступ игры виден. Фактическое воспроизведение, отсутствие отказов модерации и разрешение на использование вне игры проверяются отдельно |
| Game details → API services | Enable Studio access to API services выключен. Enable Mesh / Image APIs отмечен, элемент недоступен для редактирования, видна подсказка о требованиях проверки | Не включать Studio-доступ для тестов. Проверить основной и резервный пути портретов, мешей и эффектов в новом обычном клиенте, включая нехватку памяти |

## Перенос текстов и выбор аудитории

**Повторная проверка 02.01.2027.** [Правила публикации](https://create.roblox.com/docs/production/publishing/publish-games-and-places) и [расширения аудитории](https://create.roblox.com/docs/production/publishing/kids-and-select) разделяют закрытое тестирование, выпуск для 16+ и допуск Kids / Select. Для первого публичного шага требуются аккаунт в надлежащем состоянии от двух дней, возрастная проверка и ответ об ограниченном контенте. Для Kids / Select нужны дополнительные проверки, подходящая возрастная категория, 2FA, оценка платформы, подтверждение личности по применимым правилам, сбор либо подходящая подписка. Для Kids допускаются Minimal и Mild, для Select также Moderate. Обычная оценка требует 100 уникальных вовлечённых пользователей за 60 дней. Присвоение возрастной категории, [местные рейтинги](https://create.roblox.com/docs/production/promotion/content-ratings) и [ограничения стран](https://create.roblox.com/docs/production/promotion/regional-content-availability) проверять отдельно. Подробности предыдущей проверки сохранены ниже.

1. Подтвердить у владельца сборку, первый экран, анонс или релизный комплект, английское имя, целевые страны, объём допуска для беты и отдельно разрешение на каждый вид использования медиа. Без отдельного решения ничего не менять.
2. В закрытом предпросмотре после допуска сохранить прежние значения и порядок изображений в приватной карточке изменения. В [Localization](05-LOCALIZATION.md) различать язык интерфейса игры и Source Language страницы. В Dashboard выбран English. Перенести проверенный EN и добавить RU через Localization → Information. Проверить, есть ли отдельное поле локализации промостроки. Если его нет, согласовать единый короткий EN. Не менять язык исходника на основании переведённого заголовка Dashboard.
3. Для остальных языков проекта по `LocalizationText.columns` проверить доступные локали Roblox и сопоставить es, pt, fr, de, it, pl, tr, id, vi, th, ja, ko, zh-cn, zh-tw, ar, hi. Передать редактору одобренный EN, RU и словарь кнопок из `Locales/Village` и `Locales/QuickPlay`. Подтвердить каждый перевод, цифры, название, условия победы и лимиты. Не переносить автоперевод без вычитки. Если языка нет, проверить реально показанный резервный вариант.
4. На узком телефоне, планшете и ПК сравнить выдачу, полную страницу и первый вход. Проверить арабское направление, тайский перенос, обе китайские письменности и отсутствие обрезки CTA. Сверить с кнопками в деревне. При отказе вернуть только прежние одобренные поля по [инструкции](08-ROLLBACK.md). Игровые каталоги в этапе 08 не меняются.

### Условия Roblox на 30 декабря 2026

| Охват | Условия и границы |
|---|---|
| Выбранный первый шаг — закрытая проверка | Сохранить Playtest. Редакторы уже могут тестировать по своим правам. Для Early testers предусмотрены до 10 подходящих друзей с учётом возраста и Trusted Friends. При приглашении Roblox может потребовать проверку возраста. Для приглашающего 18+ обычный диапазон друзей начинается с 16 лет. Для других возрастов сверять таблицу Roblox. Учитывать родительские ограничения и запрет Restricted для несовершеннолетних. Лимит приглашений независим от числа мест сервера. |
| Позже — Playtesters | Требуются отдельное разрешение на изменение доступа и проверка условий, которые Dashboard предъявляет к смене аудитории. После включения добавляет пользователей с правом Playtest. Проверить разрешённый вход и отказ постороннему. Friends во вкладке Public и исключение из рекомендаций не заменяют закрытый список. |
| Позже — релиз 16+ и Trusted Friends | Аккаунт в надлежащем состоянии от двух дней, проверка возраста через лицо или документ, достоверный ответ о возрастных ограничениях. При отсутствии ограниченного контента возможен Content May Vary для проверенных 16+. Иначе заполнить всю анкету, учитывать результат вплоть до Restricted для подтверждённых 18+. Условия релиза также сверять при обновлении выпущенной игры и смене аудитории. |
| Расширение до Kids и Select | Дополнительно проверка владельца по возрасту (для совершеннолетних документ), 2FA, полная анкета, допустимый рейтинг Minimal, Mild или Moderate (9+), оценка платформы. Обычная проверка предусматривает 100 уникальных высокововлечённых игроков за 60 дней. Условие публикации — два последовательных месяца Plus или Premium либо предусмотренный сбор. Стандартный сбор 1 000 Robux с условиями возврата, ускоренное рассмотрение отдельное и необязательное. Для раннего теста его не закладывать. |

### Первичные источники

Проверено 30.12.2026. [Описание, публикация, возрастные группы, доступ](https://create.roblox.com/docs/production/publishing/publish-games-and-places) · [Kids и Select](https://create.roblox.com/docs/production/publishing/kids-and-select) · [Рейтинги](https://create.roblox.com/docs/production/promotion/content-ratings) · [Региональные ограничения](https://create.roblox.com/docs/production/promotion/regional-content-availability) · [Настройки](https://create.roblox.com/docs/projects/configure-games) · [Жанры](https://create.roblox.com/docs/production/publishing/experience-genres) · [Иконки](https://create.roblox.com/docs/production/publishing/experience-icons) · [Обложки](https://create.roblox.com/docs/production/publishing/thumbnails) · [Доступ к ресурсам](https://create.roblox.com/docs/projects/assets/privacy).

Метаданные должны соответствовать реальной игре и подходить широкой аудитории. Для иконки нужен квадрат от 512×512, для обложек формат 16∶9, ориентир 1920×1080. Выбран PNG. Для обложек также допускаются JPG, GIF, TGA и BMP. На странице деталей допускается до 10 изображений или видео, каждый файл проходит модерацию. Для первой пары использовать две разные игровые ситуации. Схемы SVG предназначены только для планирования съёмки.
