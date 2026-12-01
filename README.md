# Mobile Game User Acquisition (UA), Cohort LTV & Budget Allocation Pipeline

An end-to-end analytical workflow combining **PostgreSQL** and **Nonlinear Excel Modeling** to evaluate player lifetime value (LTV), forecast multi-horizon Return on Ad Spend (ROAS), optimize quarterly UA budget allocation under diminishing returns, and plan creative production schedules across two mobile titles (`Game A` and `Game B`).

> **Confidentiality & Data Note:** Raw proprietary datasets, internal assignment briefs, and specific financial figures are excluded from this repository. The accompanying Excel templates (`Plan_&_Spend_Allocation_Mode_Template.xlsx` and `Creatives_Planner_Template.xlsx`) retain their complete formula architecture with zeroed-out input cells, while the SQL pipeline documents the exact cleaning, reconciliation, and modeling logic.

---

## Architecture & Workflow Overview

The pipeline is structured into four sequential analytical phases:

1. **Phase 0 — Two-Layer Data Hygiene & Cross-Source Reconciliation (PostgreSQL)**
2. **Phase 1 — Cohort LTV/ROAS Modeling & Cross-Title Generalization (PostgreSQL)**
3. **Phase 2 — Quarterly Budget Allocation Under Diminishing Returns (SQL + Excel GRG Nonlinear Solver)**
4. **Phase 3 — Creative Wear-Out Forecasting & Phased Batch Scheduling (SQL + Excel)**

---

## Phase 0: Data Hygiene, Cleaning & Reconciliation (PostgreSQL)

Before modeling player value or spend efficiency, raw daily acquisition, cohort, telemetry, and creative logs were ingested into PostgreSQL and audited across two validation layers:

### 1. Structural & Schema Auditing
* **Explicit Type Casting:** Configured strict schemas (`DATE`, `NUMERIC`, `INTEGER`, `VARCHAR`) during bulk ingestion to prevent silent type coercion.
* **Control Character & Whitespace Scrubbing:** Audited text dimensions for hidden carriage return artifacts (`\r` / CRLF) and leading/trailing spaces that corrupt string joins and `GROUP BY` keys.
* **Domain & Bound Checks:** Verified non-negative numeric bounds across spend, impressions, installs, and revenue; validated ISO 2-letter lowercase country codes (`LOWER(country) = country` and `LENGTH(country) = 2`); and audited primary grain uniqueness to prevent join-induced double-counting.
* **Null Country Standardization:** Verified that blank country codes represented real activity rather than corrupt rows (confirming no collision with ISO unknown code `'xx'`) and standardized missing country labels cleanly.

### 2. Business-Logic Filtering & Source Reconciliation
* **MMP vs. Network-Reported Installs:** Cross-checked Mobile Measurement Partner (`installs_mmp`), self-attributing network installs, and cohort installs across platforms and install dates. Confirmed exact parity between MMP and cohort installs, establishing `installs_mmp` as the single unbiased CPI denominator.
* **Paid Attribution Scope (`true_paid_cells`):** Separated non-paid traffic (`Organic`, `Unattributed`, `Store-Search`) and zero-spend ghost attribution rows from active paid cells (`SUM(cost) > 0` at the `country × platform × network` grain) to prevent `#DIV/0!` errors and artificial CPI dilution. Audited excluded zero-spend paid cells to verify negligible materiality before filtering.
* **Revenue Monotonicity & Hierarchy Audit:** Verified that mediation ad revenue never exceeded all-sources ad revenue and that cumulative revenue remained strictly non-decreasing across post-install milestones ($D0 \rightarrow D7 \rightarrow D30 \rightarrow D180$).
* **Creative Grain Deduplication:** Identified summary/combined rows duplicating campaign-level figures inside creative daily logs and resolved grain distortion by apportioning campaign UA cost and impressions across valid creative IDs using MMP install shares (with an equal-split fallback when grain installs equal zero).

---

## Phase 1: Multi-Horizon Cohort LTV & ROAS Modeling (PostgreSQL)

### 1. Post-D30 Revenue Scaling ($D0$ through $D180$)
Because all-sources ad revenue tracking concludes at Day 30 while mediation ad revenue and In-App Purchases (IAP) continue through Day 180, post-D30 cumulative revenue is bounded rather than left underestimated:

* **D0–D30 Total Revenue:**

$$\text{Total Rev}_{dN} = \text{Ad Rev}_{\text{All Sources},\,dN} + \text{IAP Rev}_{dN}$$

* **D60–D180 Lower Bound (Additive Floor):** Adds observed post-D30 mediation lift onto the D30 all-sources base:

$$\text{Total Rev}_{\text{Low},\,dN} = \text{Ad Rev}_{\text{All Sources},\,d30} + \left(\text{Ad Rev}_{dN} - \text{Ad Rev}_{d30}\right) + \text{IAP Rev}_{dN}$$

* **D60–D180 Upper Bound (Ratio-Scaled):** Scales post-D30 mediation revenue by each cohort's observed D30 all-sources-to-mediation ratio (falling back to the additive floor if $\text{Ad Rev}_{d30} = 0$):

$$\text{Total Rev}_{\text{High},\,dN} = \text{Ad Rev}_{dN} \times \left(\frac{\text{Ad Rev}_{\text{All Sources},\,d30}}{\text{Ad Rev}_{d30}}\right) + \text{IAP Rev}_{dN}$$

### 2. Strict Cohort Maturity Cutoffs
To prevent immature recent cohorts from biasing historical averages downward, every milestone calculation enforces an exact install-date cutoff relative to the observation date (`D7`, `D30`, `D60`, `D90`, `D120`, and `D180`).

### 3. Step-Multiplier Growth & Tail Decay ($D180 \rightarrow D365$)
* **Learned Step Multipliers:** Calculated historical step-to-step cumulative revenue growth ratios strictly from fully mature 180-day cohorts:

$$m_{a \to b} = \frac{\sum \text{Rev}_b}{\sum \text{Rev}_a}$$

  Younger cohorts are stepped forward sequentially from their latest mature milestone through D180.
* **Decayed 1-Year Tail Extrapolation:** Because Day 365 lies beyond the 180-day observation window and player monetization flattens over time, straight-line scaling over the remaining 185 days ($\frac{185}{60} = 3.083\times$) is avoided in favor of conservative ($1.25\times$) and optimistic ($1.75\times$) decayed multipliers applied to the observed $D120 \rightarrow D180$ growth gain:

$$m_{180 \to 365,\,\text{low}} = 1 + 1.25 \times \max\left(\frac{\text{Rev}_{d180,\,\text{low}}}{\text{Rev}_{d120,\,\text{low}}} - 1,\; 0\right)$$

$$m_{180 \to 365,\,\text{high}} = 1 + 1.75 \times \max\left(\frac{\text{Rev}_{d180,\,\text{high}}}{\text{Rev}_{d120,\,\text{high}}} - 1,\; 0\right)$$

* **Cross-Game Backtesting:** Validated model accuracy on known mature cohorts and tested cross-title transferability (`Model A -> Game A`, `Model A -> Game B`, `Model B -> Game B`, `Model B -> Game A`) to isolate structural differences in monetization mix (hybrid IAP + ads vs. ad-heavy) and CPI levels.
* **Install-Weighted Roll-Ups:** Aggregated multi-country and platform summaries using install-weighted CPI so geo-mix shifts do not distort portfolio ROAS:

$$\text{Weighted CPI} = \frac{\sum (\text{Paid CPI}_i \times \text{Installs}_i)}{\sum \text{Installs}_i}$$

---

## Phase 2: Step-by-Step Excel Budget Optimization Model (`Plan_&_Spend_Allocation_Mode_Template.xlsx`)

To translate historical unit economics into an actionable 12-week quarterly spend plan, SQL baseline extractions were fed into a cell-level nonlinear optimization model (`network × platform × country`).

### Step 1: Lock Inputs to a Single Aligned Baseline Window
* **What We Did:** Extracted cell-level weekly spend, baseline 12-week spend ($\text{Weekly Spend} \times 12$), baseline CPI, baseline CPM, and projected D120 / 1-Year LTV strictly from a 4-week recent baseline period.
* **Why:** Anchoring both the numerator (cohort LTV) and denominator (auction CPI) to the exact same recent window prevents historical time-window mismatches, ensuring baseline ROAS reflects current auction pricing and player quality.

### Step 2: Model Network-Specific Diminishing Returns
* **What We Did:** Linked each cell's projected quarterly ROAS to its spend scaling ratio ($\frac{\text{Planned Q4 Spend}}{\text{Baseline 12-Week Spend}}$) using a power-law decay curve with network-specific elasticity exponents ($k$):

$$\text{Projected ROAS}_{\text{adj}} = \text{Baseline ROAS} \times \left(\frac{\text{Planned Q4 Spend}}{\text{Baseline 12-Week Spend}}\right)^{-k}$$

* **Why:** Doubling spend in a paid channel forces the ad network to bid into lower-intent audiences, raising CPI and lowering marginal return. Modeling diminishing returns at the cell level prevents the optimizer from dumping the entire budget into a single high-average-ROAS channel whose marginal efficiency collapses at scale.

### Step 3: Bake In Peak-Season CPI Inflation
* **What We Did:** Applied a $+25\%$ seasonal CPI inflation shock across the final 4 peak holiday weeks of the 12-week quarter (producing a $1.0833\times$ blended 12-week CPI factor) while holding per-player LTV constant:

$$\text{Expected Q4 Installs} = \frac{\text{Planned Q4 Spend}}{\text{Baseline CPI} \times \text{Seasonal CPI Factor}}$$

* **Why:** Q4 holiday auction competition drives up user acquisition costs without increasing player monetization; accounting for this upfront prevents over-optimistic install and payback forecasts.

### Step 4: Configure Decision Variables, Guardrails & GRG Nonlinear Solver
* **What We Did:** Set `Planned Q4 Spend` per active cell as the decision variables (initializing cells at their baseline spend prior to running Excel's **GRG Nonlinear Solver**, while locking inactive baseline cells at `$0`), maximizing total projected quarterly revenue / net profit subject to four operational guardrails:
  1. **Total Quarterly Budget Cap:** $\sum \text{Planned Q4 Spend} \le \text{Quarterly Budget Cap}$
  2. **Payback Floor (CFO Rule):** Portfolio blended D120 ROAS must clear $\ge 100\%$ across the quarter:
     $$\text{Blended D120 ROAS} = \frac{\sum \text{Projected D120 Revenue}}{\sum \text{Planned Q4 Spend}} \ge 100\%$$
  3. **Network Continuity Floor:** Each core `network × platform` line must retain at least $40\%$ of its 12-week baseline spend so no active acquisition channel is shut down completely.
  4. **Cell Scaling Ceiling:** Individual cells are capped at $\le 2.0\times$ their 12-week baseline spend to stay within the calibrated diminishing-returns curve.
* **Why:** Initializing GRG Nonlinear at baseline values avoids poor local optima, while combining payback, continuity, and scaling constraints balances top-line user growth against capital efficiency.

---

## Phase 3: Step-by-Step Excel Creative Production Planner (`Creatives_Planner_Template.xlsx`)

Because rising ad frequency causes audience fatigue—reducing Installs Per Mille ($\text{IPM}$) and inflating $\text{CPI} = \frac{\text{CPM}}{\text{IPM}}$—creative supply must be engineered directly from the Phase 2 spend plan.

### Step 1: Forecast Cell-Level Impression Demand (`Cell Calculator` Tab)
* **What We Did:** Converted each cell's optimized quarterly spend from Phase 2 into total 12-week impression volume using its baseline CPM, then split impressions into two windows:

$$\text{Total Q4 Impressions} = \left(\frac{\text{Planned Q4 Spend}}{\text{Baseline CPM}}\right) \times 1{,}000$$

$$\text{Existing Creative Impressions (Weeks 1–2)} = \text{Total Q4 Impressions} \times \frac{2}{12}$$

$$\text{New Creative Impressions (Weeks 3–12)} = \text{Total Q4 Impressions} \times \frac{10}{12}$$

* **Why:** Existing live creatives carry the first two weeks of the quarter before saturating, meaning all remaining impression volume across Weeks 3–12 must be absorbed by newly produced creatives to hold baseline CPI steady.

### Step 2: Pool Impressions & Apply Network Wear-Out Caps (`Network & Format Plan` Tab)
* **What We Did:** Aggregated Weeks 3–12 new impression demand from individual country cells up to the **network level** (pooling cross-platform ad sets where networks share creative rotation across Android and iOS), then divided by each network's impression wear-out cap (the impression threshold where CPI rises $+30\%$ above baseline) and rounded up:

$$\text{Required New Creatives} = \left\lceil \frac{\text{Network W3–W12 Impressions}}{\text{Network Wear-Out Cap}} \right\rceil$$

* **Why:** Creatives rotate across geos within an ad network rather than sitting isolated in a single country. Rounding up fractional creative requirements at the country level would severely over-forecast asset needs in smaller markets.

### Step 3: Allocate Format Mix by Historical Day-7 Revenue Contribution
* **What We Did:** Weighted each creative format (`Video`, `Playable`, `Display`, `Search/Listing`) within a network by its historical Day-7 revenue contribution:

$$\text{Format Revenue Weight} = \text{Historical Network Spend Share} \times \text{Mature D7 ROAS}$$

Normalized weights across active formats, pruned low-impact formats contributing $<5\%$ of revenue share (while optionally reserving lightweight exploratory test slots), and reconciled rounded format counts to match each network's exact creative total.
* **Why:** High-IPM creatives can attract cheap but low-monetizing users; weighting format production by $\text{Spend Share} \times \text{Mature D7 ROAS}$ aligns creative production with downstream revenue quality rather than raw click or install volume.

### Step 4: Schedule Staggered Batch Delivery Cadence
* **What We Did:** Distributed required new creatives across three staggered production batches aligned to impression burn rates:
  * **Batch 1 (Ready End of Week 2 / Live Start of Week 3):** Replaces initial worn-out creatives as Weeks 1–2 end.
  * **Batch 2 (Ready End of Week 5):** Refreshes mid-quarter inventory before peak seasonal spend ramps up.
  * **Batch 3 (Ready End of Week 8):** Sustains impression capacity through the final peak weeks of the quarter.
* **Why:** Delivering all creatives at once risks premature fatigue or wasted production, whereas staggered delivery matches asset availability to weekly impression burn and prevents mid-quarter CPI drift.

---

## Repository Contents

* `README.md` — End-to-end documentation of the SQL pipeline, statistical methodology, and Excel optimization/planning models.
* `Scripts Folder` — PostgreSQL scripts covering structural cleaning, source reconciliation, post-D30 revenue scaling views, step-multiplier backtesting, and baseline metric extraction.
* `Plan_&_Spend_Allocation_Mode_Template.xlsx` — Formula-driven nonlinear budget allocation workbook (inputs zeroed out to preserve model mechanics without exposing proprietary data).
* `Creatives_Planner_Template.xlsx` — Formula-driven impression forecasting, wear-out calculation, format allocation, and batch scheduling workbook (inputs zeroed out).