create database uber_insights;
use uber_insights;

DROP TABLE IF EXISTS uber_trips;

CREATE TABLE uber_trips (
    request_id           INT,
    pickup_point         VARCHAR(50),
    driver_id            VARCHAR(50),
    status               VARCHAR(50),
    request_ts           DATETIME,
    drop_ts              DATETIME,
    pickup_clean         VARCHAR(50),
    driver_temp          VARCHAR(50),
    status_temp          VARCHAR(50),
    request_weekday      VARCHAR(20),
    trip_duration_hours  DECIMAL(5,2),
    unmet_flag           TINYINT,
    request_hour         INT,
    time_slot            VARCHAR(20)
);

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/uber_dataset_edited.csv'
INTO TABLE uber_trips
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n' -- Or '\n' if Unix style
IGNORE 1 LINES
(request_id, pickup_point, driver_id, status,
 @v_request_ts, @v_drop_ts,
 pickup_clean, driver_temp, status_temp,
 request_weekday, @v_trip_duration_hours,
 unmet_flag, request_hour, time_slot)
SET
 request_ts = STR_TO_DATE(NULLIF(@v_request_ts, 'NA'), '%d-%m-%Y %H:%i'),
 drop_ts = STR_TO_DATE(NULLIF(@v_drop_ts, 'NA'), '%d-%m-%Y %H:%i'),
 trip_duration_hours = CAST(NULLIF(
                             REPLACE(@v_trip_duration_hours, '#VALUE!', ''), ''
                           ) AS DECIMAL(5,2));


SELECT COUNT(*) AS total_rows
FROM uber_trips;

SELECT *
FROM uber_trips
LIMIT 10;

SELECT
  SUM(CASE WHEN request_ts IS NULL THEN 1 ELSE 0 END) AS null_request_ts,
  SUM(CASE WHEN drop_ts IS NULL THEN 1 ELSE 0 END)    AS null_drop_ts,
  SUM(CASE WHEN trip_duration_hours IS NULL THEN 1 ELSE 0 END) AS null_duration
FROM uber_trips;

-- Hourly unmet demand ratio (overall)
SELECT
    request_hour,
    COUNT(*) AS total_requests,
    SUM(unmet_flag) AS unmet_requests,
    ROUND(SUM(unmet_flag) * 100.0 / COUNT(*), 2) AS unmet_percentage
FROM uber_trips
GROUP BY request_hour
ORDER BY unmet_percentage DESC;

-- Pickup-wise completion rate
SELECT
    pickup_clean,
    COUNT(*) AS total_requests,
    SUM(CASE WHEN status_temp = 'TRIP COMPLETED' THEN 1 ELSE 0 END) AS completed_trips,
    ROUND(SUM(CASE WHEN status_temp = 'TRIP COMPLETED' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
        AS completion_rate_percentage
FROM uber_trips
GROUP BY pickup_clean
ORDER BY completion_rate_percentage ASC;

-- Time_slot + pickup → unmet percentage
SELECT
    pickup_clean,
    time_slot,
    COUNT(*) AS total_requests,
    SUM(unmet_flag) AS unmet_requests,
    ROUND(SUM(unmet_flag) * 100.0 / COUNT(*), 2) AS unmet_percentage
FROM uber_trips
GROUP BY pickup_clean, time_slot
ORDER BY pickup_clean, unmet_percentage DESC;

-- Top 3 worst hours per pickup (advanced)
WITH hourly_stats AS (
    SELECT
        pickup_clean,
        request_hour,
        COUNT(*) AS total_requests,
        SUM(unmet_flag) AS unmet_requests,
        ROUND(SUM(unmet_flag) * 100.0 / COUNT(*), 2) AS unmet_percentage
    FROM uber_trips
    GROUP BY pickup_clean, request_hour
)
SELECT *
FROM (
    SELECT
        pickup_clean,
        request_hour,
        total_requests,
        unmet_requests,
        unmet_percentage,
        ROW_NUMBER() OVER (
            PARTITION BY pickup_clean
            ORDER BY unmet_percentage DESC
        ) AS rn
    FROM hourly_stats
) t
WHERE rn <= 3
ORDER BY pickup_clean, unmet_percentage DESC;


-- Weekday + pickup pattern
SELECT
    pickup_clean,
    request_weekday,
    COUNT(*) AS total_requests,
    SUM(unmet_flag) AS unmet_requests,
    ROUND(SUM(unmet_flag) * 100.0 / COUNT(*), 2) AS unmet_percentage
FROM uber_trips
GROUP BY pickup_clean, request_weekday
ORDER BY unmet_percentage DESC;








