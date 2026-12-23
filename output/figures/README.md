# Figure descriptions

Accessible descriptions for the generated PNG figures in `output/figures/<source>/`. Figures use black marks with distinct shapes and line types; Palay is emphasized with a thicker solid line and larger marker.

| File | Description |
| --- | --- |
| `fig_2.1_production_volume.png` | Line chart of crop production volume in thousand metric tons for Table 2.1. Seven series are shown: Palay, Sugarcane, Coconut, Banana, Corn, 17 other named crops aggregated into one series, and Other Crops. X-axis is year (2015-2019 for `ssa2020`, 2017-2021 for `ssaf2022`, 2015-2021 for `combined`). |
| `fig_2.3_value_of_production.png` | Line chart of crop value of production in million pesos at current prices for Table 2.3. Uses the same seven crop series and source-specific year range as Figure 2.1. |
| `fig_2.5_palay_ecosystem_semester.png` | Three-panel line chart for Table 2.5: Production (million metric tons), Area Harvested (million hectares), and Yield Per Hectare (metric tons). Each panel shows five top-level Palay series: Total, Irrigated, Rainfed, January-June, and July-December, over the source-specific year range. |

Combined-source figures include a caption identifying which publication supplies 2015-2016 and 2017-2021 and noting that overlapping years use SSAF 2022 revisions recorded in `data/clean/combined/_revisions.csv`.

## Exploratory Palay/RTL context figures

`scripts/get-exploratory-plots.R` writes these figures to `output/figures/combined/` from the merged 2015-2021 dataset. They are descriptive only and make no causal claim: 2019 is a partial RTL implementation year, 2020-2021 include COVID-19 and weather shocks, and 2015-2016 come from SSA 2020 while 2017-2021 come from SSAF 2022.

| File | Description |
| --- | --- |
| `fig_palay_indexed_trends.png` | Line chart indexing Total Palay Production, Area Harvested, and Yield Per Hectare to 2015 = 100 over 2015-2021. Production ends near 110, Area Harvested near 103, and Yield Per Hectare near 106. A dotted horizontal line marks the 2015 baseline; a dashed vertical line marks 2019. |
| `fig_palay_pre_post_means.png` | Three-panel line chart of annual Total Palay Production, Area Harvested, and Yield Per Hectare with dashed pre-law mean lines (2015-2018) and dotted post mean lines (2020-2021). Post mean is 5.9% higher for production, 1.2% higher for area harvested, and 4.6% higher for yield. The 2019 point is an open circle and is excluded from both means. A dashed vertical line marks 2019. |
| `fig_palay_ecosystem_shares.png` | Two-panel line chart of Irrigated and Rainfed shares of national Palay Production and Area Harvested over 2015-2021. Irrigated accounts for roughly 78% of production and 69% of area harvested; Rainfed accounts for the remainder. A dashed vertical line marks 2019. |
| `fig_palay_semester_shares.png` | Two-panel line chart of January-June and July-December shares of national Palay Production and Area Harvested over 2015-2021. July-December accounts for roughly 54-58% of production and area; January-June accounts for roughly 44-46%. A dashed vertical line marks 2019. |
| `fig_palay_implied_unit_value.png` | Line chart with printed point labels of derived nominal Palay implied unit value (Table 2.3 value of production divided by Table 2.1 production volume) in PHP per kg, 2015-2021. Values rise from 17.19 in 2015 to 20.19 in 2018, then drop to 16.71 in 2019, 16.52 in 2020, and 16.67 in 2021. This is not a farmgate price and is not inflation-adjusted. A dashed vertical line marks 2019. |
| `fig_palay_vs_crops_change.png` | Two-panel lollipop chart of percent change from the 2015-2018 mean to the 2020-2021 mean for Production volume and Area planted/harvested of the top five crops: Corn, Palay, Sugarcane, Coconut, and Banana. Palay is marked with a triangle and labeled in the legend; other crops are context only, not controls. |
| `fig_palay_vintage_revisions.png` | Two-panel line chart comparing SSA 2020 and SSAF 2022 values for overlapping 2017-2019: Palay value of production (million pesos, current prices) and derived implied unit value (PHP/kg). Top-level production, area, and yield are unchanged across vintages; the 2019 value is revised upward in SSAF 2022 (314,445.6 vs 305,045.6 million pesos). |
