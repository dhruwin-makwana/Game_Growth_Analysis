# Mobile Game User Acquisition (UA), Cohort LTV & Budget Allocation Pipeline

An end-to-end analytical workflow combining **PostgreSQL** and **Nonlinear Excel Modeling** to evaluate player lifetime value (LTV), forecast multi-horizon Return on Ad Spend (ROAS), optimize quarterly UA budget allocation under diminishing returns, and plan creative production schedules across two mobile titles (`Game A` and `Game B`).

> **Confidentiality & Data Note:** Raw proprietary datasets, internal assignment briefs, and specific financial outputs are excluded from this repository. The accompanying spreadsheet models retain their complete formula architecture with zeroed-out input cells, while the SQL pipeline documents the exact cleaning, reconciliation, and modeling logic.

---

## Architecture & Workflow Overview

The project is organized into four sequential analytical phases:

1. **Phase 0 — Two-Layer Data Hygiene & Cross-Source Reconciliation (PostgreSQL)**
2. **Phase 1 — Cohort LTV/ROAS Modeling & Cross-Title Generalization (PostgreSQL)**
3. **Phase 2 — Quarterly Budget Allocation Under Diminishing Returns (SQL + Excel GRG Nonlinear Solver)**
4. **Phase 3 — Creative Wear-Out Forecasting & Phased Batch Scheduling (SQL + Excel)**

---

## Phase 0: Data Hygiene, Cleaning & Reconciliation

Before modeling player value or spend efficiency, raw daily acquisition, cohort, telemetry, and creative logs were ingested into PostgreSQL and audited across two validation layers:

### 1. Structural & Schema Auditing
* **Explicit Type Casting:** Configured strict schemas (`DATE`, `NUMERIC`, `INTEGER`, `VARCHAR`) during bulk ingestion to prevent silent type coercion.
* **Control Character & Whitespace Scrubbing:** Audited text dimensions for hidden carriage return artifacts (`\r` / CRLF) and leading/trailing spaces that corrupt string joins and `GROUP BY` keys.
* **Domain & Bound Checks:** Verified non-negative numeric bounds across spend, impressions, installs, and revenue; validated ISO 2-letter lowercase country codes (`LOWER(country) = country` and `LENGTH(country) = 2`); and audited primary grain uniqueness to prevent join-induced double-counting.
* **Null Country Standardization:** Verified that blank country codes represented real activity rather than corrupt rows (confirming no collision with ISO unknown code `'xx'`) and standardized missing country labels cleanly.

### 2. Business-Logic Filtering & Source Reconciliation
* **MMP vs. Network-Reported Installs:** Cross-checked Mobile Measurement Partner (`installs_mmp`), self-attributing network installs, and cohort installs across platforms and install dates. Confirmed exact parity between MMP and cohort installs, establishing `installs_mmp` as the single unbiased CPI denominator.
* **Paid Attribution Scope (`true_paid_cells`):** Separated non-paid traffic (`Organic`, `Unattributed`, `Store-Search`) and zero-spend ghost attribution rows from active paid cells (`SUM(cost) > 0` at the `country × platform × network` grain) to prevent `#DIV/0!` errors and artificial CPI dilution. Audited excluded zero-spend paid cells to verify negligible materiality before filtering.
* **Revenue Monotonicity & Hierarchy Audit:** Verified that mediation ad revenue never exceeded all-sources ad revenue (`ad_rev_dN <= ad_rev_all_sources_dN`) and that cumulative revenue remained strictly non-decreasing across post-install milestones (`D0 -> D7 -> D30 -> D180`).
* **Creative Grain Deduplication:** Identified summary/combined rows duplicating campaign-level figures inside creative daily logs and resolved grain distortion by apportioning campaign UA cost and impressions across valid creative IDs using MMP install shares (with an equal-split fallback when grain installs equal zero).

---

## Phase 1: Multi-Horizon Cohort LTV & ROAS Modeling

### 1. Post-D30 Revenue Scaling (`D0` through `D180`)
Because all-sources ad revenue tracking concludes at Day 30 while mediation ad revenue and In-App Purchases (IAP) continue through Day 180, post-D30 cumulative revenue is bounded rather than left underestimated:
* **D0–D30 Total Revenue:** $\text{Ad Rev}_{\text{All Sources}, dN} + \text{IAP Rev}_{dN}$
* **D60–D180 Lower Bound (Additive Floor):** $\text{Ad Rev}_{\text{All Sources}, d30} + (\text{Ad Rev}_{dN} - \text{Ad Rev}_{d30}) + \text{IAP Rev}_{dN}$
* **D60–D180 Upper Bound (Ratio-Scaled):** $\text{Ad Rev}_{dN} \times \left(\frac{\text{Ad Rev}_{\text{All Sources}, d30}}{\text{Ad Rev}_{d30}}\right) + \text{IAP Rev}_{dN}$

### 2. Strict Cohort Maturity Cutoffs
To prevent immature recent cohorts from biasing historical averages downward, every milestone calculation enforces an exact install-date cutoff relative to the observation date (`D7`, `D30`, `D60`, `D90`, `D120`, and `D180`).

### 3. Step-Multiplier Growth & Tail Decay (`D180 -> D365`)
* **Learned Step Multipliers:** Calculated historical step-to-step cumulative revenue growth ratios ($m_{a \to b} = \frac{\sum \text{Rev}_b}{\sum \text{Rev}_a}$) strictly from fully mature 180-day cohorts, stepping younger cohorts forward from their latest mature milestone.
* **Decayed 1-Year Tail Extrapolation:** Because Day 365 lies beyond the 180-day observation window and player monetization flattens over time, straight-line scaling over the remaining 185 days is avoided in favor of conservative (`1.25x`) and optimistic (`1.75x`) decayed multipliers applied to the observed `D120 -> D180` growth gain.
* **Cross-Game Backtesting:** Validated model accuracy on known mature cohorts and tested cross-title transferability (`Model A -> Game A`, `Model A -> Game B`, `Model B -> Game B`, `Model B -> Game A`) to isolate structural differences in monetization mix (hybrid IAP + ads vs. ad-heavy) and CPI levels.
* **Install-Weighted Roll-Ups:** Aggregated multi-country and platform summaries using install-weighted CPI ($\frac{\sum \text{CPI}_i \times \text{Installs}_i}{\sum \text{Installs}_i}$) so mix shifts do not distort portfolio ROAS.

---

## Phase 2: Quarterly Budget Allocation Model

To translate historical unit economics into a 12-week quarterly spend plan, SQL baseline extractions were paired with a cell-level nonlinear optimization model (`network × platform × country`):

* **Aligned Baseline Window:** Extracted weekly spend, CPI, CPM, and cohort LTV strictly from a 4-week recent baseline window so numerator (cohort quality) and denominator (auction CPI) reflect identical market conditions.
* **Diminishing Returns Curve:** Modeled marginal efficiency decay as spend scales relative to baseline using network-specific elasticity exponents ($k$):
  $$\text{Projected ROAS} = \text{Baseline ROAS} \times \left(\frac{\text{Planned Spend}}{\text{Baseline 12-Week Spend}}\right)^{-k}$$
* **Seasonal CPI Shock:** Incorporated a peak-season CPI inflation multiplier across the final 4 weeks of the quarter while holding per-player LTV constant.
* **Solver Objective & Constraints:** Configured Excel's **GRG Nonlinear Solver** (initialized at baseline values to avoid poor local optima) to maximize quarterly revenue/net profit subject to:
  * Total quarterly budget cap
  * Portfolio-level D120 payback floor ($\text{Blended D120 ROAS} \ge 100\%$)
  * Minimum network continuity floors ($\ge 40\%$ of baseline per core network line) and maximum cell scaling caps ($\le 2.0\times$ baseline)

---

## Phase 3: Creative Wear-Out & Phased Production Plan

Because rising ad frequency reduces Installs Per Mille ($\text{IPM}$) and inflates $\text{CPI} = \frac{\text{CPM}}{\text{IPM}}$, creative supply must scale alongside impression volume:

1. **Cell-to-Network Impression Demand:** Converted planned quarterly cell spend into 12-week impression volume using baseline cell CPMs, separating Weeks 1–2 (covered by existing live creatives) from Weeks 3–12 (requiring fresh creative production).
2. **Network-Level Wear-Out Pooling:** Applied network-specific impression retirement thresholds (where CPI reaches $+30\%$ above baseline) at the **network level** rather than individual country level—preventing fractional country round-ups from overstating required asset counts.
3. **Revenue-Weighted Format Mix:** Allocated creative counts across formats (`Video`, `Playable`, `Display`, `Search/Listing`) weighted by historical Day-7 revenue contribution ($\text{Spend Share} \times \text{Mature D7 ROAS}$), pruning underperforming formats below a $5\%$ contribution threshold while reserving small exploratory test slots where appropriate.
4. **Staggered Batch Cadence:** Structured production delivery across three phased batches (end of Week 2, Week 5, and Week 8) to prevent mid-quarter creative exhaustion.

---

## Repository Contents

* `README.md` — Project overview, analytical methodology, and modeling logic.
* `*.sql` — End-to-end PostgreSQL scripts covering structural audits, source reconciliation, revenue scaling views, step-multiplier backtesting, and baseline metric extraction.
* `*.xlsx` — Formula-driven budget optimization and creative production planning workbook (input values zeroed out to preserve model structure without exposing proprietary metrics).