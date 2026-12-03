# ECU LocOTA

**Қытай автомобильдерінің басқару блоктарына арналған бағдарламалық жасақтаманы жергіліктендіру және қорғалған қашықтан орнату жүйесін әзірлеу**

*Разработка системы локализации и защищённой удалённой установки программного обеспечения для блоков управления китайских автомобилей · Development of a System for Localization and Secure Remote Installation of Software for Chinese Vehicle Control Units*

Дипломдық жоба · **Ахмет Дәурен Саматұлы** · ВТ(КИ)к-24-1б · АЭжБУ

## Жоба туралы

Қазақстанға Қытайдың ішкі нарығынан әкелінген көліктердің (Chery, Haval, Geely, Changan) мультимедиа блогы мен аспаптар панелінің интерфейсі көбіне тек қытай тілінде болады. ECU LocOTA бұл мәселені шешеді:

- ЭБА интерфейсінің қытайша жолдарын жүктейді;
- оларды қазақ, орыс және ағылшын тілдеріне аударады;
- аударманың ЭБА экранына сыятынын және блок шрифтінде қажетті әріптер барын тексереді;
- **Ed25519** қолтаңбасы қойылған пакет жинайды;
- пакетті көлікке **қорғалған OTA арнасы** арқылы жеткізеді: HMAC, AES-256-GCM, anti-rollback және A/B слоттар.

## Репозиторий құрылымы

```
ecu-locota/
├── README.md
├── prototype.txt           # Figma сілтемесі (6-жұмыс)
├── diagrams/               # 01–05 диаграммалар (.drawio + .png), ui/ — интерфейс экрандары
├── db/                     # schema.sql, queries.sql (5-жұмыс), run_db.py — тексеру скрипті
├── code/                   # Strategy жобалау үлгісінің коды (6-жұмыс)
├── docs/                   # tests.md, quality.md (6-жұмыс), figma-guide.md, API.md, screenshots/
└── src/                    # жоба коды: Flask веб-жүйесі, көлік агенті, тесттер
```

---

### 1. Use Case диаграммасы

![Use Case](diagrams/01-usecase.png)

Акторлар: Әкімші, Инженер, Аудармашы, Көлік агенті (сыртқы жүйе). Файл: `diagrams/01-usecase.drawio`

### 2. Class диаграммасы

![Class](diagrams/02-class.png)

Қызғылт сары кластар **Strategy** жобалау үлгісін көрсетеді: `VehicleAgent` → `InstallStrategy` ← `ABSlotInstall`, `BackupRestoreInstall`. Файл: `diagrams/02-class.drawio`

### 3. Activity диаграммасы

![Activity](diagrams/03-activity.png)

Прецедент: «Жергіліктендіру пакетін дайындап, OTA науқанын іске қосу» (инженер). Figma прототипі осы сценарий бойынша жасалған.

### 4. Sequence диаграммасы

![Sequence](diagrams/04-sequence.png)

Пакет жинаудан бастап көліктегі A/B орнатуға дейінгі хабарламалар тізбегі.

### 5. ER диаграммасы

![ER](diagrams/05-er.png)

Деректер қоры: [db/schema.sql](db/schema.sql), [db/queries.sql](db/queries.sql)

- 14 кесте, ДҚБЖ — **SQLite**. M:N байланыстар аралық кестелер арқылы жасалған (сары түсті): `vehicle_ecus` (көлік ↔ ЭБА), `campaign_targets` (науқан ↔ көлік).
- Кестелер 3NF-те. Мысалы, `translations` кестесінде тілдің аты емес, `lang_code` сақталады. Аудармашының аты да сақталмайды, тек `translator_id`. Ал `packages` кестесінде кілттің ашық бөлігі емес, `signing_key_id` тұрады.
- Әр кестеде кемінде 5 тест жазба бар. `queries.sql` ішінде 8 сұрау, әрқайсысының үстінде прецедент жазылған. Олардың арасында JOIN, GROUP BY, HAVING және LEFT JOIN қолданылады.

Іске қосу:

```bash
sqlite3 diploma.db < db/schema.sql
sqlite3 -header -column diploma.db < db/queries.sql
# sqlite3 орнатылмаса:
python db/run_db.py
```

### 6. Архитектура (C4)

![Context](diagrams/05-c4-context.png)

![Container](diagrams/05-c4-container.png)

Контейнерлер: Web App (HTML, CSS, Jinja2), Web/API Server (Python, Flask), Signing Service (cryptography), Database (SQLite, `schema.sql`-дағы ДҚБЖ), Package Storage, Vehicle Agent. Сыртқы жүйелер: Email-сервис, машиналық аударма API.

### 7. Интерфейс

Figma: [прототип сілтемесі](https://www.figma.com/proto/ВАШ_ФАЙЛ) *(сілтеме `prototype.txt` ішінде)* · Браузерде басылатын нұсқа: [diagrams/ui/prototype.html](diagrams/ui/prototype.html)

Дизайн-жүйе:

![Дизайн-жүйе](diagrams/ui/00-design-system.png)

| | |
|---|---|
| ![01](diagrams/ui/01-login.png) 01-login | ![02](diagrams/ui/02-login-error.png) 02-login-error |
| ![03](diagrams/ui/03-dashboard.png) 03-dashboard | ![04](diagrams/ui/04-upload-resource.png) 04-upload-resource |
| ![05](diagrams/ui/05-upload-error.png) 05-upload-error | ![06](diagrams/ui/06-translate-editor.png) 06-translate-editor |
| ![07](diagrams/ui/07-translate-approved.png) 07-translate-approved | ![08](diagrams/ui/08-package-signed.png) 08-package-signed |
| ![09](diagrams/ui/09-campaign-new.png) 09-campaign-new | ![10](diagrams/ui/10-campaign-monitor.png) 10-campaign-monitor |

### 8. Сапа

Тест-кейстер: [tests.md](docs/tests.md) (16 кейс, 8 негатив)

Жобалау үлгісі, қауіпсіздік: [quality.md](docs/quality.md) (Strategy + SOLID, STRIDE бойынша 9 қауіп, 5 өнімділік талабы)

Жобалау үлгісінің коды: [code/install_strategy.py](code/install_strategy.py)

---

## Жобаны іске қосу

```bash
cd src
python -m venv .venv
# Windows: .venv\Scripts\activate    Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
python run.py            # http://127.0.0.1:5000   engineer / eng123
python -m pytest -v      # 14 тест
python agent/vehicle_agent.py --vin LVVDB21B5PD000101   # көлік агенті (екінші терминалда)
```

Windows-та `src/start_windows.bat` файлын бір рет басу жеткілікті. Немесе папканы VS Code-та ашып, **Run and Debug** бөлімінен «▶ Сайтты іске қосу» таңдаңыз.

Іске қосылған жүйенің скриншоттары: [docs/screenshots](docs/screenshots). API сипаттамасы: [docs/API.md](docs/API.md).

## Лицензия

MIT. Толығырақ [LICENSE](LICENSE) файлында.
