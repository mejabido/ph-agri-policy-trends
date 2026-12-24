# Philippine Agricultural Policy Trends

Tools and tidy data for extracting, merging, and plotting Philippine crop statistics from Philippine Statistics Authority (PSA) publications.

## Project overview

This R project covers Tables 2.1-2.5 from two PSA publications:

- **Selected Statistics on Agriculture 2020** (SSA 2020): 2015-2019, including Table 2.4a.
- **Selected Statistics on Agriculture and Fisheries 2022** (SSAF 2022): 2017-2021.

The pipeline extracts borderless PDF tables into tidy long CSVs (`table_id`, `row_group`, `item`, `column`, `value`, `value_raw`, `flag`, `unit`, `source_page`), keeps each publication as a separate dataset, and merges them into a 2015-2021 series. SSAF 2022 takes precedence for 2017-2021; SSA 2020 supplies 2015-2016 and the 2019 regional cross-section. Overlapping 2017-2019 differences are preserved in `data/clean/combined/_revisions.csv`. Validation checks run before outputs are written.

## Installation

Requirements:

- R 4.6.2
- Java/OpenJDK (required by `tabulapdf`/`rJava`)
- `renv` packages recorded in `renv.lock`

Restore packages from the repository root:

```bash
R -q -e 'renv::restore()'
```

`.Rprofile` activates the project library automatically for `Rscript` runs from the repository root.

Raw PDFs are **not tracked in git**. Place copies in `data/raw/` with these filenames before extraction:

- `2_SSA2020_final_signed.pdf`
- `%28ons-cleared%29_SSAF%202022%20as%20of%2030082022_ONS-signed.pdf`

## Usage

Run all commands from the repository root:

```bash
# Extract SSA 2020 (default) to data/clean/ssa2020/
Rscript scripts/get-data-from-pdf.R

# Extract SSAF 2022 to data/clean/ssaf2022/
Rscript scripts/get-data-from-pdf.R --source ssaf2022

# Merge both sources into data/clean/combined/
Rscript scripts/merge-clean-data.R

# Plot figures for a source or the merged dataset
Rscript scripts/get-plot-from-data.R
Rscript scripts/get-plot-from-data.R --source ssaf2022
Rscript scripts/get-plot-from-data.R --source combined

# Exploratory Palay/RTL context figures from combined data
Rscript scripts/get-exploratory-plots.R

# Run lightweight smoke checks
Rscript tests/smoke.R
```

Optional trailing table IDs filter a run:

```bash
Rscript scripts/get-data-from-pdf.R --source ssaf2022 2.5
Rscript scripts/merge-clean-data.R 2.1 2.5
Rscript scripts/get-plot-from-data.R --source combined 2.1 2.5
```

Subset extraction and merge runs write to `data/clean/<source>/subsets/<table-ids>/` and leave canonical outputs untouched. Unknown sources or table IDs exit non-zero.

Repository files:

- `scripts/get-data-from-pdf.R` — manifest-driven PDF extraction and validation.
- `scripts/merge-clean-data.R` — merge sources and write revision audit.
- `scripts/get-plot-from-data.R` — figures for Tables 2.1, 2.3, and 2.5.
- `scripts/get-exploratory-plots.R` — seven exploratory Palay/RTL figures.
- `scripts/shared-constants.R` — shared crop definitions, CSV reader, plot helpers, CLI parser.
- `tests/smoke.R` — tracked-output, CLI, and subset smoke checks.

## Demo

Running the full pipeline produces:

- `data/clean/ssa2020/` — per-table CSVs, `_index.csv`, and `ssa2020_all.csv`.
- `data/clean/ssaf2022/` — per-table CSVs, `_index.csv`, and `ssaf2022_all.csv`.
- `data/clean/combined/psa_crops_2015_2021.csv` — merged series (992 values; includes `source` and `data_year`).
- `data/clean/combined/_revisions.csv` — 288 overlapping 2017-2019 cells; 26 changed revisions.
- `data/clean/combined/_index.csv` — years, counts, sources, revision counts.
- `output/figures/<source>/` — `fig_2.1_production_volume.png`, `fig_2.3_value_of_production.png`, and `fig_2.5_palay_ecosystem_semester.png`.
- `output/figures/combined/` — combined figures plus seven `fig_palay_*.png` exploratory figures.

Figure descriptions and alt text are in `output/figures/README.md`. Combined-source figures caption which publication supplies each year range and note that overlapping years use SSAF 2022 revisions.

## Disclaimers

**PSA source publications.** The raw PDFs are publications of the Philippine Statistics Authority. This repository does not redistribute them and does not transfer or waive any PSA rights. PSA reserves its right to reproduce its publications; commercial reproduction or redistribution requires PSA's written permission. Cite the source data, publication title, and PSA as publisher when using PSA data. Derived CSVs and figures do not grant rights beyond PSA's terms; users are responsible for complying with PSA's terms.

Suggested citations:

- Philippine Statistics Authority. *Selected Statistics on Agriculture 2020*. Quezon City: PSA. ISSN 2012-0362.
- Philippine Statistics Authority. *Selected Statistics on Agriculture and Fisheries 2022*. Quezon City: PSA.

When using the combined series, cite both publications and consult `_revisions.csv` for overlapping years.

**License.** No separate license has been added for this repository's scripts or documentation. Contact the repository owner before reusing the code or documentation.

**AI use.** Code, documentation, and derived artifacts were produced or edited with AI coding tools and may contain errors, omissions, or misinterpretations of source tables. Independently verify all extracted values, merges, revisions, figures, and documentation against official PSA publications before research, policy, or publication use. Maintainers are responsible for review and validation. This project is independent and is not affiliated with, sponsored by, or endorsed by the Philippine Statistics Authority.
