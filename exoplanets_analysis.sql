-- =====================================================================
--  Exploring 6,488 Exoplanets with SQL
--  Data: NASA Exoplanet Archive, Planetary Systems Composite Parameters
--        (PSCompPars), downloaded December 2026
--  Tool: MySQL 8
-- =====================================================================


-- ---------------------------------------------------------------------
-- 0. SETUP
--    Import the CSV as table `exoplanets` with ALL columns as TEXT.
--    (Importing with numeric types silently dropped 471 rows that had
--     blank numeric fields, so everything is imported as text and
--     converted in the cleaning view below.)
-- ---------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS space;
USE space;

-- Quick look at the raw table
SELECT COUNT(*) FROM exoplanets;          -- 6,488 rows
SELECT * FROM exoplanets LIMIT 10;
DESCRIBE exoplanets;


-- ---------------------------------------------------------------------
-- 1. DATA CLEANING: a view with readable names and proper numbers
--    NULLIF turns blank text into NULL, CAST turns text into numbers.
--    Distance is converted from parsecs to light-years (x 3.26156).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW planets AS
SELECT
  pl_name                                          AS planet,
  hostname                                         AS star,
  CAST(sy_pnum AS UNSIGNED)                        AS num_planets,
  discoverymethod                                  AS method,
  CAST(disc_year AS UNSIGNED)                      AS disc_year,
  disc_facility                                    AS facility,
  CAST(NULLIF(pl_orbper, '') AS DECIMAL(14,4))     AS orbit_days,
  CAST(NULLIF(pl_rade,   '') AS DECIMAL(10,3))     AS radius_earth,
  CAST(NULLIF(pl_bmasse, '') AS DECIMAL(12,3))     AS mass_earth,
  CAST(NULLIF(pl_eqt,    '') AS DECIMAL(8,1))      AS temp_k,
  CAST(NULLIF(st_teff,   '') AS DECIMAL(8,1))      AS star_temp_k,
  ROUND(CAST(NULLIF(sy_dist, '') AS DECIMAL(12,4)) * 3.26156, 1) AS dist_ly
FROM exoplanets;

-- Missing values per column (COUNT(column) skips NULLs)
SELECT
  COUNT(*)              AS total_planets,
  COUNT(radius_earth)   AS have_size,
  COUNT(mass_earth)     AS have_mass,
  COUNT(temp_k)         AS have_temp,
  COUNT(dist_ly)        AS have_distance,
  COUNT(orbit_days)     AS have_orbit
FROM planets;

-- Sanity checks on ranges
-- (The earliest year must be 1992, the first confirmed exoplanets.
--  It showed 1995 before the import fix, which revealed the dropped rows.)
SELECT
  MIN(disc_year), MAX(disc_year),
  MIN(radius_earth), MAX(radius_earth),
  MIN(dist_ly), MAX(dist_ly)
FROM planets;

-- Validation: should be > 0 after the fix (was 0 when rows were dropped)
SELECT COUNT(*) FROM planets WHERE star_temp_k IS NULL;

-- Understand the categorical columns
SELECT DISTINCT method FROM planets;


-- ---------------------------------------------------------------------
-- Q1. How has planet discovery grown over time?
--     found         = planets discovered that year
--     running_total = all planets known by the end of that year
-- ---------------------------------------------------------------------
SELECT
  disc_year,
  COUNT(*) AS found,
  SUM(COUNT(*)) OVER (ORDER BY disc_year) AS running_total
FROM planets
GROUP BY disc_year
ORDER BY disc_year;

-- Record years
SELECT disc_year, COUNT(*) AS found
FROM planets
GROUP BY disc_year
ORDER BY found DESC
LIMIT 5;


-- ---------------------------------------------------------------------
-- Q2. Which detection method dominated each decade?
--     WHERE runs before window functions, so the rank is computed in a
--     CTE and filtered in the outer query.
-- ---------------------------------------------------------------------
-- Planets found by each method overall
SELECT method, COUNT(*) AS planets_found
FROM planets
GROUP BY method
ORDER BY planets_found DESC;

WITH method_counts AS (
  SELECT
    FLOOR(disc_year / 10) * 10 AS decade,
    method,
    COUNT(*) AS n
  FROM planets
  GROUP BY decade, method
),
ranked AS (
  SELECT decade, method, n,
         RANK() OVER (PARTITION BY decade ORDER BY n DESC) AS rnk
  FROM method_counts
)
SELECT decade, method, n, rnk
FROM ranked
WHERE rnk = 1;


-- ---------------------------------------------------------------------
-- Q3. Which telescopes found the most planets?
-- ---------------------------------------------------------------------
-- Raw facility names first
SELECT facility, COUNT(*) AS n
FROM planets
GROUP BY facility
ORDER BY n DESC
LIMIT 10;

-- Grouped into 4 buckets, with % of all planets
SELECT
  CASE
    WHEN facility LIKE '%Kepler%' THEN 'Kepler'
    WHEN facility = 'K2'          THEN 'K2 (Kepler 2nd mission)'
    WHEN facility LIKE '%TESS%'   THEN 'TESS'
    ELSE 'Others (ground + other space)'
  END AS telescope_group,
  COUNT(*) AS planets_found,
  ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM planets), 1) AS pct
FROM planets
GROUP BY telescope_group
ORDER BY planets_found DESC;


-- ---------------------------------------------------------------------
-- Q4. What kinds of planets exist? (size classes, in Earth radii)
--     Classes follow those used in Kepler-mission research.
--     CASE stops at the first match, so each line needs only an upper limit.
--     Note: the result reflects detection bias (big planets are easier to find).
-- ---------------------------------------------------------------------
SELECT
  CASE
    WHEN radius_earth IS NULL THEN 'Unknown size'
    WHEN radius_earth < 1.25  THEN 'Earth-size'
    WHEN radius_earth < 2     THEN 'Super-Earth'
    WHEN radius_earth < 6     THEN 'Neptune-size'
    WHEN radius_earth < 15    THEN 'Jupiter-size'
    ELSE 'Larger than Jupiter'
  END AS size_class,
  COUNT(*) AS planets,
  ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM planets), 1) AS pct
FROM planets
GROUP BY size_class
ORDER BY planets DESC;


-- ---------------------------------------------------------------------
-- Q5. How common are "hot Jupiters"?
--     Giant planet (>= 6 Earth radii) with an orbit shorter than 10 days
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS hot_jupiters
FROM planets
WHERE radius_earth >= 6
  AND orbit_days < 10;

-- Share of all giant planets that are "hot" (conditional aggregation)
SELECT
  COUNT(*) AS all_giants,
  SUM(CASE WHEN orbit_days < 10 THEN 1 ELSE 0 END) AS hot_ones,
  ROUND(SUM(CASE WHEN orbit_days < 10 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS pct_hot
FROM planets
WHERE radius_earth >= 6;

-- The planets with the shortest "year"
SELECT planet, star,
       orbit_days,
       ROUND(orbit_days * 24, 1) AS orbit_hours
FROM planets
WHERE orbit_days IS NOT NULL
ORDER BY orbit_days ASC
LIMIT 5;


-- ---------------------------------------------------------------------
-- Q6. Which stars have the most planets?
--     HAVING filters groups (after GROUP BY); WHERE filters rows (before).
-- ---------------------------------------------------------------------
SELECT star, COUNT(*) AS planets
FROM planets
GROUP BY star
HAVING COUNT(*) >= 6
ORDER BY planets DESC;


-- ---------------------------------------------------------------------
-- Q7. Could any planet be Earth-like?
--     Simple exploratory filter, NOT an official habitability definition:
--     size 0.8-1.5 Earth radii AND equilibrium temperature 180-310 K
-- ---------------------------------------------------------------------
SELECT planet, star, radius_earth, temp_k, dist_ly
FROM planets
WHERE radius_earth BETWEEN 0.8 AND 1.5
  AND temp_k BETWEEN 180 AND 310
ORDER BY dist_ly;

SELECT COUNT(*) AS earth_like
FROM planets
WHERE radius_earth BETWEEN 0.8 AND 1.5
  AND temp_k BETWEEN 180 AND 310;


-- ---------------------------------------------------------------------
-- Q8. How near and how far are they?
-- ---------------------------------------------------------------------
-- Closest
SELECT planet, star, dist_ly
FROM planets
WHERE dist_ly IS NOT NULL
ORDER BY dist_ly ASC
LIMIT 5;

-- Farthest
SELECT planet, star, dist_ly
FROM planets
WHERE dist_ly IS NOT NULL
ORDER BY dist_ly DESC
LIMIT 5;
