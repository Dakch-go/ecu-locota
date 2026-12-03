# Figma прототипін жинау нұсқаулығы (≈15–20 минут)

Экрандар мен дизайн-жүйе дайын: `diagrams/ui/*.png`, басылатын HTML нұсқасы: `diagrams/ui/prototype.html`.
Figma-да бір рет жинап, сілтемені `prototype.txt` пен README-ге қою керек.

## 1. Файл және беттер
1. figma.com → **New design file** → атауы: `ECU LocOTA — прототип`.
2. Екі бет (Page) жасаңыз: `Design system` және `Prototype`.

## 2. Дизайн-жүйе (Design system беті)
1. **Түстер:** палитрадағы түстерді (00-design-system.png) Local styles → Color styles ретінде қосыңыз:
   Primary `#C8102E`, Primary dark `#8F0B20`, Sidebar `#141B2B`, Text `#1B2333`, Muted `#6B7486`,
   Background `#F4F6FA`, Success `#1F8A4C`, Warning `#B7791F`, Error `#C53030`, Line `#E3E7EF`.
2. **Қаріптер:** Text styles: H1 24 Bold, H2 16 Bold, Body 14 Regular, Caption 12 Regular (Inter немесе Segoe UI).
3. **Компоненттер** (Create component, Ctrl+Alt+K):
   - `Button/Primary` — қызыл фон, ақ мәтін, радиус 8, padding 10×18;
   - `Button/Secondary` — ақ фон, қызыл жиек; `Button/Ghost` — ақ фон, сұр жиек;
   - `Input` — ақ фон, жиек `#CFD6E3`, радиус 8; `Input/Error` — жиек `#C53030`;
   - `Card` — ақ фон, жиек `#E3E7EF`, радиус 10; `Badge/ok|warn|bad`;
   - `Sidebar` — 240 px, фон `#141B2B`, мәзір пункттері.

## 3. Экрандар (Prototype беті)
1. 10 PNG файлды (`01-login.png` … `10-campaign-monitor.png`) Figma-ға тартып әкеліңіз.
2. Әр суретті таңдап → **Frame selection** (Ctrl+Alt+G) → фрейм атауын файл атымен бірдей қойыңыз (`01-login` т.б.).
3. Әр экранда негізгі батырмалардың үстіне жоғарыдағы компоненттердің данасын (instance) қойыңыз (мысалы, «Кіру», «Жүктеу», «Пакет жинау»). Сонда экрандарда бірдей компонент қолданылады және қорғауда өзгерту оңай болады.

## 4. Байланыстар (Prototype режимі)
**Prototype** қойындысына өтіп, батырмадан келесі фреймге сызықпен қосыңыз (On click → Navigate to):

| Қай экранда | Батырма | Қайда өтеді |
|---|---|---|
| 01-login | «Кіру» | 03-dashboard |
| 01-login | «(қате құпиясөз сценарийі)» | 02-login-error |
| 02-login-error | «Кіру» | 03-dashboard |
| 03-dashboard | «Ресурс файлын жүктеу» | 04-upload-resource |
| 04-upload-resource | «Жүктеу» | 06-translate-editor |
| 04-upload-resource | «Басқа блоктың файлын таңдау» | 05-upload-error |
| 05-upload-error | «Басқа файл таңдау» | 04-upload-resource |
| 06-translate-editor | «Қатесіздерін бекіту» | 07-translate-approved |
| 07-translate-approved | «Пакет жинау» (қазақша) | 08-package-signed |
| 08-package-signed | «OTA науқанын құру →» | 09-campaign-new |
| 09-campaign-new | «Іске қосу» | 10-campaign-monitor |
| 10-campaign-monitor | «Тоқтата тұру» | 01-login (сценарийдің басы) |

Flow starting point: `01-login`. Device: Desktop 1440×900.

## 5. Жариялау
1. Жоғарғы оң жақтағы **Share** → **Anyone with the link → can view**.
2. **Present** (▶) → **Copy link** → сілтемені `prototype.txt` және README-дегі «7. Интерфейс» бөліміне қойыңыз.
3. Сілтемені басқа браузерде (жасырын терезеде) ашып тексеріңіз.

## Қорғауға дайындық
Өзгеріс сұрауларына дайын жауаптар:
- **«Kaspi Pay арқылы төлем қосу»** → 09-campaign-new экранына «Төлем» картасын қосу (тек ақылы жаңартуларға), 10-campaign-monitor-ге «Төлем күйі» бағаны.
- **«Қосымша үш тілде жұмыс істесін»** → Sidebar-ға тіл ауыстырғыш (KZ/RU/EN), 07-translate-approved кестесіне жаңа тіл жолдары.
- **«Жаңа рөл: Аудитор, тек көреді»** → 03-dashboard және 10-campaign-monitor-де батырмаларды жасыру (Button → Disabled варианты), Sidebar-да тек «Аудит журналы».
- **«eGov арқылы кіру»** → 01-login экранына «eGov арқылы кіру» (Button/Secondary) батырмасы және QR/ЭЦҚ таңдау экраны.
