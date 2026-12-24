/* Проект первого модуля: анализ данных для агентства недвижимости
 * Часть 2. Решаем ad hoc задачи
 * 
 * Автор: Анна
 * Дата: май 2026 г.
*/



-- Задача 1: Время активности объявлений
-- Определим аномальные значения (выбросы) по значению перцентилей:
WITH limits AS (
    SELECT
        PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.flats
),
-- Найдём id объявлений, которые не содержат выбросы, также оставим пропущенные данные:
filtered_id AS(
    SELECT id
    FROM real_estate.flats
    WHERE
        total_area < (SELECT total_area_limit FROM limits)
        AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
        AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
        AND ((ceiling_height < (SELECT ceiling_height_limit_h FROM limits)
        AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) OR ceiling_height IS NULL) 
        AND id <> 12971 AND id<>1436 AND id<>22831 AND id<>8793
    ),
-- Выделяем Питер и область, делим на категории, 2015-2018 гг. 
region_category AS (
	SELECT 
    	id,
    	city,
    	last_price/total_area AS price,
    	CASE 
        	WHEN city = 'Санкт-Петербург' THEN 'Санкт-Петербург'
        	ELSE 'ЛенОбл'
   	 	END AS region,
    	CASE 
        	WHEN days_exposition <= 30 THEN 'до месяца'
        	WHEN days_exposition <= 90 THEN 'до трех месяцев'
        	WHEN days_exposition <= 180 THEN 'до полугода'
        	WHEN days_exposition > 180 THEN 'более полугода'
        	ELSE 'non category'
    	END AS activity_segment
	FROM real_estate.flats
	LEFT JOIN real_estate.city USING (city_id) 
	LEFT JOIN real_estate.advertisement USING (id) 
	LEFT JOIN real_estate.type USING (type_id)
	WHERE type = 'город' AND (first_day_exposition BETWEEN '2015-01-01' AND '2018-12-31'))
-- Основной запрос
SELECT 
	region,
	activity_segment,
	COUNT (id) AS count_id,
	ROUND(COUNT(id)::NUMERIC/SUM(COUNT(id)) OVER (PARTITION BY region),3)*100 AS pct_share_in_region,
	ROUND(AVG(price)) AS avg_price,
	ROUND(AVG(total_area)::NUMERIC,2) AS avg_total_area,
	ROUND(AVG(kitchen_area)::NUMERIC,2) AS kitchen_area_area,
	PERCENTILE_CONT (0.5) WITHIN GROUP(ORDER BY rooms) AS mediana_rooms,
	PERCENTILE_CONT (0.5) WITHIN GROUP(ORDER BY balcony) AS mediana_balcony,
	PERCENTILE_CONT (0.5) WITHIN GROUP(ORDER BY floors_total) AS mediana_floors_total,
	ROUND(PERCENTILE_CONT (0.5) WITHIN GROUP(ORDER BY ceiling_height)::NUMERIC,1) AS mediana_ceiling_height,
	ROUND(SUM(CASE WHEN is_apartment = 1 THEN 1 ELSE 0 END)::NUMERIC/COUNT(ID),2) AS pct_appartament,
	ROUND(SUM(CASE WHEN open_plan = 1 THEN 1 ELSE 0 END)::NUMERIC/COUNT(ID),2) AS pct_open_plan
FROM filtered_id
JOIN region_category USING (id) 
JOIN real_estate.flats USING(id) 
GROUP BY region, activity_segment
ORDER BY region DESC;

set lc_time = 'ru_RU';

-- Задача 2: Сезонность объявлений
-- Определим аномальные значения (выбросы) по значению перцентилей:
WITH limits AS (
    SELECT
        PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY total_area) AS total_area_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY rooms) AS rooms_limit,
        PERCENTILE_DISC(0.99) WITHIN GROUP (ORDER BY balcony) AS balcony_limit,
        PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_h,
        PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY ceiling_height) AS ceiling_height_limit_l
    FROM real_estate.flats
),
-- Найдём id объявлений, которые не содержат выбросы, также оставим пропущенные данные
filtered_id AS(
    SELECT id
    FROM real_estate.flats
    WHERE
        total_area < (SELECT total_area_limit FROM limits)
        AND (rooms < (SELECT rooms_limit FROM limits) OR rooms IS NULL)
        AND (balcony < (SELECT balcony_limit FROM limits) OR balcony IS NULL)
        AND ((ceiling_height < (SELECT ceiling_height_limit_h FROM limits)
        AND ceiling_height > (SELECT ceiling_height_limit_l FROM limits)) OR ceiling_height IS NULL) 
        AND id <> 12971 AND id<>1436 AND id<>22831 AND id<>8793
    ),
-- День публикации, только города, 2015-2018 гг. 
first_day AS (
	SELECT
		COUNT(*) AS pub_count,
    	TO_CHAR(first_day_exposition, 'TMmon') AS pub_month_year,
    	ROUND(AVG(last_price/total_area)::NUMERIC, 2) AS pub_avg_price_for_metr,
    	ROUND(AVG(total_area)::NUMERIC,2) AS pub_avg_total_area
    FROM real_estate.flats
	LEFT JOIN real_estate.city USING (city_id) 
	LEFT JOIN real_estate.advertisement USING (id) 
	LEFT JOIN real_estate.type USING (type_id)
	JOIN filtered_id ON filtered_id.id = flats.id 
	WHERE type = 'город' AND (first_day_exposition BETWEEN '2015-01-01' AND '2018-12-31') 
	GROUP BY pub_month_year
	ORDER BY pub_month_year),
--День снятия объявления, только города, 2015-2018 гг. 
last_day AS (
	SELECT 
		COUNT(*) AS sale_count,
    	TO_CHAR((first_day_exposition+(days_exposition*INTERVAL '1day'))::DATE, 'TMmon') AS sale_month_year,
    	ROUND(AVG(last_price/total_area)::NUMERIC,2) AS sale_avg_price_for_metr,
    	ROUND(AVG(total_area)::NUMERIC,2) AS sale_avg_total_area
    FROM real_estate.flats
	LEFT JOIN real_estate.city USING (city_id) 
	LEFT JOIN real_estate.advertisement USING (id) 
	LEFT JOIN real_estate.type USING (type_id)
	JOIN filtered_id ON filtered_id.id = flats.id 
	WHERE type = 'город' AND (first_day_exposition BETWEEN '2015-01-01' AND '2018-12-31') AND days_exposition IS NOT NULL
	GROUP BY sale_month_year
	ORDER BY sale_month_year)
--Основной запрос	
SELECT 
	pub_month_year AS month_year,
	pub_count,
	sale_count,
	pub_avg_price_for_metr,
	sale_avg_price_for_metr,
	pub_avg_total_area,
	sale_avg_total_area	
FROM first_day AS f FULL JOIN last_day AS l ON f.pub_month_year=l.sale_month_year
ORDER BY EXTRACT(MONTH FROM TO_DATE(f.pub_month_year, 'TMmon')),  
    EXTRACT(MONTH FROM TO_DATE(l.sale_month_year, 'TMmon'));
	


	



