---
title: "Checking a Model with Simulation"
teaching: 25
exercises: 25
---

:::::::::::::::::::::::::::::::::::::::: questions

- Can my model produce data that resemble mine?
- If my model were right, would my recipe recover its parameters?

::::::::::::::::::::::::::::::::::::::::::::::::::

:::::::::::::::::::::::::::::::::::::::: objectives

- Simulate new data sets from a fitted model with `obj$simulate()` and `simulate_stat()`.
- Use a simulated-data check to find a feature of the data that a model cannot reproduce.
- Run a self-test and report, for each parameter, the median estimate against the truth, the coverage of the 95% intervals and the number of refits that pass.

::::::::::::::::::::::::::::::::::::::::::::::::::



## Starting Point

This episode extends step 6 of the [Quick Start](02-quick-start.Rmd): a second way to check a model, by simulation.

:::::::::::::::::::::::::::::::::::::::: prereq

### Run This Only If You Are Starting Here

If you have followed along in `stellako.qmd`, you already have these objects: skip this chunk.
If you are starting here or have restarted R, run this chunk first.
It needs `data/sockeye.csv` and `files/cookbook.R` in your project (see [Setup](../learners/setup.md)).


``` r
library(RTMB)
library(dplyr)
library(ggplot2)
source("files/cookbook.R")        # the finished recipe box (your my-recipes.R works too)
sockeye  <- read.csv("data/sockeye.csv")
my_stock <- filter(sockeye, stock == "Stellako")
dat      <- make_dat(my_stock, S_new = 50)
ricker   <- fit_model(nll_ricker, start_ricker(dat), dat)
walk     <- fit_model(nll_walk, start_walk(dat), dat, random = "log_alpha_year")
c(ricker = all(ricker$checks), walk = all(walk$checks))
```

``` output
ricker   walk 
  TRUE   TRUE 
```

::::::::::::::::::::::::::::::::::::::::::::::::::

## Warm-Up

In a workshop, this episode opens the second day.
First open your project and run the Starting Point chunk above: it loads the packages and the recipe box, which a new R session does not have.
Then warm up by putting the random-walk recipe back together, from the data file to the estimates.

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::: instructor

Open Day 2 by saying what you changed after yesterday's feedback (5 minutes, not counted in this episode's time).
Then ask everyone to open their project and run the Starting Point chunk (2 minutes): a new R session has no packages and no recipe box.
Give learners 5 minutes for the warm-up, alone or in pairs.
The line that does not belong is the missing `random =` mistake from Episode 4.
If many learners keep it, run the second chunk of the solution live: all four checks fail.

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::

:::::::::::::::::::::::::::::::::::::::: challenge

### Challenge 1: Warm-Up: Put the Recipe in Order (5 minutes)

Put these lines in order to fit and check the [random walk](../learners/reference.md#glossary) model from scratch.
One line does not belong: which, and why?
Order the lines on paper or as comments.
If you run lines to test an order, run the first chunk of the solution afterwards, so that `walk` is the right model again.

```r
walk$checks
walk <- fit_model(nll_walk, start_walk(dat), dat, random = "log_alpha_year")
my_stock <- filter(sockeye, stock == "Stellako")
ci_table(walk)
dat <- make_dat(my_stock, S_new = 50)
sockeye <- read.csv("data/sockeye.csv")
walk <- fit_model(nll_walk, start_walk(dat), dat)
```

:::::::::::::::::::::::: solution

The lines build on each other: the data, one stock, the [data list](../learners/reference.md#glossary), the fitted model; then check the fit before you report its estimates.


``` r
sockeye  <- read.csv("data/sockeye.csv")
my_stock <- filter(sockeye, stock == "Stellako")
dat      <- make_dat(my_stock, S_new = 50)
walk     <- fit_model(nll_walk, start_walk(dat), dat, random = "log_alpha_year")
walk$checks
```

``` output
 finished      flat    curved finite_se 
     TRUE      TRUE      TRUE      TRUE 
```

``` r
ci_table(walk)
```

``` output
  parameter    estimate       lower       upper
1     alpha  12.4611018  6.66201662  23.3081163
2      Smax 199.5728969 94.29414281 422.3946472
3     sigma   0.7018232  0.59009397   0.8347075
4   sd_walk   0.1264551  0.06497678   0.2461018
```

The line without `random =` does not belong.
Without it, RTMB estimates the 75 yearly [productivities](../learners/reference.md#glossary) as ordinary [parameters](../learners/reference.md#glossary), one by one, instead of averaging over them, and the fit fails all [four checks](../learners/reference.md#glossary) ([Episode 4](04-fit-and-check.Rmd) and [Episode 6](06-random-effects.Rmd)):


``` r
walk_bug <- fit_model(nll_walk, start_walk(dat), dat)    # random = is missing
walk_bug$checks
```

``` output
 finished      flat    curved finite_se 
    FALSE     FALSE     FALSE     FALSE 
```

:::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::

## Simulating from a Fitted Model

A fitted model is also a recipe for making data.
Give it parameter values, and it can draw a new set of log(R/S) values: one for each [brood year](../learners/reference.md#glossary), with the same spawners, new yearly scatter and, for the random walk, a new path of productivity.
If the model describes the real data well, data simulated from it should resemble the real data.

RTMB draws such a data set with `obj$simulate()`.
It knows which values to replace because `OBS()` marked `logRS` as the observations.
A fitted model from `fit_model()` keeps its RTMB object in `$obj`, and the best values of all its parameters, including the random walk's 75 yearly productivities, in `$obj$env$last.par.best`.


``` r
set.seed(2026)
sim <- walk$obj$simulate(walk$obj$env$last.par.best)
names(sim)
```

``` output
[1] "log_alpha_year" "logRS"         
```

``` r
round(head(sim$logRS), 2)
```

``` output
[1] 1.86 3.74 2.56 1.96 2.83 1.14
```

`set.seed()` makes the simulation repeatable: run the chunk again and you get the same numbers.
This lesson calls `set.seed(2026)` in the same chunk as every simulation, so your numbers match the page.
The result holds a new `logRS`, one value per brood year.
For the random walk it also holds a new productivity path, `log_alpha_year`, because the yearly productivities are a [random effect](../learners/reference.md#glossary): the model says how they vary, so it can draw new ones.

:::::::::::::::::::::::::::::::::::::::: caution

### Always Give simulate() the Best Parameters

Called without an argument, `simulate()` uses whatever parameter values RTMB evaluated last, which are not always the fitted ones.
RTMB evaluates the model at many values while it fits and while it computes standard errors.
Always pass `m$obj$env$last.par.best`, as every recipe in this episode does.

::::::::::::::::::::::::::::::::::::::::::::::::::

To compare simulated data with the real data, simulate one data set from each model and plot it under the real series.


``` r
# Plotting code: you do not need to type this
set.seed(2026)
series <- bind_rows(
  data.frame(series = "Real data", brood_year = my_stock$brood_year, logRS = dat$logRS),
  data.frame(series = "Simulated from the Ricker", brood_year = my_stock$brood_year,
             logRS = ricker$obj$simulate(ricker$obj$env$last.par.best)$logRS),
  data.frame(series = "Simulated from the random walk", brood_year = my_stock$brood_year,
             logRS = walk$obj$simulate(walk$obj$env$last.par.best)$logRS))
ggplot(series, aes(x = brood_year, y = logRS)) +
  geom_line() +
  facet_wrap(~ series, ncol = 1) +
  labs(x = "Brood year", y = "log(recruits per spawner)")
```

<img src="fig/08-simulation-rendered-plot-sim-series-1.png" alt="Three line plots, stacked, of log recruits per spawner against brood year, 1948 to 2021: the real Stellako data at the top, and below it one data set simulated from each model, labelled Simulated from the random walk and Simulated from the Ricker. The real series stays near 2 to 3 until about 1990, falls to about 1 after 2000 and drops to minus 2.2 in 2005. The Ricker simulation moves up and down around 1.5 to 2 throughout, with no long runs. The random-walk simulation wanders for years at a time: about 2.5 until 1990, lower in the 1990s, then climbing to between 3.5 and 4.5 in 2015 to 2018, a different path from the real one." style="display: block; margin: auto;" />

The real series is high before 1990 and low after 2000.
The Ricker simulation moves up and down around one level, with no long runs: the [Ricker model](../learners/reference.md#glossary) draws each year's scatter afresh, with no memory of the year before.
Data simulated from the Ricker can be alike from one year to the next only when the spawner numbers are, because the curve follows the spawners, and Stellako's spawner numbers are not.
The random-walk simulation drifts: it dips in the 1990s and climbs to its highest values after 2010.
Its path is not the real one, because every simulation draws a new productivity path.
What it shares with the real data is the persistence, not the history.

## Recipe: Can the Model Make Data Like Mine?

**Use it when:** you suspect the model misses a feature of the data.

**Ingredients:** a fitted model, and a function that computes the feature from a vector of log(R/S) values (here `lag1()` from the Quick Start).

One simulated data set can differ from the real data by chance.
A [simulated-data check](../learners/reference.md#glossary) simulates many data sets, computes the same feature in each, and asks how often the model produces a value at least as extreme as the real one.
The feature here is the [lag-1 correlation](../learners/reference.md#glossary) of log(R/S): how much each year resembles the year before.
In the Quick Start you computed it for the [residuals](../learners/reference.md#glossary); here it is computed for the data themselves.

:::::::::::::::::::::::::::::::::::::::: challenge

### Challenge 2: Predict Before You Simulate (3 minutes)

The real Stellako log(R/S) has lag-1 correlation 0.40.
Write down your answers before you run the recipe below.

1. Will any of 200 data sets simulated from the fitted Ricker have a lag-1 correlation of 0.40 or more?
2. What share of 200 data sets simulated from the random walk will reach 0.40?
   **(a)** none; **(b)** about 10%; **(c)** about half; **(d)** nearly all.

:::::::::::::::::::::::: solution

The recipe below gives the answers.

1. No. Ricker simulations centre near 0 (95% of them between -0.23 and 0.24), and none of the 200 reach 0.40: the Ricker's yearly scatter has no memory from year to year.
2. **(b).** 12% of the random-walk simulations reach 0.40. They centre near 0.21: the drift in productivity creates persistence, and 0.40 is on the high side of what it produces.
   - **(a)** would mean that the random walk cannot produce persistence either, but its drift does.
   - **(c)** would mean that 0.40 is typical of the random walk; most of its simulations have less persistence than that.
   - **(d)** would mean that the random walk nearly always produces more persistence than the real data.

:::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::


``` r
simulate_stat <- function(m, stat, n_sim = 200) {
  replicate(n_sim, stat(m$obj$simulate(m$obj$env$last.par.best)$logRS))
}
lag1(dat$logRS)
```

``` output
[1] 0.395686
```

``` r
set.seed(2026)
sim_ricker <- simulate_stat(ricker, lag1)
sim_walk   <- simulate_stat(walk, lag1)
c(ricker = mean(sim_ricker >= lag1(dat$logRS)), walk = mean(sim_walk >= lag1(dat$logRS)))
```

``` output
ricker   walk 
  0.00   0.12 
```

`simulate_stat()` simulates `n_sim` data sets from the fitted model `m` (200 unless you ask for another number) and returns the feature `stat` of each one: `replicate(n_sim, ...)` repeats the calculation `n_sim` times and keeps every result.
Give it the function itself, with no brackets and no quotes: `lag1`, not `lag1()` or `"lag1"`.
The real lag-1 correlation is 0.40.
The last line gives, for each model, the share of simulations whose lag-1 correlation is at least that large: 0 for the Ricker and 0.12 for the random walk.
`sim_ricker >= lag1(dat$logRS)` is TRUE for each simulation at least as large as the real value and FALSE otherwise, and `mean()` of TRUE/FALSE values is the share that are TRUE.


``` r
sims <- bind_rows(data.frame(model = "Ricker", lag1 = sim_ricker),
                  data.frame(model = "Random walk", lag1 = sim_walk))
ggplot(sims, aes(x = lag1)) +
  geom_histogram(bins = 30) +
  geom_vline(xintercept = lag1(dat$logRS), linetype = "dashed") +
  facet_wrap(~ model, ncol = 1) +
  labs(x = "Lag-1 correlation of simulated log(R/S)", y = "Number of simulations")
```

<img src="fig/08-simulation-rendered-plot-sim-lag1-1.png" alt="Two histograms of the lag-1 correlation of log recruits per spawner in 200 data sets simulated from each model, with a dashed line at the observed value of 0.40. Random walk (top): values spread from about minus 0.2 to 0.7 and centre near 0.2; about one in eight lie at or beyond the dashed line. Ricker (bottom): values spread from about minus 0.3 to 0.35, centre near 0, and none reach the dashed line." style="display: block; margin: auto;" />

To describe the range each model produces, take the middle 95% of the simulations (0.025 and 0.975 cut off 2.5% at each end) and their [median](../learners/reference.md#glossary):


``` r
rbind(ricker = quantile(sim_ricker, c(0.025, 0.5, 0.975)),
      walk   = quantile(sim_walk, c(0.025, 0.5, 0.975)))
```

``` output
              2.5%         50%     97.5%
ricker -0.22560975 -0.00620368 0.2378050
walk   -0.08578381  0.20753092 0.5148298
```

The middle 95% of the Ricker simulations run from -0.23 to 0.24, so the real 0.40 lies outside what the Ricker produces: it cannot reproduce Stellako's year-to-year persistence.
The random-walk simulations centre near 0.21, and 0.40 is on the high side but inside their middle 95% (-0.09 to 0.51): the random walk can.

:::::::::::::::::::::::::::::::::::::::: callout

### When Does a Model Fail the Check?

If fewer than 2.5% of the simulations (fewer than 5 of 200) are at least as extreme as the real value, the real value lies outside the middle 95% of what the model produces: the model does not reproduce that feature.
Here the Ricker's share, 0, is below 0.025, and the random walk's, 0.12, is not.

::::::::::::::::::::::::::::::::::::::::::::::::::

**Check it worked:** none of the 200 Ricker simulations reach the real value of 0.40, and 12% of the random-walk simulations do. Put up a green sticky note when your two shares print.

:::::::::::::::::::::::::::::::::::::::: challenge

### Challenge 3: Can the Models Make a 2005? (5 minutes)

Brood year 2005 was Stellako's worst year, the extreme point in the residual checks of [Episode 7](07-residuals.Rmd).
Repeat the check with `min`, the worst year, instead of `lag1`, and find the share of simulations whose worst year is at least as low as the real one.
Fill in the blanks.

```r
min(dat$logRS)
set.seed(2026)
c(ricker = mean(simulate_stat(ricker, ___) <= min(dat$logRS)),
  walk   = mean(simulate_stat(___, min) <= ___))
```

:::::::::::::::::::::::: solution


``` r
min(dat$logRS)
```

``` output
[1] -2.176904
```

``` r
set.seed(2026)
c(ricker = mean(simulate_stat(ricker, min) <= min(dat$logRS)),
  walk   = mean(simulate_stat(walk, min) <= min(dat$logRS)))
```

``` output
ricker   walk 
 0.000  0.005 
```

Neither model reproduces a year as bad as 2005: no Ricker simulation and 1 of 200 random-walk simulations have a year that low, and both shares are below 0.025.
The comparison is `<=` here because the question is about low values.
Both models give the yearly scatter a normal distribution, which makes such an extreme year very rare.
A possible next step is a distribution for the yearly scatter that allows more extreme years, said to have heavier tails ([Going Further](../learners/going-further.md)).

:::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::

## Recipe: Can the Recipe Recover Known Values?

**Use it when:** you report a parameter and want to know whether the data can pin it down.

**Ingredients:** a fitted model from `fit_model()` (it carries its own recipe: the model function, the [starting values](../learners/reference.md#glossary), the data and `random`).

The simulated-data check asks whether the model can make data like yours.
A [self-test](../learners/reference.md#glossary) asks a different question: if the model were exactly right, would your fitting recipe find its parameters again?
You know the right answers, because you choose them: they are the fitted values you simulate from, called the truth below.
The self-test simulates a data set, refits the same model to it with the same recipe, stores the estimates, and repeats.

You do not need to type `self_test()`: the Starting Point loaded it from [the finished recipe box (cookbook.R)](files/cookbook.R).
Read it:


``` r
self_test <- function(m, n_sim = 50) {
  out <- NULL
  for (i in 1:n_sim) {
    dat_sim <- m$dat
    dat_sim$logRS <- m$obj$simulate(m$obj$env$last.par.best)$logRS  # new data from the fitted model
    m_sim <- fit_model(m$nll, m$par, dat_sim, m$random)             # same recipe, refitted
    est <- summary(m_sim$sdr, "fixed")
    out <- rbind(out, data.frame(sim = i, parameter = rownames(est), truth = m$opt$par,
                                 estimate = est[, "Estimate"], se = est[, "Std. Error"],
                                 fit_ok = all(m_sim$checks), row.names = NULL))
  }
  out
}
```

Each pass of the loop copies the data list, replaces `logRS` with simulated values, and refits with the model's own recipe (`m$nll`, `m$par`, `m$random`).
It then adds one row per [fixed parameter](../learners/reference.md#glossary) to `out`, which starts empty: the truth, the estimate, its [standard error](../learners/reference.md#glossary), and whether all four checks passed.
The truth is `m$opt$par`, the fitted values of the fixed parameters only.
Run it on the random walk and summarise the 50 refits for each parameter:


``` r
set.seed(2026)
st_walk <- self_test(walk, n_sim = 50)
st_walk %>%
  group_by(parameter) %>%
  summarise(truth = first(truth), median_estimate = median(estimate),
            coverage = mean(abs(estimate - truth) < 1.96 * se, na.rm = TRUE),
            fits_ok = sum(fit_ok))
```

``` output
# A tibble: 4 × 5
  parameter    truth median_estimate coverage fits_ok
  <chr>        <dbl>           <dbl>    <dbl>   <int>
1 log_Smax     5.30            5.46      0.96      50
2 log_alpha    2.52            2.50      0.78      50
3 log_sd_walk -2.07           -2.39      1         50
4 log_sigma   -0.354          -0.362     0.9       50
```

The table has one row per parameter, on the [log scale](../learners/reference.md#glossary):

- `truth` is the value the data were simulated from; `first()` takes it from the first row, because every row of a parameter has the same truth;
- `median_estimate` is the middle of the 50 estimates;
- `coverage`, the [coverage](../learners/reference.md#glossary) of the 95% [confidence intervals](../learners/reference.md#glossary), is the share of them (estimate ± 1.96 standard errors) that caught the true value, and near 0.95 is good: `abs(estimate - truth) < 1.96 * se` is TRUE when an interval caught the truth, and `na.rm = TRUE` skips any refit without a standard error;
- `fits_ok` is the number of refits that passed all four checks.

All 50 refits pass.
The medians of `log_alpha` (2.50 against 2.52) and `log_sigma` (-0.362 against -0.354) are close to the truth.
The median of `log_Smax` is 5.46 against 5.30, but its estimates spread so widely (next plot) that 50 refits cannot tell a difference this size from chance.
Coverage is 0.96 for `log_Smax` and 0.90 for `log_sigma`, close to 0.95.
The 0.78 for `log_alpha` means that some of its intervals are too narrow; the next section shows which ones.
The row for `log_sd_walk` needs more attention, also in the next section.

:::::::::::::::::::::::::::::::::::::::: callout

### How Many Simulations?

For `self_test()`, 30 to 50 refits are enough in class; use 200 or more for a report (200 refits of the Stellako random walk take about 8 seconds).
`simulate_stat()` is fast, so keep its default of 200.
With 30 or 50 refits, coverages, medians and counts can change a lot when you change the seed.
As a guide, with 50 refits any coverage from 0.88 to 1 is consistent with 95% intervals (with 30 refits, 0.87 to 1): 0.90 for `log_sigma` is fine, and 0.78 for `log_alpha` is too low.

::::::::::::::::::::::::::::::::::::::::::::::::::

Plot the 50 estimates of each parameter on the natural scale, with the truth as a dashed line:


``` r
# Plotting code: you do not need to type this
st_walk %>%
  mutate(estimate = exp(estimate), truth = exp(truth),
         parameter = sub("^log_", "", parameter)) %>%
  ggplot(aes(x = estimate)) +
  geom_histogram(bins = 20) +
  geom_vline(aes(xintercept = truth), linetype = "dashed") +
  facet_wrap(~ parameter, scales = "free") +
  scale_x_log10() +
  labs(x = "Estimate (logarithmic axis)", y = "Number of simulations")
```

<img src="fig/08-simulation-rendered-plot-self-test-1.png" alt="Four histograms, on logarithmic axes, of estimates from 50 data sets simulated from the Stellako random-walk model, one panel per parameter, each with a dashed line at the true value. Alpha (true 12.5) and sigma (true 0.70) centre on their true values, although the alpha estimates range from about 5 to 26. S_max (true 200 thousand) has most estimates between about 110 and 440 thousand, with a long right tail of a few estimates near 600, 1100 and 7700. The sd_walk estimates form two groups: 39 between about 0.04 and 0.21, around the true value of 0.13, and 11 at about 0.000002, which is zero in practice." style="display: block; margin: auto;" />

Alpha and [sigma](../learners/reference.md#glossary) centre on the truth, although alpha's estimates still range from about 5 to 26 recruits per spawner.
[S_max](../learners/reference.md#glossary) is the hardest to pin down: most estimates lie between about 100 and 450 thousand spawners, but a few data sets gave values many times the truth.
The sd_walk estimates split into two groups.

**Check it worked:** `fits_ok` is 50 in every row, and the medians of `log_alpha`, `log_Smax` and `log_sigma` are within 0.2 of the truth. Put up a green sticky note when your self-test table prints.

:::::::::::::::::::::::::::::::::::::::: caution

### Common Problems: Simulation Checks

Table: Common problems with `simulate_stat()` and `self_test()`.

| What you see | Likely cause | Fix |
|---|---|---|
| `argument "r" is missing, with no default`, `could not find function "stat"`, or shares near 1 for every model | the feature was given with brackets, `lag1()`, or in quotes, `"lag1"` | give the function itself: `simulate_stat(walk, lag1)` |
| `could not find function "self_test"` | the recipe box is not loaded in this R session | run `source("files/cookbook.R")` |
| `fits_ok` is smaller than the number of refits, and R may warn "NaNs produced" | some refits stopped at a boundary, for example sd_walk at zero with S_max running off to a huge value | report how many failed, and add `filter(fit_ok) %>%` before `group_by(parameter)` to summarise the refits that passed; many failures mean the data cannot pin the model down |

::::::::::::::::::::::::::::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::: instructor

The 50-refit self-test takes about 2 seconds.
Learners do not type `self_test()`: walk through it line by line while they read it on the page (about 2 minutes), then have them run the summary.
Anyone who ran the Starting Point with their own `my-recipes.R` instead of `files/cookbook.R` runs `source("files/cookbook.R")` now, because Challenge 5 uses `self_test()`.
Ask for sticky notes when the self-test table prints.

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::

:::::::::::::::::::::::::::::::::::::::: challenge

### Challenge 4: What Does a Coverage of 1.00 Mean? (3 minutes)

In the Stellako self-test, the coverage of `log_sd_walk` is 1.00: all 50 intervals caught the true value.
Which reading is best?

- **(a)** sd_walk is estimated very precisely.
- **(b)** Some of the intervals are so wide that they would catch any value, so this coverage says little about how good the intervals are.
- **(c)** The self-test failed, because coverage should be 0.95.
- **(d)** Higher coverage is always better, so these are the best intervals in the table.

:::::::::::::::::::::::: hint

Look at the sd_walk panel of the plot, and remember Harrison's interval for sd_walk in [Episode 6](06-random-effects.Rmd).

:::::::::::::::::::::::::

:::::::::::::::::::::::: solution

**(b).** The 11 estimates near zero come with intervals from 0 to `Inf`, like Harrison's in Episode 6: they catch the true value, whatever it is.

- **(a)**: coverage is not precision. A wider interval catches the truth more often, and 11 of the 50 estimates are far from the truth of 0.13.
- **(b)** is right. The next section counts these estimates.
- **(c)**: all 50 refits pass the checks, and with 50 refits any coverage from 0.88 to 1 is consistent with 0.95. The problem is not the number but what lies behind it.
- **(d)**: an interval from 0 to `Inf` always catches the truth and tells you nothing about the parameter.

:::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::: instructor

Challenge 4 targets the belief that a higher coverage means better or more precise intervals.
If most learners choose (a) or (d), point to the sd_walk panel: 11 estimates sit near zero, far from the truth of 0.13, yet every interval caught it.
If many choose (c), say that coverage from 50 refits varies by chance, and that 1.00 is a problem here because of how it arises.
If answers are spread out, go back to Harrison's interval from 0 to `Inf` in Episode 6.
The vote and the discussion take about 3 minutes.

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::

## What the Self-Test Says about sd_walk

The histogram of [sd_walk](../learners/reference.md#glossary), the size of the yearly steps, has two groups.
Count the estimates that collapsed to zero, here below 0.01:


``` r
st_walk %>%
  filter(parameter == "log_sd_walk") %>%
  summarise(near_zero = sum(exp(estimate) < 0.01))
```

``` output
  near_zero
1        11
```

Data simulated with drift (sd_walk 0.13) gave an estimate near zero in 11 of 50 cases.
The drift was there, but in those data sets it could not be told apart from the yearly scatter, so the fit chose no drift at all, as it did for Harrison in [Episode 6](06-random-effects.Rmd).
These 11 collapses pull the median of `log_sd_walk` (-2.39) well below the truth (-2.07); the other 39 estimates are also a little low, as estimates of a standard deviation often are.
Their intervals run from 0 to `Inf`, so the coverage of 1.00 for `log_sd_walk` is misleading (Challenge 4).
For a standard deviation, count the collapses instead.

The collapses also explain most of alpha's low coverage.
Compare the coverage of `log_alpha` in the refits where sd_walk collapsed with the coverage in the others:


``` r
# You do not need to type this
st_walk %>%
  group_by(sim) %>%
  mutate(collapsed = any(parameter == "log_sd_walk" & exp(estimate) < 0.01)) %>%
  filter(parameter == "log_alpha") %>%
  group_by(collapsed) %>%
  summarise(n = n(), coverage = mean(abs(estimate - truth) < 1.96 * se))
```

``` output
# A tibble: 2 × 3
  collapsed     n coverage
  <lgl>     <int>    <dbl>
1 FALSE        39    0.872
2 TRUE         11    0.455
```

`group_by(sim)` marks every row of a refit whose sd_walk collapsed, and the summary compares the two groups.
Alpha's intervals caught the truth in 0.872 of the 39 refits where sd_walk did not collapse, but in only 0.455 (5 of 11) of those where it did.
In the random walk, alpha is productivity in the first brood year ([Episode 6](06-random-effects.Rmd)).
When sd_walk collapses, the fit becomes a Ricker model: alpha becomes the average productivity over all years, and its interval assumes that productivity never changed.
So when sd_walk collapses for your stock, as it did for Harrison, alpha's interval is too narrow if there was drift too small to detect.

:::::::::::::::::::::::::::::::::::::::: challenge

### Challenge 5: Your Turn: Upper Pitt River, Row 6 (10 minutes)

Run the simulated-data check (lag-1) for both Upper Pitt River models and a self-test of the random walk with `n_sim = 30`.
Add the code to `upper-pitt-river.qmd` in a new chunk and write row 6 of your report card under it:

- for each model, the share of simulations with a lag-1 correlation at least as large as the data's;
- for the self-test, the median estimates against the truth, the number of refits that pass, and the number of sd_walk estimates that collapse to zero.

:::::::::::::::::::::::: hint

If `walk_pitt` is not in your workspace (for example, in a new R session), run all the chunks of `upper-pitt-river.qmd`: they make `pitt`, `dat_pitt`, `ricker_pitt` and `walk_pitt`.
Then use `simulate_stat()` and `self_test()` as in this episode: call `set.seed(2026)` once before the two `simulate_stat()` calls, and again before `self_test()`.

:::::::::::::::::::::::::

:::::::::::::::::::::::: solution


``` r
pitt        <- filter(sockeye, stock == "Upper Pitt River")
dat_pitt    <- make_dat(pitt, S_new = mean(tail(pitt$spawners, 4)))
ricker_pitt <- fit_model(nll_ricker, start_ricker(dat_pitt), dat_pitt)
walk_pitt   <- fit_model(nll_walk, start_walk(dat_pitt), dat_pitt, random = "log_alpha_year")
lag1(dat_pitt$logRS)
```

``` output
[1] 0.5832392
```

``` r
set.seed(2026)
c(ricker = mean(simulate_stat(ricker_pitt, lag1) >= lag1(dat_pitt$logRS)),
  walk   = mean(simulate_stat(walk_pitt, lag1) >= lag1(dat_pitt$logRS)))
```

``` output
ricker   walk 
 0.000  0.625 
```

The real lag-1 correlation is 0.58.
No Ricker simulation reaches it (0 is below 0.025); 62.5% of the random-walk simulations do.


``` r
set.seed(2026)
st_pitt <- self_test(walk_pitt, n_sim = 30)
st_pitt %>%
  group_by(parameter) %>%
  summarise(truth = first(truth), median_estimate = median(estimate),
            coverage = mean(abs(estimate - truth) < 1.96 * se, na.rm = TRUE),
            fits_ok = sum(fit_ok))
```

``` output
# A tibble: 4 × 5
  parameter    truth median_estimate coverage fits_ok
  <chr>        <dbl>           <dbl>    <dbl>   <int>
1 log_Smax     3.22            3.21     0.933      30
2 log_alpha    2.35            2.31     0.867      30
3 log_sd_walk -1.12           -1.23     0.933      30
4 log_sigma   -0.475          -0.439    1          30
```

``` r
st_pitt %>%
  filter(parameter == "log_sd_walk") %>%
  summarise(near_zero = sum(exp(estimate) < 0.01))
```

``` output
  near_zero
1         0
```

All 30 refits pass, every median is close to its true value, and no sd_walk estimate collapses to zero.

Row 6: "The Ricker never reproduces the data's year-to-year persistence (0 of 200 simulations reach the real lag-1 correlation of 0.58); the random walk does in 62.5% of simulations.
In a self-test of the random walk, all 30 refits pass and every parameter is recovered: the medians are close to the true values, and no sd_walk estimate collapses to zero.
The yearly steps here are large (sd_walk 0.33), so 74 years are enough to detect them."

In `upper-pitt-river.qmd`, add the lines from `lag1(dat_pitt$logRS)` on in a new chunk (the four fitting lines are already there), then the row line.

:::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::

:::::::::::::::::::::::::::::::::::::::: challenge

### Challenge 6: What Does a Zero Tell You? (2 minutes)

In the Stellako self-test, 11 of 50 data sets simulated with drift gave sd_walk near zero.
In [Episode 6](06-random-effects.Rmd), Harrison's random walk passed all four checks with sd_walk 0.000005.
Challenge 4 there offered two readings: (b) "the data show no detectable drift", and (c) "Harrison's productivity has been exactly constant since 1948".
Which would you choose now, and why?
Discuss in pairs.

:::::::::::::::::::::::: solution

- A zero estimate is weak evidence of no drift.
- With about 75 years, drift of Stellako's size is missed about one time in five (11 of 50).
- Harrison's yearly scatter is about twice Stellako's (sigma 1.35 in `ci_table(walk_h)`, against 0.70), so drift of that size would be missed even more often there.
- So choose (b), "no detectable drift", not "no drift". Option (c), "exactly constant", is too strong.
- Larger drift is easier to detect: in the Upper Pitt River self-test (sd_walk 0.33), no estimate collapsed.

:::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::: instructor

Challenge 6 revisits Episode 6, Challenge 4: ask who would now change their answer.
Anyone who chose (c) there should now be able to say why it is too strong.
If many learners think a zero estimate means the fit failed, go back to Harrison's four TRUE checks and the AIC difference of 2.

::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::

:::::::::::::::::::::::::::::::::::::::: callout

### Add to Your Recipe Box

Copy these functions into your `my-recipes.R`: `simulate_stat()` and `self_test()` (copy it from `cookbook.R`).
The finished box is [cookbook.R](files/cookbook.R).

::::::::::::::::::::::::::::::::::::::::::::::::::

:::::::::::::::::::::::::::::::::::::::: callout

### In Your Field

Simulating from a fitted model is how you check any model you wrote yourself: if the recipe cannot recover the values it simulated from, it cannot be trusted on real data either.
Choose a feature that matters in your field, such as the largest monthly count or the number of zero counts, and check how often data simulated from your model reach the value in your data.

::::::::::::::::::::::::::::::::::::::::::::::::::

:::::::::::::::::::::::::::::::::::::::: keypoints

- `m$obj$simulate(m$obj$env$last.par.best)` draws a new data set, and new random effects, from the fitted model.
- A simulated-data check asks whether the model can reproduce a feature of the real data: the Ricker cannot reproduce Stellako's year-to-year persistence; the random walk can.
- A self-test refits the model to data simulated from it, and shows which parameters the data can pin down. A standard deviation estimated at zero is weak evidence of no variation.

::::::::::::::::::::::::::::::::::::::::::::::::::
