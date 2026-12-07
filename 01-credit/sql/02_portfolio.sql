-- Fixed 24-month cohort comparison with equal follow-up.
CREATE VIEW portfolio AS
WITH quarterly AS (
    SELECT substr(vintage, 1, 4) AS year,
           1 + (cast(substr(vintage, 6, 2) AS integer) - 1) / 3 AS quarter,
           sector, count(*) AS funded_loans, sum(amount_usd) AS approved_usd,
           sum(bad24) AS writeoffs, avg(bad24) AS writeoff_rate
    FROM cohort
    GROUP BY year, quarter, sector
)
SELECT *, sum(funded_loans) OVER (PARTITION BY sector ORDER BY year, quarter)
          AS cumulative_funded_loans
FROM quarterly;

CREATE VIEW test_segments AS
SELECT c.sector, count(*) AS loans, sum(c.bad24) AS writeoffs,
       avg(c.bad24) AS observed, avg(s.pd) AS predicted
FROM cohort c JOIN test_scores s USING (source_row)
GROUP BY c.sector;

-- Denominator stays fixed within each fully observed annual cohort.
CREATE VIEW vintage_curves AS
WITH RECURSIVE ages(age) AS (
    VALUES (1) UNION ALL SELECT age + 1 FROM ages WHERE age < 24
), annual AS (
    SELECT substr(vintage, 1, 4) AS year, count(*) AS loans
    FROM cohort GROUP BY year
), events AS (
    SELECT substr(vintage, 1, 4) AS year, event_month, count(*) AS writeoffs
    FROM cohort WHERE bad24 = 1 GROUP BY year, event_month
)
SELECT a.year, g.age, a.loans,
       1.0 * sum(coalesce(e.writeoffs, 0)) OVER (PARTITION BY a.year ORDER BY g.age)
           / a.loans AS cumulative_writeoff_rate
FROM annual a CROSS JOIN ages g
LEFT JOIN events e ON e.year = a.year AND e.event_month = g.age;
