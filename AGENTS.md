---
title: rtmb-cookbook
---

A Data Carpentry-style Carpentries Workbench (sandpaper) lesson that teaches RTMB with stock-recruit models for Fraser River sockeye salmon. It is built from the PSC RTMB workshop.

- `episodes/` holds the twelve episodes (`.Rmd`), `learners/` the learner pages and `instructors/` the instructor pages. `README.md` has the full file map and the build commands.
- Learners build three files of their own: `my-recipes.R` (their functions, loaded with `source()`), and the Quarto documents `stellako.qmd` (code typed along with the instructor) and `upper-pitt-river.qmd` (their own analysis, with the report card as text between the code chunks).
- Learners download `episodes/files/quick-start.R`, `cookbook.R`, `explore.R` and `capstone-template.R`. `cookbook.R` must stay identical to the code taught in the episodes. `explore.R` holds the six interactive plotly plots of the optional Explore callouts (Episodes 3, 4, 5, 6, 9 and 10). A hidden chunk in each callout calls `scripts/explore_live.R`, which puts the live plot on the lesson page, so the lesson build needs plotly and htmlwidgets. A reader without JavaScript sees the screenshot `episodes/fig/explore-<name>.png`: make it again when you change a plot.
- Before you commit, run `python3 scripts/lesson_checks.py .`, `Rscript scripts/spell_check.R .` and a local `sandpaper::build_lesson(preview = FALSE)` with `options(sandpaper.use_renv = FALSE)`.

## Pull requests

- Agents may open a pull request here without asking Brett first.
- Agents may merge a pull request here without Brett's review.
