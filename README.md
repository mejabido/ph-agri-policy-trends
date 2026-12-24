# Philippine Agricultural Policy Trends

Tools and tidy data for extracting, merging, and plotting Philippine crop statistics from Philippine Statistics Authority (PSA) publications.

The pipeline currently covers Tables 2.1-2.5 from two PSA publications:

- **Selected Statistics on Agriculture 2020** (SSA 2020): 2015-2019, including Table 2.4a.
- **Selected Statistics on Agriculture and Fisheries 2022** (SSAF 2022): 2017-2021.

Extracted values are kept in separate per-publication datasets and can be merged into a 2015-2021 series; overlapping-year differences between vintages are recorded in `data/clean/combined/_revisions.csv`.

## Data sources and coverage

| Source ID | Publication | Raw PDF location | Years | Tables |
| --- | --- | --- | --- | --- |
| `ssa2020` | PSA, *Selected Statistics on Agriculture 2020* (ISSN 2012-0362) | `data/raw/2_SSA2020_final_signed.pdf` | 2015-2019 | 2.1, 2.2, 2.3, 2.4, 2.4a, 2.5 |
| `ssaf2022` | PSA, *Selected Statistics on Agriculture and Fisheries 2022* | `data/raw/%28ons-cleared%29_SSAF%202022%20as%20of%2030082022_ONS-signed.pdf` | 2017-2021 | 2.1, 2.2, 2.3, 2.4, 2.5 |
| `combined` | Merged series built from the two sources above | — | 2015-2021 (plus regional snapshots) | 2.1, 2.2, 2.3, 2.4, 2.4a, 2.5 |

The raw PDFs are **not tracked in this repository** (`data/raw/` is ignored by git). Place copies with the filenames above in `data/raw/` before running extraction.

## Repository layout

- `scripts/get-data-from-pdf.R` — extract Tables 2.1-2.5 from the PDFs into tidy CSVs with known-value, cross-table, and percentage-sum validation.
- `scripts/merge-clean-data.R` — merge both clean sources into `data/clean/combined/` and write the revision audit.
- `scripts/get-plot-from-data.R` — generate PNG figures for Tables 2.1, 2.3, and 2.5 from `ssa2020`, `ssaf2022`, or `combined`.
- `scripts/get-exploratory-plots.R` — generate exploratory Palay figures for Rice Tariffication Law (RTL) context from the combined dataset; descriptive only, no causal test.
- `scripts/shared-constants.R` — shared crop/Palay definitions, tidy CSV reader, plot theme/formatter, and CLI parser used by extraction, merge, and plotting.
- `tests/smoke.R` — lightweight checks for tracked CSV counts, revisions, CLI errors, and subset behavior.
- `data/clean/<source>/` — generated tidy CSVs, per-table indexes, and stacked `<source>_all.csv` files.
- `output/figures/<source>/` — generated figures by source; descriptions are in `output/figures/README.md`.
- `AGENTS.md` — local development notes (gitignored; not part of the published repository).

## Setup

This is an R project managed with `renv`. The `.Rprofile` activates the project library automatically when running `Rscript` from the repository root.

- R 4.6.2 (recorded in `renv.lock`).
- Java/OpenJDK is required by `tabulapdf`/`rJava`.
- Restore packages with `renv::restore()` if needed.

## Usage

Run commands from the repository root:

```bash
# Extract SSA 2020 (default): data/clean/ssa2020/
Rscript scripts/get-data-from-pdf.R

# Extract SSAF 2022: data/clean/ssaf2022/
Rscript scripts/get-data-from-pdf.R --source ssaf2022

# Merge both sources: data/clean/combined/
Rscript scripts/merge-clean-data.R

# Plot figures for a source or the merged dataset
Rscript scripts/get-plot-from-data.R
Rscript scripts/get-plot-from-data.R --source ssaf2022
Rscript scripts/get-plot-from-data.R --source combined

# Exploratory Palay/RTL context figures from combined data
Rscript scripts/get-exploratory-plots.R
```

Optional trailing table IDs filter a run, for example:

```bash
Rscript scripts/get-data-from-pdf.R --source ssaf2022 2.5
Rscript scripts/merge-clean-data.R 2.1 2.5
Rscript scripts/get-plot-from-data.R --source combined 2.1 2.5
```

Subset extraction and merge runs write to `data/clean/<source>/subsets/<table-ids>/` and do not overwrite the canonical output files. Unknown sources or table IDs exit with a non-zero status.

Run the lightweight smoke checks with:

```bash
Rscript tests/smoke.R
```

## Data model and merge policy

Clean source CSVs use a tidy long schema: `table_id`, `row_group`, `item`, `column`, `value`, `value_raw`, `flag`, `unit`, and `source_page`. Source-specific `_index.csv` files describe each table with source metadata (`section`, `source_pages`, `parse_mode`, `columns`, and `output_file`). The combined `_index.csv` uses a separate summary schema with `data_years`, `sources_used`, and `n_revisions` instead of those source-only fields.

The combined dataset (`data/clean/combined/psa_crops_2015_2021.csv`) adds `source` and `data_year` and follows these rules:

- **SSAF 2022 takes precedence for 2017-2021**; SSA 2020 supplies 2015-2016 and the 2019 regional cross-sections.
- **Overlapping values are preserved in `_revisions.csv`**: all 288 overlapping 2017-2019 cells are recorded, including the 26 values revised by PSA.
- **Both Table 2.4 regional snapshots are kept**: 2019 from SSA 2020 (4 crops) and 2021 from SSAF 2022 (8 crops), distinguished by `data_year`.
- **Table 2.4a is 2019-only** because SSAF 2022 does not publish it.
- **`Total` rows are excluded from merged Tables 2.1-2.3** because SSAF 2022 does not publish them; Table 2.5 keeps `Total`.
- **Units match the SSA 2020 canonical labels** across sources.

The scripts validate extracted and merged outputs against known values, cross-table totals, regional percentage sums, expected row counts, units, source precedence, and revision counts before writing.

## Figures

`scripts/get-plot-from-data.R` writes PNG figures to `output/figures/<source>/` for Tables 2.1, 2.3, and 2.5. Figures use black marks with distinct shapes and line types rather than colour, and Palay is highlighted with a heavier line and larger marker. Figures built from the merged dataset include a caption stating which publication supplies each year range. Figure descriptions for accessible use are listed in `output/figures/README.md`.

`scripts/get-exploratory-plots.R` writes seven additional Palay/RTL context figures to `output/figures/combined/` using the merged 2015-2021 data. These are descriptive only: seven annual points cannot support a causal break test. Each figure labels 2019 as a partial implementation year (RTL took effect March 2019), notes COVID-19 and weather confounds in 2020-2021, and states that overlapping years use SSAF 2022 revisions.

## Copyright and attribution: PSA source publications

The raw PDFs in `data/raw/` are publications of the **Philippine Statistics Authority (PSA)**. This repository does not redistribute those PDFs, and nothing in this repository transfers or waives any rights held by PSA. All rights in the source publications remain with PSA.

The PSA terms-of-use notice in the source publications states, in substance:

- The PSA reserves its exclusive right to reproduce its publications in whatever form.
- No part of a publication may be reproduced, recopied, lent, or repackaged for other parties for commercial purposes without written permission from the PSA.
- Any part of a publication may only be reproduced for internal use of the recipient/customer company.
- If data from a publication are included in a report or article, the source of the data, the title of the publication, and the PSA as publisher should be cited.
- Information derived from the manipulation of data in a publication is no longer the responsibility of the PSA.

The extracted CSVs and figures in this repository are derived from PSA data and are provided for analysis and reference. They do not grant any rights beyond PSA's terms. Users are responsible for complying with PSA's terms, including obtaining written permission for any commercial reproduction or redistribution.

Suggested citations:

- Philippine Statistics Authority. *Selected Statistics on Agriculture 2020*. Quezon City: PSA. ISSN 2012-0362.
- Philippine Statistics Authority. *Selected Statistics on Agriculture and Fisheries 2022*. Quezon City: PSA.

When using the combined series, cite both publications and consult `_revisions.csv` when discussing overlapping years.

No separate license has been added for this repository's scripts or documentation. Contact the repository owner before reusing the code or documentation.

## AI use disclaimer

This repository's code, documentation, and derived artifacts were produced or edited with the assistance of AI coding tools. AI-assisted outputs can contain errors, omissions, or misinterpretations of source tables.

- All extracted values, merges, revisions, figures, and documentation should be independently verified against the official PSA publications before being used in research, policy, or publication.
- AI tools are not authors, maintainers, or guarantors of this repository; the repository maintainers are responsible for reviewing and validating all content.
- This project is independent and is not affiliated with, sponsored by, or endorsed by the Philippine Statistics Authority.
