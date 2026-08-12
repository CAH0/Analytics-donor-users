-- Колличесвто зарегестрированных ползователей --
SELECT 
	region,
	count(region) as count_reg_user
FROM donorsearch.user_anon_data uad
--join donorsearch.donation_anon da on uad.id = da.user_id
GROUP by region
order by COUNT(*) desc
limit 5;
-- По результатам видно, что неибольшее кол-во доноров находтся в Москве, и это число имеет сильный отрыв с вторым местом 

-- кол-во донаций за 2022 - 2023 по месяцам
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

-- Смотря на данные, можн осдлеать вывод, что пик сдачи крови пришёлся на конец 2022 и начало 2023, 
-- значений отличаются не сильно, но видно, что больше раз сдали кровь в 2022


-- Наиболее активные доноры( зарагестрированные, подтверждённые )
select 
	id,
	confirmed_donations 
from donorsearch.user_anon_data
where confirmed_donations is not null
order by confirmed_donations DESC
limit 5;


------ 4
WITH donor_activity AS
  (SELECT u.id,
          u.confirmed_donations,
          COALESCE(b.user_bonus_count, 0) AS user_bonus_count
   FROM donorsearch.user_anon_data u
   LEFT JOIN donorsearch.user_anon_bonus b ON u.id = b.user_id)
select
	case
		when user_bonus_count > 0 then 'Получил бонус'
		else 'Не получал бонус'
	end as user_bonus,
	COUNT(*),
	ROUND(avg(confirmed_donations),2)
from donor_activity
GROUP by user_bonus

--5 
select 
	case 
		when autho_vk then  'Вконтакте'
		when autho_ok then 'Однокласники'
		when autho_tg then 'Яндекс'
		when autho_yandex then 'Телеграмм'
		when autho_google then 'Гугл'
		ELSE 'Без авторизации через соцсети'
	END as  isled,
	COUNT(*) as count_isled,
	ROUND(AVG(confirmed_donations), 2) as avg_donate
from donorsearch.user_anon_data
group by isled
order by count_isled desc

-- по результатам заметно, что многие люди не получали бонусы
-- рекомендуеца лучше разтвать система бонусов

-- 6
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
       AVG(total_donations) AS avg_donations_per_donor,
       AVG(activity_duration_days) AS avg_activity_duration_days,
       AVG(avg_days_between_donations) AS avg_days_between_donations,
       AVG(years_since_first_donation) AS avg_years_since_first_donation
FROM donor_activity
GROUP BY first_donation_year, donation_frequency_group
ORDER BY first_donation_year, donation_frequency_group;
	
-- 7
WITH planned_donations AS (
  SELECT DISTINCT user_id, donation_date, donation_type
  FROM donorsearch.donation_plan
),
actual_donations AS (
  SELECT DISTINCT user_id, donation_date
  FROM donorsearch.donation_anon
),
palan_vs_act as (
	select
		pd.user_id,
		pd.donation_date,
		pd.donation_type,
		case when ad.user_id is not null then 1 else 0 end as complite
    FROM planned_donations pd
    LEFT JOIN actual_donations ad ON pd.user_id = ad.user_id AND pd.donation_date = ad.donation_date
)
SELECT DISTINCT 
	donation_type,
	COUNT(*) as total_planned_donations,
	SUM(complite) as completed_donations,
	ROUND((SUM(complite)/COUNT(*)::numeric) * 100,2) as completion_rate
from palan_vs_act
group by donation_type






