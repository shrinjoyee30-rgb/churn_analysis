# Customer Churn & Retention Analysis

**Python · SQL (DuckDB) · pandas · survival analysis · scikit-learn · A/B testing**

An end-to-end churn study for **Nimbus Play**, a fictional Indian OTT streaming service with 42,000 customers and 34 months of history. It goes from messy raw exports to a costed, experiment-backed retention plan:

> **Why do subscribers leave, who will leave next month, and what is the cheapest way to keep them?**

![Overview page](docs/img/dashboard_overview.png)

---

## Headline results

| Question | Answer | Method |
|---|---|---|
| How bad is churn? | **5.57% a month** over the last 12 months (prior 12: 6.39%). **₹30.4 L of MRR** lost. | SQL reporting marts |
| How much of it is a choice? | **24.5% is involuntary**: failed UPI/card payments from people who still watch. | Churn-type split |
| Do churners disengage first? | Median **11.1 h** watched the month before cancelling vs **19.9 h** for those who stayed. | Mann–Whitney U, p < 0.001 |
| What did the Jan 2026 price rise cost? | **+7.28 pp** monthly churn on the Mobile plan (**+9.18 pp** in Tier 2/3 cities). | Difference-in-differences, bootstrap CI |
| What did the Android TV bug cost? | **+5.45 pp** churn on Android TV during Jul–Sep 2025. | Difference-in-differences |
| Is churn seasonal? | **20.6%** of sports fans leave in June (after the IPL), vs 4.8% of everyone else. **45%** come back. | Cohort tracking |
| What makes subscriptions last? | Annual billing: hazard ratio **0.12**. ₹1 trial promo: **2.06×** the hazard. | Kaplan–Meier, log-rank, Cox PH (C = 0.74) |
| Can we predict it? | ROC-AUC **0.71**, top-decile lift **3.2×**. The top 20% of scores catch **48%** of churners. | Gradient boosting, out-of-time validation |
| What works to keep people? | A **₹6 content nudge** gives +7.7 pp retention at **31.6× ROI**. 20% off gives +12.7 pp but only pays back for price-sensitive subscribers. A free month **loses money**. | Randomised experiment, 4 arms, n = 6,136 |
| What should we do in November? | Contact **5,818** of 13,980 renewals: an expected **486 saves** for **₹57 K** spend, about **₹8.2 L** net 12-month value. Leave the other 8,162 alone. | Expected-value targeting |

> ⚠️ **All data is synthetic.** It is simulated with known, planted behaviours (see [How the data is made](#how-the-data-is-made)). That makes it a fair test of the methods, because the tests check that each analysis *recovers* what was planted. The figures do not describe any real company.

---

## Dashboard

A self-contained web dashboard (`dashboard/index.html`) with no libraries. It is a single HTML file with hand-built SVG charts, and it has:

- **6 pages**: Overview, Churn drivers, Survival & cohorts, Personas, Risk model, Retention playbook
- tooltips on every mark and a **table view** behind every chart, for accessibility
- **light and dark modes**, a mobile layout and keyboard-navigable line charts
- a colour-blind-validated palette

| Churn drivers | Survival & cohorts |
|---|---|
| ![](docs/img/dashboard_drivers.png) | ![](docs/img/dashboard_survival.png) |
| **Personas** | **Risk model** |
| ![](docs/img/dashboard_personas.png) | ![](docs/img/dashboard_risk.png) |
| **Retention playbook** | **Dark mode** |
| ![](docs/img/dashboard_playbook.png) | ![](docs/img/dashboard_overview_dark.png) |

---

## Quick start

```bash
pip install -r requirements.txt
python -m churn all          # generate data → clean → SQL → stats → model → plan → dashboard  (~70 s)
open dashboard/index.html    # or just double-click it
pytest -q                    # 17 tests (~35 s)
```

Other entry points:

```bash
python -m churn analyse                 # re-run the analysis on existing raw exports (~40 s)
python notebooks/build_notebook.py      # rebuild + execute the analysis notebook, save figures
make all | make test | make notebook    # same, via Make
```

---

## Pipeline

```
data/raw/*.csv ──► churn/clean.py ──► DuckDB ──► sql/01_base.sql ──► customer_month (one row per subscription-month,
 (6 messy exports)   (pandas, logged      │                            lagged features, churn label)
                      CleaningReport)     └────► sql/02_reporting.sql ─► kpi_monthly, segment_churn, cohort_retention, …
                                                          │
         ┌────────────────────────────────────────────────┴──────────────────────────────────────┐
         ▼                     ▼                      ▼                      ▼                      ▼
   churn/stats.py        churn/stats.py         churn/model.py        churn/segment.py      churn/strategy.py
   χ², Mann–Whitney,     Kaplan–Meier, RMST,     logistic vs GBM,      K-means personas      A/B test analysis →
   diff-in-diff, IPL     log-rank, Cox PH        out-of-time, lift     (silhouette k)        expected-value plan
         └──────────────────────────────────────────────┬──────────────────────────────────────┘
                                                        ▼
                    dashboard/index.html · reports/summary.md · reports/at_risk_customers_nov_2026.csv
                    notebooks/churn_analysis.ipynb · reports/figures/*.png
```

| Step | What happens | Where |
|---|---|---|
| **1. Clean** | Fixes 5 gender encodings, impossible ages, city case, duplicate usage logs, a 9,999-hour logging glitch and negative sessions. Checks referential integrity. Every fix is counted. | `churn/clean.py` |
| **2. Model the data in SQL** | Builds the analysis grain: one row per active subscription per month. Window functions add *lagged* engagement (last month, 3-month average, trend), 3- and 6-month ticket and payment-failure counts, tenure and renewal flags. The label is whether the subscription ends that month. | `sql/01_base.sql` |
| **3. Report** | KPI marts: monthly churn by type, churn by segment (14 dimensions), cancellation reasons, cohort retention and pre-churn engagement. | `sql/02_reporting.sql` |
| **4. Explore & test** | Chi-square with Cramér's V, Mann–Whitney, two difference-in-differences natural experiments with bootstrap CIs, and IPL seasonality. | `churn/stats.py` |
| **5. Survival** | Kaplan–Meier by plan, channel and genre; log-rank tests; restricted mean survival time; Cox proportional hazards. | `churn/stats.py` |
| **6. Predict** | Logistic regression vs gradient-boosted trees. Trained on Feb 2024 – Mar 2026 and tested on Apr – Oct 2026, both on renewals only. Reports lift, gains and permutation importance. | `churn/model.py` |
| **7. Segment** | K-means on standardised behaviour gives 4 personas (k chosen by silhouette), each with risk and 12-month value. | `churn/segment.py` |
| **8. Prescribe** | Analyses the randomised retention test overall and by segment, then picks the action with the highest expected net value for each subscriber, with a contact policy and a budget curve. | `churn/strategy.py` |

---

## Design decisions worth asking about

- **No leakage.** Every feature for month *m* uses data up to the end of *m − 1*. A test joins the feature back to the usage table and checks this.
- **Model the population that can churn.** Annual subscribers can't cancel mid-term. Including their months inflates AUC without helping anyone, so the model trains and scores only on rows with a renewal due.
- **Out-of-time validation**, not a random split. The test period includes the price rise and an IPL season the model never saw.
- **Causal claims come from designs, not correlations.** The price-rise and app-bug effects are difference-in-differences against an unaffected group. Retention offers are judged on the randomised experiment, not on who happened to receive them.
- **Uplift, not risk, decides who gets an offer.** A high-risk subscriber who won't respond to a discount shouldn't get one. The plan multiplies risk × measured risk reduction × value, minus cost, and leaves low-risk subscribers alone so they aren't reminded to cancel.
- **Involuntary churn is a separate problem.** A failed payment from a heavy viewer is an operations fix, not a marketing one.

---

## How the data is made

`churn/generate.py` simulates each customer month by month with a churn hazard driven by:

- tenure
- plan and billing cycle
- lagged engagement, including a "fading" state that precedes cancellation
- support tickets
- household profiles
- acquisition channel (₹1 Diwali promo)
- the Jan 2026 Mobile price rise, which hits Tier 2/3 cities harder
- an Android TV bug (Jul–Sep 2025)
- IPL seasonality with re-subscription
- payment failures (involuntary churn)

A 4-arm randomised retention experiment runs in Jun–Jul 2026 with heterogeneous effects by segment.

Realistic mess is added on top: inconsistent codes, impossible values, duplicates, glitches and missing survey answers. The output is 6 CSVs, about 800 K rows in total.

---

## Repository layout

```
churn/            generate · clean · warehouse · stats · model · segment · strategy · pipeline · CLI
sql/              01_base.sql (feature table) · 02_reporting.sql (marts)
notebooks/        churn_analysis.ipynb (executed, 12 sections) + build_notebook.py
dashboard/        template.html → index.html (data embedded at build time)
reports/          summary.md · at_risk_customers_nov_2026.csv · figures/
tests/            cleaning · SQL reconciliation & leakage · planted-finding recovery · model
docs/             CASE_STUDY.md (resume bullets, STAR story, interview Q&A) · img/
```

## Limitations

- The data is synthetic. Effect sizes are those planted, plus noise.
- Willingness to pay and content-catalogue changes are not modelled, and the 12-month value uses a simple geometric retention assumption.
- The experiment measures 90-day retention. Longer follow-up might show that discounts only delay churn.
- Cox proportional hazards is checked visually, not with formal Schoenfeld tests for every covariate.

MIT licensed.
