-- =====================================================================
-- ECU LocOTA: прецеденттерге арналған SQL сұраулар
-- Іске қосу: sqlite3 diploma.db < db/queries.sql   немесе   python db/run_db.py
-- =====================================================================

-- 1. Прецедент: «Аударма прогресін көру» (инженер, аудармашы)
--    Әр БЖ мен тіл бойынша аудармалар күйлерінің саны. JOIN + GROUP BY
SELECT m.brand || ' ' || m.model AS model, e.ecu_type, f.version, t.lang_code,
       COUNT(*) AS total,
       SUM(CASE WHEN t.status = 'approved' THEN 1 ELSE 0 END) AS approved,
       ROUND(100.0 * SUM(CASE WHEN t.status = 'approved' THEN 1 ELSE 0 END) / COUNT(*)) AS percent
FROM translations t
JOIN ui_strings s     ON s.id = t.string_id
JOIN firmware f       ON f.id = s.firmware_id
JOIN ecus e           ON e.id = f.ecu_id
JOIN vehicle_models m ON m.id = e.model_id
GROUP BY f.id, t.lang_code
ORDER BY f.id, t.lang_code;

-- 2. Прецедент: «Аударманы тексеру» — ЭБА экранына сыймайтын немесе бос аудармалар
SELECT s.string_key, s.source_text, t.lang_code, t.text,
       LENGTH(t.text) AS len, s.max_len, t.status
FROM translations t
JOIN ui_strings s ON s.id = t.string_id
WHERE LENGTH(t.text) > s.max_len OR t.text = ''
ORDER BY s.string_key;

-- 3. Прецедент: «OTA науқанын бақылау» — науқандар бойынша орнату нәтижелері. JOIN + GROUP BY
SELECT c.id, c.name, p.package_version, c.status AS campaign_status,
       COUNT(ct.vehicle_id) AS vehicles,
       SUM(CASE WHEN ct.status = 'installed' THEN 1 ELSE 0 END) AS installed,
       SUM(CASE WHEN ct.status IN ('failed', 'rolled_back') THEN 1 ELSE 0 END) AS problems
FROM campaigns c
JOIN packages p ON p.id = c.package_id
LEFT JOIN campaign_targets ct ON ct.campaign_id = c.id
GROUP BY c.id
ORDER BY c.id;

-- 4. Прецедент: «Жаңартуды тексеру» (көлік агенті, check-update)
--    VIN бойынша көлікке ұсынылатын белсенді науқан пакеті
SELECT v.vin, e.hw_id, ve.sw_version AS installed_version, f.version AS package_fw_version,
       p.package_version, p.sha256, k.key_id
FROM vehicles v
JOIN campaign_targets ct ON ct.vehicle_id = v.id AND ct.status IN ('pending', 'offered', 'failed')
JOIN campaigns c         ON c.id = ct.campaign_id AND c.status = 'active'
JOIN packages p          ON p.id = c.package_id
JOIN firmware f          ON f.id = p.firmware_id
JOIN ecus e              ON e.id = f.ecu_id
JOIN vehicle_ecus ve     ON ve.vehicle_id = v.id AND ve.ecu_id = e.id
JOIN signing_keys k      ON k.id = p.signing_key_id AND k.revoked = 0
WHERE v.vin = 'LGWEF4A51RH000201';

-- 5. Прецедент: «Пакет жинау» — бекітілмеген жолдары бар БЖ/тіл жұптары (HAVING)
SELECT f.id AS firmware_id, f.version, t.lang_code,
       COUNT(*) AS not_approved
FROM translations t
JOIN ui_strings s ON s.id = t.string_id
JOIN firmware f   ON f.id = s.firmware_id
WHERE t.status <> 'approved'
GROUP BY f.id, t.lang_code
HAVING COUNT(*) > 0;

-- 6. Прецедент: «Көлік блоктарының күйін көру» — көліктер мен блоктардың БЖ нұсқасы мен тілі
SELECT v.vin, v.owner_name, m.brand || ' ' || m.model AS model,
       e.ecu_type, ve.sw_version, l.name AS language, v.last_seen
FROM vehicles v
JOIN vehicle_models m ON m.id = v.model_id
JOIN vehicle_ecus ve  ON ve.vehicle_id = v.id
JOIN ecus e           ON e.id = ve.ecu_id
JOIN languages l      ON l.code = ve.lang_code
ORDER BY v.vin, e.ecu_type;

-- 7. Прецедент: «Аудит журналын қарау» — соңғы әрекеттер (кім: пайдаланушы немесе көлік)
SELECT a.created_at, COALESCE(u.username, 'VIN ' || v.vin) AS actor, a.action, a.details
FROM audit_log a
LEFT JOIN users u    ON u.id = a.user_id
LEFT JOIN vehicles v ON v.id = a.vehicle_id
ORDER BY a.created_at DESC
LIMIT 10;

-- 8. Прецедент: «Аудармашы белсенділігі» — аудармашылар бойынша бекітілген аудармалар саны
SELECT u.full_name, COUNT(t.id) AS translations, SUM(t.status = 'approved') AS approved
FROM users u
JOIN translations t ON t.translator_id = u.id
WHERE u.role = 'translator'
GROUP BY u.id
ORDER BY approved DESC;
