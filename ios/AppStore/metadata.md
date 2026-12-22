# Bhaktividya: App Store Connect

What to enter in App Store Connect, field by field. Limits are Apple's; every
text below fits them (`python3 ios/AppStore/check.py` counts).

## App information

| Field | Value |
|---|---|
| Name | Bhaktividya (ru: Бхактивидья, uk: Бхактівідья) |
| Bundle ID | pro.intentio.shravanam |
| SKU | shravanam-ios |
| Primary language | English (U.S.) |
| Localizations | English (U.S.), Russian, Ukrainian |
| Primary category | Education |
| Secondary category | Lifestyle |
| Content rights | "Contains third-party content": Yes, with the rights to use it (see Review notes) |
| Age rating | Every question "None" / "No" → 4+ |
| Price | Free |
| Privacy Policy URL | https://bhaktividya.intentio.pro/privacy/ |
| Support URL | https://bhaktividya.intentio.pro/support/ |
| Marketing URL | (empty) |
| Copyright | 2026 Ihor Melnyk |

## App Privacy ("nutrition label")

Matches `ios/Sources/PrivacyInfo.xcprivacy`.

- Do you or your third-party partners collect data from this app? **Yes**
- **Identifiers → User ID**: App Functionality · Linked to the user: Yes · Used for tracking: No
- **Usage Data → Product Interaction**: App Functionality · Linked to the user: Yes · Used for tracking: No
- Nothing else (no contact info, location, health, purchases, diagnostics, etc.)

## Export compliance

`ITSAppUsesNonExemptEncryption = NO` is in Info.plist: HTTPS only, nothing to answer per build.

## Review notes (App Review Information)

- Sign-in required: **No**
- Contact: Ihor Melnyk, jastinog.ft@gmail.com
- Notes:

> Bhaktividya is a free audio library of lectures on bhakti-yoga by A. C. Bhaktivedanta Swami Prabhupada and his disciples. There is no sign-up: the app creates an anonymous id to sync listening progress between the user's devices through iCloud Keychain. Settings → Delete My Data erases it from our server and the device.
>
> Audio is streamed from our own server (bhaktividya.intentio.pro). [Add here: on what terms the recordings are used, e.g. "The lectures are published with the permission of …", and attach the permission letter.]
>
> To try it: open any topic on Home and tap Play; the mini player appears above the tab bar. Downloads work offline from the Downloads tab. Audio keeps playing in the background and on the lock screen (UIBackgroundModes: audio).

---

## English (U.S.)

**Subtitle** (30)
Lectures, books & letters

**Promotional text** (170)
Thousands of lectures by Srila Prabhupada and his disciples. Pick up where you stopped, download for the road, and keep your listening in sync on all your devices.

**Keywords** (100)
prabhupada,krishna,bhagavad gita,bhakti,bhagavatam,kirtan,japa,vedic,lecture,yoga,spiritual,audio

**Description** (4000)
Bhaktividya means "knowledge of bhakti". This app gathers lectures by A. C. Bhaktivedanta Swami Prabhupada and his disciples in one calm, focused place to listen.

LISTEN YOUR WAY
• More than ten thousand lectures in English and Russian: Bhagavad-gita, Srimad-Bhagavatam, seminars, conversations, kirtans and more
• Browse by lecturer and topic, or search lecturers, topics and lectures by name or verse
• Every topic remembers where you stopped, so you can always pick up the thread
• Adjustable speed, skip back and forward, sleep timer
• Rewind after a pause: come back to a lecture and hear the last few seconds again
• An optional vinyl sound, for the warmth of an old record

TAKE IT WITH YOU
• Download whole topics and listen offline: on the road, on a walk, on a flight
• Choose whether downloads may use mobile data
• Plays in the background and from the lock screen

KEEP TRACK
• History of everything you have heard
• Bookmarks at exact moments in a lecture
• A shelf for topics you want to hear, are hearing or have finished
• A listening calendar that shows how much you heard each day
• Pin the lecturers you return to

NO ACCOUNT, NO ADS
There is no sign-up. Your progress syncs between your devices through iCloud Keychain. No ads, no tracking, no third-party analytics. You can erase your data at any time in Settings.

The app speaks English, Russian and Ukrainian.

**What's New** (first version: not shown)

---

## Russian

**Name**
Бхактивидья

**Subtitle** (30)
Лекции, книги и письма

**Promotional text** (170)
Тысячи лекций Шрилы Прабхупады и его учеников. Продолжайте с того места, где остановились, скачивайте в дорогу и слушайте на всех своих устройствах.

**Keywords** (100)
прабхупада,кришна,бхагавад-гита,бхакти,бхагаватам,киртан,джапа,веды,лекции,йога,сатсанг,аудио

**Description** (4000)
«Бхактивидья» значит «знание бхакти». В этом приложении собраны лекции А. Ч. Бхактиведанты Свами Прабхупады и его учеников — в одном спокойном месте, где удобно слушать.

СЛУШАЙТЕ ТАК, КАК ВАМ УДОБНО
• Больше десяти тысяч лекций на русском и английском: «Бхагавад-гита», «Шримад-Бхагаватам», семинары, беседы, киртаны и многое другое
• Лекторы и темы, поиск лекторов, тем и лекций по названию или стиху
• Каждая тема помнит, где вы остановились, — всегда можно продолжить
• Скорость воспроизведения, перемотка назад и вперёд, таймер сна
• Отмотка после паузы: вернувшись к лекции, вы услышите последние секунды ещё раз
• Звук винила — по желанию, для тепла старой пластинки

БЕРИТЕ С СОБОЙ
• Скачивайте темы целиком и слушайте без интернета: в дороге, на прогулке, в самолёте
• Выбирайте, можно ли загружать через мобильную сеть
• Воспроизведение в фоне и с экрана блокировки

ВСЁ ПОД РУКОЙ
• История всего, что вы слушали
• Закладки на нужных моментах лекции
• Полка: что хотите послушать, что слушаете, что уже прослушали
• Календарь слушания — сколько вы слушали каждый день
• Закрепляйте любимых лекторов

БЕЗ АККАУНТА И РЕКЛАМЫ
Регистрация не нужна. Прогресс синхронизируется между вашими устройствами через Связку ключей iCloud. Нет рекламы, отслеживания и сторонней аналитики. Удалить свои данные можно в любой момент в Настройках.

Приложение говорит на русском, украинском и английском.

---

## Ukrainian

**Name**
Бхактівідья

**Subtitle** (30)
Лекції, книги та листи

**Promotional text** (170)
Тисячі лекцій Шріли Прабгупади та його учнів. Продовжуйте з того місця, де зупинилися, завантажуйте в дорогу й слухайте на всіх своїх пристроях.

**Keywords** (100)
прабгупада,крішна,бгаґавад-ґіта,бгакті,бгаґаватам,кіртан,джапа,веди,лекції,йога,сатсанг,аудіо

**Description** (4000)
«Бхактівідья» означає «знання бгакті». У цьому застосунку зібрано лекції А. Ч. Бгактіведанти Свамі Прабгупади та його учнів — в одному спокійному місці, де зручно слухати.

СЛУХАЙТЕ ТАК, ЯК ВАМ ЗРУЧНО
• Понад десять тисяч лекцій російською та англійською: «Бгаґавад-ґіта», «Шрімад-Бгаґаватам», семінари, бесіди, кіртани та багато іншого
• Лектори й теми, пошук лекторів, тем і лекцій за назвою чи віршем
• Кожна тема пам'ятає, де ви зупинилися, — завжди можна продовжити
• Швидкість відтворення, перемотування назад і вперед, таймер сну
• Відмотування після паузи: повернувшись до лекції, ви почуєте останні секунди ще раз
• Звук вінілу — за бажанням, для тепла старої платівки

БЕРІТЬ ІЗ СОБОЮ
• Завантажуйте теми цілком і слухайте без інтернету: у дорозі, на прогулянці, у літаку
• Обирайте, чи можна завантажувати через мобільну мережу
• Відтворення у фоні та з екрана блокування

УСЕ ПІД РУКОЮ
• Історія всього, що ви слухали
• Закладки на потрібних моментах лекції
• Полиця: що хочете послухати, що слухаєте, що вже прослухали
• Календар слухання — скільки ви слухали щодня
• Закріплюйте улюблених лекторів

БЕЗ АКАУНТА Й РЕКЛАМИ
Реєстрація не потрібна. Прогрес синхронізується між вашими пристроями через Зв'язку ключів iCloud. Немає реклами, відстеження та сторонньої аналітики. Видалити свої дані можна будь-коли в Налаштуваннях.

Застосунок розмовляє українською, російською та англійською.
