# 🪐 Exploring 6,488 Exoplanets with SQL

An exploratory data analysis of every confirmed exoplanet (planets outside our solar system), using NASA's public data and **MySQL**.

**Goal:** turn a raw scientific catalogue into clear, honest insights: how planet discovery evolved, which telescopes found the most, what kinds of planets exist, and whether any could be Earth-like.

---

## 📦 Data
- **Source:** [NASA Exoplanet Archive](https://exoplanetarchive.ipac.caltech.edu/), *Planetary Systems Composite Parameters* table (one row per confirmed planet)
- **Downloaded:** December 2026
- **Size:** 6,488 confirmed planets
- **Columns used:** planet name, host star, number of planets in the system, discovery method, discovery year, discovery facility, orbital period, radius, mass, equilibrium temperature, star temperature, distance

## 🛠️ Tools
MySQL 8 · MySQL Workbench

---

## 🧹 Data cleaning
1. **Found a silent data-loss bug.** The first import showed only 6,017 planets, and the earliest discovery as 1995, even though the first exoplanets were found in 1992. No planet had a missing star temperature, which is suspicious for real space data.
2. **Cause:** the import wizard dropped every row that had a blank in a numeric column.
3. **Fix:** re-imported all columns as text, then built a cleaning **view** (`planets`) that converts blanks to `NULL` with `NULLIF` and casts the text to numbers with `CAST`. This recovered **471 planets (7% of the data)**.
4. Renamed columns to readable names and added a distance column in light-years (1 parsec ≈ 3.26 light-years).

**Missing values after cleaning (out of 6,488):** size 50 · mass 31 · temperature 549 · distance 28 · orbital period 358

---

## 🔍 Questions and findings

### 1. How has planet discovery grown over time?
- Discoveries rose from a handful a year in the 1990s to over a thousand in a single year.
- **Record year: 2016 (1,503 planets)**, followed by 2014 (872). These two years alone account for **36.6%** of all known exoplanets, the result of the Kepler space telescope's large batches of confirmations.
- *SQL: `GROUP BY`, a running total with `SUM(COUNT(*)) OVER (ORDER BY ...)`*

### 2. Which detection method dominated each decade?
| Decade | Top method | Planets |
|---|---|---|
| 1990s | Radial velocity (star wobble) | 27 |
| 2000s | Radial velocity | 285 |
| 2010s | **Transit** (dimming of starlight) | **3,077** |
| 2020s | Transit | 1,666 |

Planet hunting shifted from the wobble method to the transit method in the 2010s.
- *SQL: CTEs, `RANK() OVER (PARTITION BY decade ORDER BY n DESC)`, filtering on the rank in an outer query*

### 3. Which telescopes found the most planets?
| Telescope | Planets | Share |
|---|---|---|
| Kepler | 2,786 | 42.9% |
| Others (ground + other space) | 2,121 | 32.7% |
| TESS | 1,031 | 15.9% |
| K2 (Kepler's 2nd mission) | 550 | 8.5% |

**One spacecraft, Kepler (including K2), discovered 51.4% of all known exoplanets.**
- *SQL: `CASE WHEN` with `LIKE`, percentages with a subquery*

### 4. What kinds of planets exist?
| Size class | Share |
|---|---|
| Neptune-size (2–6 × Earth) | 37.7% |
| Jupiter-size (6–15 × Earth) | 30.0% |
| Super-Earth (1.25–2 × Earth) | 18.7% |
| Earth-size (< 1.25 × Earth) | 9.0% |
| Larger than Jupiter (> 15 × Earth) | 3.8% |
| Unknown | 0.8% |

⚠️ **Detection bias:** big planets produce stronger signals and are easier to detect, so the catalogue over-represents large planets. It shows what our telescopes can see, not the true mix of planets in the galaxy.
- *Size classes follow the ones used in Kepler-mission research. SQL: `CASE WHEN` (first match wins), `NULL` handling*

### 5. How common are "hot Jupiters"?
- **820 of 2,192 giant planets (37.4%)** orbit their star in under 10 days. These are likely over-represented for the same detection-bias reason: they are the easiest planets to find.
- The fastest planet, **PSR J1719-1438 b**, completes an orbit in just **2.2 hours**.
- *SQL: conditional aggregation with `SUM(CASE WHEN ... THEN 1 ELSE 0 END)`*

### 6. Which stars have the most planets?
- **KOI-351 (Kepler-90) has 8 planets**, the same number as our solar system.
- **TRAPPIST-1** has 7.
- *SQL: `GROUP BY` + `HAVING`*

### 7. Could any planet be Earth-like?
- A simple filter (size 0.8–1.5 × Earth **and** equilibrium temperature 180–310 K) finds **29 candidates**.
- The closest is **Proxima Centauri b, just 4.2 light-years away**. The list also includes **TRAPPIST-1 e, f and g**, some of the most-studied potentially habitable worlds.
- ⚠️ This is a rough filter for exploration, **not** an official habitability assessment.
- *SQL: `BETWEEN`, multiple conditions*

### 8. How near and how far are they?
- **Closest:** Proxima Centauri b, at 4.2 light-years
- **Farthest:** SWEEPS-11 b, about 27,700 light-years away, near the centre of our galaxy
- *SQL: `ORDER BY` + `LIMIT`*

---

## 💡 What I learned
- Validating an import (row counts, minimum/maximum checks, "suspiciously complete" columns) can catch silent data loss.
- Window functions run **after** `WHERE`, so filtering on a rank needs a CTE or subquery.
- Data can carry **measurement bias**; good analysis explains what the data can and can't say.

## 📁 Files
- `exoplanets_analysis.sql`: all the queries, from setup and cleaning to the 8 questions, with comments
- `README.md`: this file

## ▶️ How to run
1. Download the CSV from the NASA Exoplanet Archive (PSCompPars table, the columns listed above).
2. In MySQL, create a database `space` and import the CSV as table `exoplanets`, **with all columns as text**.
3. Run `exoplanets_analysis.sql` top to bottom.
