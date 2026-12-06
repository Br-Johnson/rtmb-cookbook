## explore.R: interactive plots for the RTMB Cookbook. They need the plotly package.
## Use it after cookbook.R:  source("files/cookbook.R"); source("files/explore.R")
## Each function returns a plot with sliders. In RStudio the plot appears under the code
## chunk; in a rendered Quarto document the sliders still work.

## ---- Score any guess: Ricker curve, sliders, live negative log-likelihood   [Likelihoods]
explore_ricker <- function(dat) {
  if (!requireNamespace("plotly", quietly = TRUE)) stop('Run install.packages("plotly") first.')
  start  <- start_ricker(dat)                                  # the sliders begin here
  grids  <- list(log_alpha = seq(0, 4, by = 0.05),
                 Smax      = slider_values(min(dat$S) / 2, max(dat$S) * 20),
                 sigma     = seq(0.1, 2, by = 0.05))
  first  <- c(log_alpha = start$log_alpha, Smax = exp(start$log_Smax), sigma = exp(start$log_sigma))
  first  <- sapply(names(grids), function(n) grids[[n]][which.min(abs(grids[[n]] - first[[n]]))])
  S_grid <- seq(0, max(dat$S) * 1.05, length.out = 200)
  curve  <- S_grid * exp(first[["log_alpha"]] - S_grid / first[["Smax"]])
  band   <- exp(1.96 * first[["sigma"]])                       # 95% of years, as a factor
  prefix <- c(log_alpha = "log_alpha: ", Smax = "S_max (thousands): ", sigma = "sigma: ")
  sliders <- lapply(seq_along(grids), function(i) {
    n <- names(grids)[i]
    list(name = n, active = which(grids[[n]] == first[[n]]) - 1, x = 0, len = 1, y = 0,
         yanchor = "top", pad = list(t = 45 + 75 * (i - 1)), minorticklen = 0,
         currentvalue = list(prefix = prefix[[n]]),
         steps = lapply(grids[[n]], function(v) list(label = format(v), value = format(v), method = "skip")))
  })
  p <- plotly::plot_ly()
  p <- explore_band(p, S_grid, curve / band, curve * band, "95% of years expected here")
  p <- plotly::add_lines(p, x = S_grid, y = curve, line = list(color = "black", width = 2),
                         hoverinfo = "skip", name = "Ricker curve")
  p <- plotly::add_markers(p, x = dat$S, y = dat$S * exp(dat$logRS), name = "Data",
                           marker = list(color = "#666666", size = 7))
  p <- plotly::layout(p, sliders = sliders, margin = list(t = 80), title = list(text = " ", y = 0.97, yanchor = "top"),
                      xaxis  = list(title = "Spawners (thousands)", range = range(S_grid)),
                      yaxis  = list(title = "Recruits (thousands)",
                                    range = c(0, max(dat$S * exp(dat$logRS)) * 1.1)),
                      legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"))
  p <- explore_size(p, 700)
  htmlwidgets::onRender(p, "
    function(el, x, d) {
      var now = d.first;
      function draw() {
        var lo = [], hi = [], mid = [], nll = 0, i, r, z;
        for (i = 0; i < d.S_grid.length; i++) {
          r = d.S_grid[i] * Math.exp(now.log_alpha - d.S_grid[i] / now.Smax);
          mid.push(r); lo.push(r * Math.exp(-1.96 * now.sigma)); hi.push(r * Math.exp(1.96 * now.sigma));
        }
        for (i = 0; i < d.S.length; i++) {            // the same sum as nll_ricker()
          z = (d.logRS[i] - (now.log_alpha - d.S[i] / now.Smax)) / now.sigma;
          nll += 0.5 * z * z + Math.log(now.sigma) + 0.5 * Math.log(2 * Math.PI);
        }
        Plotly.restyle(el, {y: [lo, hi, mid]}, [0, 1, 2]);
        Plotly.relayout(el, {'title.text': 'Negative log-likelihood: <b>' + nll.toFixed(2) + '</b>'});
      }
      el.on('plotly_sliderchange', function(e) { now[e.slider.name] = Number(e.step.value); draw(); });
      draw();
    }", data = list(first = as.list(first), S_grid = S_grid, S = dat$S, logRS = dat$logRS))
}

## ---- Hold sd_walk at a value and see the path of productivity            [Random effects]
## m is a fitted random-walk model; first_year is the first brood year in the data.
explore_walk <- function(m, first_year = 1, sd_walk = c(0.001, 0.01, 0.02, 0.05, 0.1, 0.2, 0.3, 0.5, 1)) {
  if (!requireNamespace("plotly", quietly = TRUE)) stop('Run install.packages("plotly") first.')
  best <- exp(m$opt$par[["log_sd_walk"]])                      # the estimate
  sds  <- sort(c(sd_walk[abs(log(sd_walk / best)) > 0.2], best))
  year <- first_year + seq_along(m$par$log_alpha_year) - 1
  fits <- lapply(sds, function(s) {                            # one fit for each slider position
    par <- m$par
    par$log_sd_walk <- log(s)
    obj <- MakeADFun(function(p) m$nll(p, m$dat), par, random = m$random, silent = TRUE,
                     map = list(log_sd_walk = factor(NA)))     # held, not estimated
    opt <- nlminb(obj$par, obj$fn, obj$gr, control = list(eval.max = 10000, iter.max = 10000))
    est <- summary(sdreport(obj), "random")
    list(nll   = opt$objective,
         path  = exp(est[, "Estimate"]),
         lower = exp(est[, "Estimate"] - 1.96 * est[, "Std. Error"]),
         upper = exp(est[, "Estimate"] + 1.96 * est[, "Std. Error"]),
         alone = exp(m$dat$logRS + m$dat$S / exp(opt$par[["log_Smax"]])))  # each year by itself
  })
  title <- function(i) paste0("sd_walk held at ", signif(sds[i], 2), ": negative log-likelihood <b>",
                              format(round(fits[[i]]$nll, 2), nsmall = 2), "</b>",
                              if (sds[i] == best) " (the lowest)")
  steps <- lapply(seq_along(sds), function(i) {
    f <- fits[[i]]
    list(label = format(signif(sds[i], 2)), method = "update",
         args = list(list(y = list(f$lower, f$upper, f$path, f$alone)), list(title.text = title(i))))
  })
  i0 <- which(sds == best)
  f  <- fits[[i0]]
  everything <- unlist(lapply(fits, function(f) c(f$path, f$alone)))
  p <- plotly::plot_ly()
  p <- explore_band(p, year, f$lower, f$upper, "95% band")
  p <- plotly::add_lines(p, x = year, y = f$path, line = list(color = "black", width = 2),
                         name = "Estimated productivity")
  p <- plotly::add_markers(p, x = year[m$dat$year], y = f$alone, name = "Each brood year by itself",
                           marker = list(color = "#666666", size = 6))
  p <- plotly::layout(p, margin = list(t = 80), title = list(text = title(i0), y = 0.97, yanchor = "top"),
                      sliders = list(list(active = i0 - 1, steps = steps, x = 0, len = 1, y = 0,
                                          yanchor = "top", pad = list(t = 45),
                                          currentvalue = list(prefix = "sd_walk: "))),
                      xaxis  = list(title = "Brood year"),
                      yaxis  = list(title = "Productivity (recruits per spawner)", type = "log",
                                    tickvals = c(0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100, 200),
                                    range = log10(range(everything) * c(0.8, 1.25))),
                      legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"))
  explore_size(p, 540)
}

## ---- Pieces the plots share ----------------------------------------------------------------
## A grey band between two lines
explore_band <- function(p, x, lower, upper, name) {
  p <- plotly::add_lines(p, x = x, y = lower, line = list(width = 0), hoverinfo = "skip", showlegend = FALSE)
  plotly::add_lines(p, x = x, y = upper, line = list(width = 0), fill = "tonexty",
                    fillcolor = "rgba(0,0,0,0.12)", hoverinfo = "skip", name = name)
}
## A fixed height (so the sliders fit) and no toolbar. Under a code chunk, RStudio gives a plot
## a frame of one shape; knitr$figure = FALSE makes RStudio fit the frame to the plot instead.
explore_size <- function(p, height) {
  p$height <- height
  p$sizingPolicy$knitr$figure <- FALSE
  plotly::config(p, displayModeBar = FALSE)
}
## Round numbers for a slider, with equal steps on the log scale
slider_values <- function(from, to) {
  v <- outer(c(1, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.8, 2, 2.2, 2.5, 2.8, 3, 3.5, 4, 4.5, 5, 5.5, 6, 7, 8, 9),
             10^(floor(log10(from)):ceiling(log10(to))))
  sort(v[v >= from & v <= to])
}
