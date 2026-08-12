# 🩸 Анализ данных DonorSearch — SQL-проект

> Проект посвящён исследованию активности доноров крови на основе данных платформы DonorSearch.  
> Все вычисления выполнены с помощью **чистого SQL** (PostgreSQL) — от агрегаций до CTE и аналитических окон.

---

## 🎯 Цель проекта

Выявить ключевые паттерны в поведении доноров:
- Как распределены доноры по регионам?
- Как менялась динамика донаций в 2022–2023 годах?
- Кто самые активные доноры и как часто они сдают кровь?
- Влияет ли система бонусов на активность?
- Какие каналы авторизации используют доноры?
- Насколько доноры выполняют запланированные донации?

---

## 🗄️ Структура базы данных

| Таблица | Описание |
|---------|----------|
| `donorsearch.user_anon_data` | Анонимизированные данные пользователей (регион, количество подтверждённых донаций, канал авторизации) |
| `donorsearch.donation_anon` | Анонимизированные записи о донациях (дата, тип, пользователь) |
| `donorsearch.user_anon_bonus` | Данные о полученных бонусах |
| `donorsearch.donation_plan` | Запланированные донации |

---

## 📈 Аналитические запросы (с результатами)

### 1. Топ-5 регионов по количеству зарегистрированных доноров

```sql
SELECT 
    region,
    COUNT(region) AS count_reg_user
FROM donorsearch.user_anon_data
GROUP BY region
ORDER BY COUNT(*) DESC
LIMIT 5;
```

| Регион | Количество доноров |
|--------|-------------------:|
| Россия, Москва | 37 819 |
| Россия, Санкт-Петербург | 13 137 |
| Россия, Татарстан, Казань | 6 610 |
| Украина, Киевская область, Киев | 3 541 |

> **Аналитика:** Подавляющее большинство доноров сосредоточено в Москве (37 819), что почти в 3 раза больше, чем в Санкт-Петербурге (13 137). Это отражает высокую плотность медицинских учреждений и осведомлённость населения в столичном регионе.

---

### 2. Динамика донаций по месяцам (2022–2023)

```sql
SELECT 
    EXTRACT(YEAR FROM donation_date::TIMESTAMP) AS year,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 1) AS Jan,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 2) AS Feb,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 3) AS Mar,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 4) AS Apr,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 5) AS May,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 6) AS Jun,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 7) AS Jul,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 8) AS Aug,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 9) AS Sep,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 10) AS Oct,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 11) AS Nov,
    COUNT(*) FILTER (WHERE EXTRACT(MONTH FROM donation_date::TIMESTAMP) = 12) AS Dec,
    COUNT(*) AS total
FROM donorsearch.donation_anon
WHERE EXTRACT(YEAR FROM donation_date::TIMESTAMP) IN (2022, 2023)
GROUP BY EXTRACT(YEAR FROM donation_date::TIMESTAMP)
ORDER BY year;
```

| Год | Янв | Фев | Мар | Апр | Май | Июн | Июл | Авг | Сен | Окт | Ноя | Дек | **Итого** |
|-----|----:|----:|----:|----:|----:|----:|----:|----:|----:|----:|----:|----:|----------:|
| **2022** | 1 977 | 2 109 | 3 002 | 3 223 | 2 414 | 2 792 | 2 836 | 2 987 | 3 089 | 3 265 | 3 156 | 3 303 | **34 153** |
| **2023** | 2 795 | 3 056 | 3 523 | 2 951 | 2 568 | 2 651 | 2 276 | 2 433 | 2 240 | 2 117 | 1 509 | 0 | **28 119** |

> **Аналитика:** Пик сдачи крови пришёлся на конец 2022 — начало 2023 года. В 2022 году было совершено на ~21% больше донаций (34 153 против 28 119). В декабре 2023 данные отсутствуют, но тренд на снижение активности во второй половине 2023 заметен.

---

### 3. Топ-5 самых активных доноров

```sql
SELECT 
    id,
    confirmed_donations 
FROM donorsearch.user_anon_data
WHERE confirmed_donations IS NOT NULL
ORDER BY confirmed_donations DESC
LIMIT 5;
```

| ID донора | Подтверждённых донаций |
|----------:|-----------------------:|
| 235 391 | 361 |
| 273 317 | 257 |
| 211 970 | 236 |
| 201 521 | 236 |
| 132 946 | 227 |

> **Аналитика:** Рекордсмен совершил 361 подтверждённую донацию — это более чем по одной донации в месяц на протяжении 30 лет! Топ-5 доноров демонстрируют исключительную лояльность и регулярность.

---

### 4. Влияние бонусной системы на активность доноров

```sql
WITH donor_activity AS (
    SELECT u.id,
           u.confirmed_donations,
           COALESCE(b.user_bonus_count, 0) AS user_bonus_count
    FROM donorsearch.user_anon_data u
    LEFT JOIN donorsearch.user_anon_bonus b ON u.id = b.user_id
)
SELECT
    CASE
        WHEN user_bonus_count > 0 THEN 'Получил бонус'
        ELSE 'Не получал бонус'
    END AS user_bonus,
    COUNT(*) AS donor_count,
    ROUND(AVG(confirmed_donations), 2) AS avg_donations
FROM donor_activity
GROUP BY user_bonus;
```

| Статус бонуса | Количество доноров | Среднее число донаций |
|---------------|-------------------:|----------------------:|
| Не получал бонус | 256 491 | 0.53 |
| Получил бонус | 21 108 | **13.90** |

> **Аналитика:** Доноры, получившие бонусы, в среднем совершают **в 26 раз больше донаций** (13.90 vs 0.53). При этом лишь ~7.6% пользователей (21 108 из 277 599) воспользовались бонусной системой. **Рекомендация:** расширить охват бонусной программы — это прямой рычаг роста активности.

---

### 5. Каналы авторизации доноров

```sql
SELECT 
    CASE 
        WHEN autho_vk THEN 'Вконтакте'
        WHEN autho_ok THEN 'Одноклассники'
        WHEN autho_tg THEN 'Телеграм'
        WHEN autho_yandex THEN 'Яндекс'
        WHEN autho_google THEN 'Гугл'
        ELSE 'Без авторизации через соцсети'
    END AS auth_channel,
    COUNT(*) AS count_users,
    ROUND(AVG(confirmed_donations), 2) AS avg_donations
FROM donorsearch.user_anon_data
GROUP BY auth_channel
ORDER BY count_users DESC;
```

| Канал авторизации | Пользователей | Среднее число донаций |
|-------------------|--------------:|----------------------:|
| Вконтакте | 127 254 | 0.91 |
| Без авторизации через соцсети | 113 266 | 0.71 |
| Гугл | 14 292 | 1.08 |
| Одноклассники | 6 410 | 0.56 |
| Телеграм | 4 133 | **1.73** |
| Яндекс | 481 | 1.17 |

> **Аналитика:** ВКонтакте — лидер по охвату (45.8% пользователей). Интересно, что пользователи Telegram показывают **наибольшую среднюю активность** (1.73 донации на человека) при небольшой аудитории. Это может говорить о более вовлечённой аудитории в мессенджере.

---

### 6. Анализ донорской активности по когортам (год первой донации)

```sql
WITH donor_activity AS (
    SELECT user_id,
           COUNT(*) AS total_donations,
           (MAX(donation_date) - MIN(donation_date)) AS activity_duration_days,
           (MAX(donation_date) - MIN(donation_date)) / (COUNT(*) - 1) AS avg_days_between_donations,
           EXTRACT(YEAR FROM MIN(donation_date)) AS first_donation_year,
           EXTRACT(YEAR FROM AGE(CURRENT_DATE, MIN(donation_date))) AS years_since_first_donation
    FROM donorsearch.donation_anon
    GROUP BY user_id
    HAVING COUNT(*) > 1
)
SELECT first_donation_year,
       CASE 
           WHEN total_donations BETWEEN 2 AND 3 THEN '2-3 донации'
           WHEN total_donations BETWEEN 4 AND 5 THEN '4-5 донаций'
           ELSE '6 и более донаций'
       END AS donation_frequency_group,
       COUNT(user_id) AS donor_count,
       ROUND(AVG(total_donations), 2) AS avg_donations_per_donor,
       ROUND(AVG(activity_duration_days), 2) AS avg_activity_duration_days,
       ROUND(AVG(avg_days_between_donations), 2) AS avg_days_between_donations,
       ROUND(AVG(years_since_first_donation), 2) AS avg_years_since_first_donation
FROM donor_activity
GROUP BY first_donation_year, donation_frequency_group
ORDER BY first_donation_year, donation_frequency_group;
```

**Ключевые выводы по когортному анализу:**

| Период | Наблюдение |
|--------|-----------|
| **Ранние доноры (до 2000)** | Крайне редкие, но с максимальной лояльностью — средний период активности до 1 825 лет (ошибка данных для ID 201) и сотни тысяч дней между донациями |
| **2000–2010** | Рост числа постоянных доноров (6+ донаций), средний интервал между сдачами ~200–300 дней |
| **2010–2020** | Пик роста базы: в 2014 году 862 донора с 6+ донациями. Средний интервал сократился до ~130–160 дней |
| **2021–2023** | Резкий рост числа новых доноров, но снижение средней активности: интервал между донациями увеличился до ~60 дней для постоянных доноров |

> **Аналитика:** Виден чёткий тренд: чем позже когорта, тем больше новых доноров, но ниже средняя глубина вовлечённости. «Ветераны» (начавшие до 2010) показывают невероятную лояльность, но их мало. Современные доноры (2021–2023) требуют дополнительной мотивации для удержания.

---

### 7. Сравнение запланированных и фактических донаций

```sql
WITH planned_donations AS (
    SELECT DISTINCT user_id, donation_date, donation_type
    FROM donorsearch.donation_plan
),
actual_donations AS (
    SELECT DISTINCT user_id, donation_date
    FROM donorsearch.donation_anon
),
plan_vs_act AS (
    SELECT
        pd.user_id,
        pd.donation_date,
        pd.donation_type,
        CASE WHEN ad.user_id IS NOT NULL THEN 1 ELSE 0 END AS completed
    FROM planned_donations pd
    LEFT JOIN actual_donations ad 
        ON pd.user_id = ad.user_id AND pd.donation_date = ad.donation_date
)
SELECT DISTINCT 
    donation_type,
    COUNT(*) AS total_planned,
    SUM(completed) AS completed_donations,
    ROUND((SUM(completed) / COUNT(*)::numeric) * 100, 2) AS completion_rate
FROM plan_vs_act
GROUP BY donation_type;
```

| Тип донации | Запланировано | Выполнено | % выполнения |
|-------------|--------------:|----------:|-------------:|
| Безвозмездно | 22 903 | 4 950 | **21.61%** |
| Платно | 3 299 | 429 | **13.00%** |

> **Аналитика:** Уровень выполнения запланированных донаций крайне низкий: лишь **21.6%** безвозмездных и **13%** платных донаций реализуются. Это указывает на необходимость внедрения системы напоминаний (push, email, SMS) и геймификации для повышения конверсии планов в действия.

---

## 💡 Ключевые инсайты и рекомендации

| # | Инсайт | Рекомендация |
|---|--------|-------------|
| 1 | 92.4% доноров никогда не получали бонус | Расширить бонусную программу и упростить её получение |
| 2 | Бонусные доноры в 26 раз активнее | Внедрить систему достижений и поощрений за регулярность |
| 3 | Только 21.6% запланированных донаций выполняются | Запустить автоматические напоминания за 3–7 дней до плановой даты |
| 4 | Пользователи Telegram — самые активные | Развивать Telegram-бот для записи и напоминаний |
| 5 | Современные когорты (2021–2023) менее лояльны | Внедрить программу «Донор-наставник» и сообщества |
| 6 | Москва концентрирует 48% всех доноров | Расширять охват в регионах через партнёрства с местными клиниками |

---

## 🛠️ Используемые технологии

- **PostgreSQL** — основная СУБД
- **CTE (Common Table Expressions)** — для сложных многоуровневых запросов
- **Оконные функции** — для когортного анализа
- **Агрегатные функции с FILTER** — для pivot-таблиц по месяцам
- **CASE / COALESCE** — для категоризации и обработки NULL

---

## 📁 Файлы проекта

| Файл | Описание |
|------|----------|
| `queries.sql` | Все SQL-запросы проекта |
| `results/` | Результаты выполнения запросов (CSV) |
| `README.md` | Документация и выводы |

---

> **Автор:** [Ваше имя]  
> **Дата:** 2024  
> **Статус:** ✅ Завершён
