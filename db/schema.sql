-- =====================================================================
-- ECU LocOTA: деректер қорының схемасы (SQLite)
-- Қытай автомобильдерінің басқару блоктарына арналған БЖ-ны жергіліктендіру
-- және қорғалған қашықтан орнату жүйесі
-- Іске қосу:  sqlite3 diploma.db < db/schema.sql
--        немесе: python db/run_db.py
-- Қалыпты форма: 3NF (әр өріс тек өз кестесінің кілтіне тәуелді)
-- =====================================================================

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS audit_log;
DROP TABLE IF EXISTS campaign_targets;
DROP TABLE IF EXISTS campaigns;
DROP TABLE IF EXISTS packages;
DROP TABLE IF EXISTS signing_keys;
DROP TABLE IF EXISTS translations;
DROP TABLE IF EXISTS ui_strings;
DROP TABLE IF EXISTS firmware;
DROP TABLE IF EXISTS vehicle_ecus;
DROP TABLE IF EXISTS vehicles;
DROP TABLE IF EXISTS ecus;
DROP TABLE IF EXISTS vehicle_models;
DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS languages;

-- Интерфейс тілдері (ISO 639-1 коды)
CREATE TABLE languages (
    code VARCHAR(5) PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    script VARCHAR(20) NOT NULL
);

-- Жүйе пайдаланушылары: әкімші, инженер, аудармашы
CREATE TABLE users (
    id INTEGER PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    full_name VARCHAR(100) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(20) NOT NULL CHECK (role IN ('admin','engineer','translator')),
    created_at DATETIME NOT NULL
);

-- Қытай автомобильдерінің модельдері
CREATE TABLE vehicle_models (
    id INTEGER PRIMARY KEY,
    brand VARCHAR(50) NOT NULL,
    model VARCHAR(50) NOT NULL,
    model_year INTEGER NOT NULL
);

-- Электрондық басқару блоктары (ЭБА): аппараттық ID, шрифт, экрандағы жол ұзындығы
CREATE TABLE ecus (
    id INTEGER PRIMARY KEY,
    model_id INTEGER NOT NULL,
    name VARCHAR(100) NOT NULL,
    ecu_type VARCHAR(20) NOT NULL CHECK (ecu_type IN ('IVI','CLUSTER','TBOX','HVAC')),
    hw_id VARCHAR(40) NOT NULL UNIQUE,
    charset VARCHAR(30) NOT NULL,
    max_string_len INTEGER NOT NULL CHECK (max_string_len > 0),
    FOREIGN KEY (model_id) REFERENCES vehicle_models(id)
);

-- Тіркелген көліктер; құрылғы кілті шифрланған түрде сақталады
CREATE TABLE vehicles (
    id INTEGER PRIMARY KEY,
    vin CHAR(17) NOT NULL UNIQUE,
    model_id INTEGER NOT NULL,
    owner_name VARCHAR(100) NOT NULL,
    device_secret_enc TEXT NOT NULL,
    registered_at DATETIME NOT NULL,
    last_seen DATETIME,
    FOREIGN KEY (model_id) REFERENCES vehicle_models(id)
);

-- Көлік пен ЭБА арасындағы M:N байланыс: блоктың ағымдағы БЖ нұсқасы мен тілі
CREATE TABLE vehicle_ecus (
    vehicle_id INTEGER NOT NULL,
    ecu_id INTEGER NOT NULL,
    sw_version VARCHAR(20) NOT NULL,
    lang_code VARCHAR(5) NOT NULL,
    installed_at DATETIME NOT NULL,
    PRIMARY KEY (vehicle_id, ecu_id),
    FOREIGN KEY (vehicle_id) REFERENCES vehicles(id),
    FOREIGN KEY (ecu_id) REFERENCES ecus(id),
    FOREIGN KEY (lang_code) REFERENCES languages(code)
);

-- ЭБА-ның бағдарламалық жасақтама ресурстары (қытайша жолдар файлы)
CREATE TABLE firmware (
    id INTEGER PRIMARY KEY,
    ecu_id INTEGER NOT NULL,
    version VARCHAR(20) NOT NULL,
    source_lang VARCHAR(5) NOT NULL,
    file_name VARCHAR(200) NOT NULL,
    uploaded_by INTEGER NOT NULL,
    uploaded_at DATETIME NOT NULL,
    FOREIGN KEY (ecu_id) REFERENCES ecus(id),
    FOREIGN KEY (source_lang) REFERENCES languages(code),
    FOREIGN KEY (uploaded_by) REFERENCES users(id)
);

-- БЖ-дағы интерфейс жолдары (бастапқы мәтін)
CREATE TABLE ui_strings (
    id INTEGER PRIMARY KEY,
    firmware_id INTEGER NOT NULL,
    string_key VARCHAR(100) NOT NULL,
    source_text VARCHAR(255) NOT NULL,
    max_len INTEGER NOT NULL CHECK (max_len > 0),
    UNIQUE (firmware_id, string_key),
    FOREIGN KEY (firmware_id) REFERENCES firmware(id)
);

-- Жолдардың аудармалары және бекіту күйі
CREATE TABLE translations (
    id INTEGER PRIMARY KEY,
    string_id INTEGER NOT NULL,
    lang_code VARCHAR(5) NOT NULL,
    text VARCHAR(255) NOT NULL,
    status VARCHAR(10) NOT NULL CHECK (status IN ('new','auto','reviewed','approved')),
    translator_id INTEGER,
    updated_at DATETIME NOT NULL,
    UNIQUE (string_id, lang_code),
    FOREIGN KEY (string_id) REFERENCES ui_strings(id),
    FOREIGN KEY (lang_code) REFERENCES languages(code),
    FOREIGN KEY (translator_id) REFERENCES users(id)
);

-- Пакеттерге қол қоятын Ed25519 кілттерінің ашық бөлігі (кілт ротациясы)
CREATE TABLE signing_keys (
    id INTEGER PRIMARY KEY,
    key_id CHAR(16) NOT NULL UNIQUE,
    algorithm VARCHAR(20) NOT NULL,
    public_key_pem TEXT NOT NULL,
    created_at DATETIME NOT NULL,
    revoked BOOLEAN NOT NULL DEFAULT 0
);

-- Жиналған, SHA-256 хэші мен Ed25519 қолтаңбасы бар жергіліктендіру пакеттері
CREATE TABLE packages (
    id INTEGER PRIMARY KEY,
    firmware_id INTEGER NOT NULL,
    lang_code VARCHAR(5) NOT NULL,
    package_version VARCHAR(30) NOT NULL UNIQUE,
    sha256 CHAR(64) NOT NULL,
    size_bytes INTEGER NOT NULL CHECK (size_bytes > 0),
    signature TEXT NOT NULL,
    signing_key_id INTEGER NOT NULL,
    created_by INTEGER NOT NULL,
    created_at DATETIME NOT NULL,
    FOREIGN KEY (firmware_id) REFERENCES firmware(id),
    FOREIGN KEY (lang_code) REFERENCES languages(code),
    FOREIGN KEY (signing_key_id) REFERENCES signing_keys(id),
    FOREIGN KEY (created_by) REFERENCES users(id)
);

-- OTA жаңарту науқандары
CREATE TABLE campaigns (
    id INTEGER PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    package_id INTEGER NOT NULL,
    status VARCHAR(10) NOT NULL CHECK (status IN ('active','paused','done')),
    created_by INTEGER NOT NULL,
    created_at DATETIME NOT NULL,
    FOREIGN KEY (package_id) REFERENCES packages(id),
    FOREIGN KEY (created_by) REFERENCES users(id)
);

-- Науқан мен көлік арасындағы M:N байланыс: әр көліктегі орнату күйі
CREATE TABLE campaign_targets (
    campaign_id INTEGER NOT NULL,
    vehicle_id INTEGER NOT NULL,
    status VARCHAR(15) NOT NULL CHECK (status IN ('pending','offered','downloaded','installed','failed','rolled_back')),
    message VARCHAR(255),
    updated_at DATETIME NOT NULL,
    PRIMARY KEY (campaign_id, vehicle_id),
    FOREIGN KEY (campaign_id) REFERENCES campaigns(id),
    FOREIGN KEY (vehicle_id) REFERENCES vehicles(id)
);

-- Аудит журналы: пайдаланушы немесе көлік жасаған әрекеттер
CREATE TABLE audit_log (
    id INTEGER PRIMARY KEY,
    user_id INTEGER,
    vehicle_id INTEGER,
    action VARCHAR(50) NOT NULL,
    details TEXT,
    created_at DATETIME NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(id),
    FOREIGN KEY (vehicle_id) REFERENCES vehicles(id)
);

-- =====================================================================
-- Тест жазбалар (әр кестеге кемінде 5)
-- =====================================================================

INSERT INTO languages (code, name, script) VALUES
    ('zh', '中文 (қытай)', 'Hans'),
    ('kk', 'Қазақша', 'Cyrillic'),
    ('ru', 'Русский', 'Cyrillic'),
    ('en', 'English', 'Latin'),
    ('uz', 'Oʻzbekcha', 'Latin');

INSERT INTO users (id, username, full_name, password_hash, role, created_at) VALUES
    (1, 'admin', 'Жүйе әкімшісі', 'pbkdf2:sha256$a1', 'admin', '2026-09-01 09:00'),
    (2, 'd.akhmet', 'Ахмет Дәурен', 'pbkdf2:sha256$b2', 'engineer', '2026-09-01 09:05'),
    (3, 'a.serik', 'Серік Айдос', 'pbkdf2:sha256$c3', 'engineer', '2026-09-03 10:00'),
    (4, 'a.sarsen', 'Сәрсен Әсем', 'pbkdf2:sha256$d4', 'translator', '2026-09-05 11:20'),
    (5, 'm.li', 'Ли Мария', 'pbkdf2:sha256$e5', 'translator', '2026-09-07 14:00');

INSERT INTO vehicle_models (id, brand, model, model_year) VALUES
    (1, 'Chery', 'Tiggo 7 Pro', 2024),
    (2, 'Haval', 'Jolion', 2024),
    (3, 'Geely', 'Coolray', 2023),
    (4, 'Changan', 'CS55 Plus', 2024),
    (5, 'Jetour', 'Dashing', 2025);

INSERT INTO ecus (id, model_id, name, ecu_type, hw_id, charset, max_string_len) VALUES
    (1, 1, 'Мультимедиа блогы', 'IVI', 'CHERY-T7P-IVI-A2', 'cjk+cyrillic-kk', 24),
    (2, 1, 'Аспаптар панелі', 'CLUSTER', 'CHERY-T7P-ICM-B1', 'cjk+cyrillic', 16),
    (3, 2, 'Мультимедиа блогы', 'IVI', 'HAVAL-JOL-IVI-C3', 'cjk+cyrillic-kk', 24),
    (4, 3, 'Мультимедиа блогы', 'IVI', 'GEELY-CR-IVI-G5', 'cjk+latin', 22),
    (5, 4, 'Мультимедиа блогы', 'IVI', 'CHANGAN-CS55-IVI-D1', 'cjk+cyrillic-kk', 24),
    (6, 5, 'Телематика блогы', 'TBOX', 'JETOUR-DSH-TBX-E1', 'cjk+latin', 20);

INSERT INTO vehicles (id, vin, model_id, owner_name, device_secret_enc, registered_at, last_seen) VALUES
    (1, 'LVVDB21B5PD000101', 1, 'Сейітов Ерлан', 'enc:v1:9f1c…', '2026-09-10 12:00', '2026-12-02 17:40'),
    (2, 'LVVDB21B7PD000102', 1, 'Мұратова Айгерім', 'enc:v1:4a7e…', '2026-09-11 09:30', '2026-12-02 08:15'),
    (3, 'LVVDB21B9PD000103', 1, 'Жұмабаев Тимур', 'enc:v1:c02b…', '2026-09-12 15:00', '2026-12-01 19:05'),
    (4, 'LGWEF4A51RH000201', 2, 'Оспанов Бауыржан', 'enc:v1:77d1…', '2026-09-15 10:10', NULL),
    (5, 'L6T7944Z8PN000301', 3, 'Ахметов Нұрлан', 'enc:v1:e5f3…', '2026-09-20 16:45', '2026-11-28 11:00'),
    (6, 'LS5A3DJE1RB000401', 4, 'Бекова Сәуле', 'enc:v1:1b9a…', '2026-10-01 13:20', '2026-12-02 21:30');

INSERT INTO vehicle_ecus (vehicle_id, ecu_id, sw_version, lang_code, installed_at) VALUES
    (1, 1, '2.4.0', 'kk', '2026-12-02 17:41'),
    (1, 2, '1.4.2', 'zh', '2026-09-10 12:00'),
    (2, 1, '2.3.0', 'zh', '2026-09-11 09:30'),
    (3, 1, '2.3.0', 'zh', '2026-09-12 15:00'),
    (4, 3, '5.1.0', 'zh', '2026-09-15 10:10'),
    (5, 4, '3.0.7', 'en', '2026-11-28 11:05'),
    (6, 5, '1.9.1', 'zh', '2026-10-01 13:20');

INSERT INTO firmware (id, ecu_id, version, source_lang, file_name, uploaded_by, uploaded_at) VALUES
    (1, 1, '2.4.0', 'zh', 'chery_tiggo7pro_ivi_v2.4.0_strings_zh.json', 2, '2026-11-20 10:00'),
    (2, 2, '1.4.2', 'zh', 'chery_tiggo7pro_icm_v1.4.2_strings_zh.json', 2, '2026-11-21 11:30'),
    (3, 3, '5.2.0', 'zh', 'haval_jolion_ivi_v5.2.0_strings_zh.json', 3, '2026-11-22 09:15'),
    (4, 4, '3.1.0', 'zh', 'geely_coolray_ivi_v3.1.0_strings_zh.json', 3, '2026-11-25 14:40'),
    (5, 5, '2.0.0', 'zh', 'changan_cs55_ivi_v2.0.0_strings_zh.json', 2, '2026-11-27 16:00');

INSERT INTO ui_strings (id, firmware_id, string_key, source_text, max_len) VALUES
    (1, 1, 'menu.settings', '设置', 14),
    (2, 1, 'sys.update', '系统更新', 18),
    (3, 1, 'warn.seatbelt', '请系好安全带', 20),
    (4, 1, 'warn.service', '保养提醒', 24),
    (5, 1, 'light.ambient', '氛围灯', 16),
    (6, 1, 'camera.rear', '倒车影像', 16),
    (7, 2, 'warn.low_fuel', '燃油不足', 16),
    (8, 2, 'warn.door_open', '车门未关', 16),
    (9, 3, 'menu.navigation', '导航', 14),
    (10, 4, 'sys.language', '语言', 10),
    (11, 5, 'sys.confirm', '确定', 10);

INSERT INTO translations (id, string_id, lang_code, text, status, translator_id, updated_at) VALUES
    (1, 1, 'kk', 'Баптаулар', 'approved', 4, '2026-11-23 10:00'),
    (2, 2, 'kk', 'Жүйені жаңарту', 'approved', 4, '2026-11-23 10:02'),
    (3, 3, 'kk', 'Белдікті тағыңыз', 'approved', 4, '2026-11-23 10:05'),
    (4, 4, 'kk', 'Қызмет көрсету еске салғышы', 'auto', NULL, '2026-11-23 09:00'),
    (5, 5, 'kk', '', 'new', NULL, '2026-11-23 09:00'),
    (6, 6, 'kk', 'Артқы камера', 'reviewed', 5, '2026-11-24 12:00'),
    (7, 1, 'ru', 'Настройки', 'approved', 5, '2026-11-23 15:00'),
    (8, 2, 'ru', 'Обновление системы', 'approved', 5, '2026-11-23 15:01'),
    (9, 7, 'kk', 'Отын аз', 'approved', 4, '2026-11-24 09:30'),
    (10, 8, 'kk', 'Есік ашық', 'approved', 4, '2026-11-24 09:31'),
    (11, 9, 'kk', 'Навигация', 'auto', NULL, '2026-11-25 08:00'),
    (12, 10, 'en', 'Language', 'approved', 5, '2026-11-26 10:00');

INSERT INTO signing_keys (id, key_id, algorithm, public_key_pem, created_at, revoked) VALUES
    (1, '3fa1c9e2b07d4e11', 'Ed25519', '-----BEGIN PUBLIC KEY----- MCowBQYDK2VwAyEA…k1 -----END PUBLIC KEY-----', '2026-09-01 08:00', 1),
    (2, '8b2e44f0a19c7d23', 'Ed25519', '-----BEGIN PUBLIC KEY----- MCowBQYDK2VwAyEA…k2 -----END PUBLIC KEY-----', '2026-10-01 08:00', 1),
    (3, 'c47d10e95a3b2f68', 'Ed25519', '-----BEGIN PUBLIC KEY----- MCowBQYDK2VwAyEA…k3 -----END PUBLIC KEY-----', '2026-11-01 08:00', 0),
    (4, 'e90f6a2d3c81b5a7', 'Ed25519', '-----BEGIN PUBLIC KEY----- MCowBQYDK2VwAyEA…k4 -----END PUBLIC KEY-----', '2026-11-15 08:00', 0),
    (5, '15b7e3c8d4f92a06', 'Ed25519', '-----BEGIN PUBLIC KEY----- MCowBQYDK2VwAyEA…k5 -----END PUBLIC KEY-----', '2026-12-01 08:00', 0);

INSERT INTO packages (id, firmware_id, lang_code, package_version, sha256, size_bytes, signature, signing_key_id, created_by, created_at) VALUES
    (1, 1, 'ru', '2.4.0-ru.1', 'a3f1000000000000000000000000000000000000000000000000000000000000', 1463, 'MEUCIQ…ru1', 3, 2, '2026-11-24 16:00'),
    (2, 2, 'kk', '1.4.2-kk.1', 'b7c2111111111111111111111111111111111111111111111111111111111111', 988, 'MEUCIQ…kk1', 3, 2, '2026-11-25 10:00'),
    (3, 1, 'kk', '2.4.0-kk.1', 'c9d8222222222222222222222222222222222222222222222222222222222222', 1502, 'MEUCIQ…kk2', 4, 2, '2026-12-01 18:30'),
    (4, 4, 'en', '3.1.0-en.1', 'd0e4333333333333333333333333333333333333333333333333333333333333', 702, 'MEUCIQ…en1', 4, 3, '2026-11-28 10:00'),
    (5, 3, 'kk', '5.2.0-kk.1', 'e5f6444444444444444444444444444444444444444444444444444444444444', 1210, 'MEUCIQ…kk3', 5, 3, '2026-12-02 12:00');

INSERT INTO campaigns (id, name, package_id, status, created_by, created_at) VALUES
    (1, 'Tiggo 7 Pro — орысша интерфейс', 1, 'done', 2, '2026-11-24 16:30'),
    (2, 'Tiggo 7 Pro аспаптар панелі — қазақша', 2, 'paused', 2, '2026-11-25 10:30'),
    (3, 'Tiggo 7 Pro — қазақша интерфейс', 3, 'active', 2, '2026-12-01 18:45'),
    (4, 'Geely Coolray — English UI', 4, 'done', 3, '2026-11-28 10:30'),
    (5, 'Haval Jolion — қазақша интерфейс', 5, 'active', 3, '2026-12-02 12:30');

INSERT INTO campaign_targets (campaign_id, vehicle_id, status, message, updated_at) VALUES
    (1, 2, 'installed', 'slot B OK', '2026-11-25 09:00'),
    (3, 1, 'installed', 'slot B OK', '2026-12-02 17:41'),
    (3, 2, 'failed', 'SHA-256 сәйкес емес', '2026-12-02 08:16'),
    (3, 3, 'rolled_back', 'self-test қатесі', '2026-12-01 19:06'),
    (4, 5, 'installed', 'slot A OK', '2026-11-28 11:05'),
    (5, 4, 'pending', NULL, '2026-12-02 12:30'),
    (2, 1, 'pending', NULL, '2026-11-25 10:30'),
    (2, 3, 'offered', NULL, '2026-11-26 08:00');

INSERT INTO audit_log (id, user_id, vehicle_id, action, details, created_at) VALUES
    (1, 2, NULL, 'firmware.import', 'chery_tiggo7pro_ivi_v2.4.0: 46 жол', '2026-11-20 10:00'),
    (2, 4, NULL, 'translate.save', 'fw=1 kk', '2026-11-23 10:05'),
    (3, 2, NULL, 'package.build', '2.4.0-kk.1, key c47d10e95a3b2f68', '2026-12-01 18:30'),
    (4, 2, NULL, 'campaign.create', '#3, 3 көлік', '2026-12-01 18:45'),
    (5, NULL, 1, 'ota.installed', 'target 3/1', '2026-12-02 17:41'),
    (6, NULL, 2, 'ota.failed', 'SHA-256 сәйкес емес', '2026-12-02 08:16'),
    (7, NULL, 4, 'api.reject', 'HMAC қолтаңбасы сәйкес емес', '2026-12-02 09:00'),
    (8, 1, NULL, 'auth.login', 'IP 10.0.0.12', '2026-12-02 08:00');
