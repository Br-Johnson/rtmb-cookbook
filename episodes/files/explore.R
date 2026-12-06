## explore.R: interactive plots for the RTMB Cookbook. They need the plotly package.
## Use it after cookbook.R:  source("files/cookbook.R"); source("files/explore.R")
## Each function returns a plot with sliders. In RStudio the plot appears under the code
## chunk; in a rendered Quarto document the sliders still work.
##   explore_ricker(dat)             move the curve yourself                  [Likelihoods]
##   explore_valley(dat)             watch nlminb() walk downhill             [Fit and check]
##   explore_bands(ricker)           both bands at any level                  [Uncertainty]
##   explore_walk(walk, first_year)  hold sd_walk at other values             [Random effects]
##   explore_aic(dat)                why AIC has a penalty                    [Comparing models]
##   explore_shrink(stocks, shrink)  hold sd_stock at other values            [Many stocks]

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

## ---- Watch nlminb() walk down the valley, one step for each slider position   [Fit and check]
## The map shows the two curve parameters; at each spot it uses the sigma that fits best there.
explore_valley <- function(dat, start = start_ricker(dat)) {
  if (!requireNamespace("plotly", quietly = TRUE)) stop('Run install.packages("plotly") first.')
  obj  <- MakeADFun(function(p) nll_ricker(p, dat), start, silent = TRUE)
  path <- list(c(obj$par, nll = obj$fn(obj$par)))              # step 0: the starting values
  repeat {                                                     # stop nlminb() after 1, 2, 3, ... steps
    opt  <- suppressWarnings(nlminb(obj$par, obj$fn, obj$gr, control = list(iter.max = length(path))))
    path <- c(path, list(c(opt$par, nll = opt$objective)))
    if (opt$convergence == 0 || length(path) > 200) break
  }
  path <- do.call(rbind, path)
  last <- nrow(path)
  room <- function(v) range(v) + c(-1, 1) * max(0.3, 0.25 * diff(range(v)))   # space around the path
  a    <- seq(room(path[, "log_alpha"])[1], room(path[, "log_alpha"])[2], length.out = 70)
  s    <- seq(room(path[, "log_Smax"])[1], room(path[, "log_Smax"])[2], length.out = 70)
  n    <- length(dat$logRS)
  height <- outer(s, a, Vectorize(function(log_Smax, log_alpha) {     # the score with the best sigma
    n / 2 * (log(2 * pi * mean((dat$logRS - log_alpha + dat$S / exp(log_Smax))^2)) + 1)
  }))
  gap   <- max(1, round((max(path[, "nll"]) - path[last, "nll"]) / 15))   # score between two lines
  title <- function(i) paste0("Step ", i - 1, " of ", last - 1, ": negative log-likelihood <b>",
                              format(round(path[i, "nll"], 2), nsmall = 2), "</b>",
                              if (i == last) " (the lowest)")
  steps <- lapply(seq_len(last), function(i) {
    list(label = i - 1, method = "update",
         args = list(list(x = list(I(path[1:i, "log_alpha"]), I(path[i, "log_alpha"])),
                          y = list(I(path[1:i, "log_Smax"]), I(path[i, "log_Smax"]))),
                     list(title.text = title(i)), list(1, 2)))
  })
  p <- plotly::plot_ly()
  p <- plotly::add_contour(p, x = a, y = s, z = height, hoverinfo = "skip", showscale = FALSE,
                           name = paste("Lines of equal score,", gap, "apart"), showlegend = TRUE,
                           line = list(color = "#999999", width = 1),
                           contours = list(coloring = "none", start = path[last, "nll"] + gap,
                                           end = path[last, "nll"] + 40 * gap, size = gap))
  p <- plotly::add_trace(p, x = path[1, "log_alpha"], y = path[1, "log_Smax"], type = "scatter",
                         mode = "lines+markers", name = "Path so far", hoverinfo = "skip",
                         line = list(color = "black", width = 1.5), marker = list(color = "black", size = 5))
  p <- plotly::add_markers(p, x = path[1, "log_alpha"], y = path[1, "log_Smax"], name = "The optimiser",
                           hoverinfo = "skip", marker = list(color = "black", size = 13))
  p <- plotly::add_markers(p, x = path[last, "log_alpha"], y = path[last, "log_Smax"], name = "Lowest spot",
                           hoverinfo = "skip", marker = list(color = "black", size = 11, symbol = "x-thin-open"))
  p <- plotly::layout(p, margin = list(t = 80), title = list(text = title(1), y = 0.97, yanchor = "top"),
                      sliders = list(list(active = 0, steps = steps, x = 0, len = 1, y = 0,
                                          yanchor = "top", pad = list(t = 45),
                                          currentvalue = list(prefix = "Step: "))),
                      xaxis  = list(title = "log_alpha", range = range(a)),
                      yaxis  = list(title = "log_Smax", range = range(s)),
                      legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"))
  explore_size(p, 600)
}

## ---- The band for the curve and the band for single years, at any level        [Uncertainty]
## m is a fitted Ricker or Beverton-Holt model. It needs fit_model() and predict_recruits().
explore_bands <- function(m, level = c(0.5, 0.8, 0.9, 0.95, 0.99)) {
  if (!requireNamespace("plotly", quietly = TRUE)) stop('Run install.packages("plotly") first.')
  dat  <- m$dat
  grid <- seq(1, max(dat$S) * 1.05, length.out = 120)
  dat$S_new <- c(grid, m$dat$S)                                # a grid for the bands, then every year
  m2   <- fit_model(m$nll, m$par, dat, random = m$random)      # the same fit, with more mu_new values
  R    <- m$dat$S * exp(m$dat$logRS)
  on_grid <- seq_along(grid)
  bands <- lapply(level, function(lv) {
    conf <- predict_recruits(m2, interval = "confidence", level = lv)
    pred <- predict_recruits(m2, interval = "prediction", level = lv)
    inside <- function(b) round(100 * mean(R >= b$lower[-on_grid] & R <= b$upper[-on_grid]))
    list(conf = conf[on_grid, ], pred = pred[on_grid, ],
         title = paste0("Level ", 100 * lv, "%: <b>", inside(conf), "%</b> of the years are in the ",
                        "confidence band, <b>", inside(pred), "%</b> in the prediction band"))
  })
  steps <- lapply(seq_along(level), function(i) {
    b <- bands[[i]]
    list(label = paste0(100 * level[i], "%"), method = "update",
         args = list(list(y = list(I(b$pred$lower), I(b$pred$upper), I(b$conf$lower), I(b$conf$upper))),
                     list(title.text = b$title), list(0, 1, 2, 3)))
  })
  i0 <- which.min(abs(level - 0.95))
  b  <- bands[[i0]]
  p <- plotly::plot_ly()
  p <- explore_band(p, grid, b$pred$lower, b$pred$upper, "Prediction band (single years)", "rgba(0,0,0,0.10)")
  p <- explore_band(p, grid, b$conf$lower, b$conf$upper, "Confidence band (the curve)", "rgba(0,0,0,0.30)")
  p <- plotly::add_lines(p, x = grid, y = b$conf$median, line = list(color = "black", width = 2),
                         hoverinfo = "skip", name = "Fitted curve")
  p <- plotly::add_markers(p, x = m$dat$S, y = R, name = "Data", marker = list(color = "#666666", size = 7))
  p <- plotly::layout(p, margin = list(t = 80),
                      title = list(text = b$title, y = 0.97, yanchor = "top", font = list(size = 15)),
                      sliders = list(list(active = i0 - 1, steps = steps, x = 0, len = 1, y = 0,
                                          yanchor = "top", pad = list(t = 45),
                                          currentvalue = list(prefix = "Level of both bands: "))),
                      xaxis  = list(title = "Spawners (thousands)", range = c(0, max(grid))),
                      yaxis  = list(title = "Recruits (thousands)", range = c(0, max(R) * 1.1)),
                      legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"))
  explore_size(p, 560)
}

## ---- Why AIC has a penalty: add columns of random numbers to the Ricker model   [Comparing models]
## The slider sets the penalty for each parameter; 2 gives AIC. Another seed gives other random numbers.
explore_aic <- function(dat, n_noise = 10, penalty = seq(0, 4, by = 0.5), seed = 1) {
  if (!requireNamespace("plotly", quietly = TRUE)) stop('Run install.packages("plotly") first.')
  old <- globalenv()$.Random.seed                              # leave your random numbers as they were
  on.exit(if (is.null(old)) rm(".Random.seed", envir = globalenv()) else assign(".Random.seed", old, globalenv()))
  set.seed(seed)
  n     <- length(dat$logRS)
  noise <- matrix(rnorm(n * n_noise), nrow = n)                # columns that explain nothing
  two_nll <- sapply(0:n_noise, function(j) {                   # the Ricker model is a straight line in S,
    fit <- lm.fit(cbind(1, dat$S, noise[, seq_len(j)]), dat$logRS)   # so lm.fit() finds the same best fit
    n * (log(2 * pi * mean(fit$residuals^2)) + 1)              # 2 x the lowest negative log-likelihood
  })
  fit   <- two_nll - two_nll[1]                                # change from the model with no noise
  score <- lapply(penalty, function(pen) fit + pen * (0:n_noise))
  title <- function(i) paste0("Penalty ", penalty[i], " for each parameter", if (penalty[i] == 2) " (AIC)",
                              ": the lowest score has <b>", which.min(score[[i]]) - 1, "</b> columns of noise")
  steps <- lapply(seq_along(penalty), function(i) {
    best <- which.min(score[[i]])
    list(label = penalty[i], method = "update",
         args = list(list(x = list(I(0:n_noise), I(best - 1)), y = list(I(score[[i]]), I(score[[i]][best]))),
                     list(title.text = title(i)), list(1, 2)))
  })
  i0   <- which.min(abs(penalty - 2))
  best <- which.min(score[[i0]])
  p <- plotly::plot_ly()
  p <- plotly::add_trace(p, x = 0:n_noise, y = fit, type = "scatter", mode = "lines+markers",
                         name = "Fit alone: 2 x negative log-likelihood", line = list(color = "#999999", dash = "dash"),
                         marker = list(color = "#999999", size = 6))
  p <- plotly::add_trace(p, x = 0:n_noise, y = score[[i0]], type = "scatter", mode = "lines+markers",
                         name = "Score: fit + penalty",
                         line = list(color = "black", width = 2), marker = list(color = "black", size = 7))
  p <- plotly::add_markers(p, x = best - 1, y = score[[i0]][best], name = "Lowest score", hoverinfo = "skip",
                           marker = list(color = "rgba(0,0,0,0)", size = 18, line = list(color = "black", width = 2)))
  p <- plotly::layout(p, margin = list(t = 80), title = list(text = title(i0), y = 0.97, yanchor = "top"),
                      sliders = list(list(active = i0 - 1, steps = steps, x = 0, len = 1, y = 0,
                                          yanchor = "top", pad = list(t = 45),
                                          currentvalue = list(prefix = "Penalty: "))),
                      xaxis  = list(title = "Columns of random numbers in the model", dtick = 1),
                      yaxis  = list(title = "Change from the Ricker model",
                                    range = range(unlist(score), fit) + c(-2, 2)),
                      legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"))
  explore_size(p, 560)
}

## ---- Hold the SD among stocks at a value and see how far each stock moves        [Many stocks]
## m is the fitted many-stocks model; shrink is the lesson's table with columns stock and separate.
explore_shrink <- function(m, shrink, sd_stock = c(0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1, 2)) {
  if (!requireNamespace("plotly", quietly = TRUE)) stop('Run install.packages("plotly") first.')
  best <- exp(m$opt$par[["log_sd_stock"]])                     # the estimate
  sds  <- sort(c(sd_stock[abs(log(sd_stock / best)) > 0.2], best))
  fits <- lapply(sds, function(s) {                            # one fit for each slider position
    par <- m$par
    par$log_sd_stock <- log(s)
    obj <- MakeADFun(function(p) m$nll(p, m$dat), par, random = m$random, silent = TRUE,
                     map = list(log_sd_stock = factor(NA)))    # held, not estimated
    opt <- nlminb(obj$par, obj$fn, obj$gr, control = list(eval.max = 10000, iter.max = 10000))
    all <- obj$env$parList(par = obj$env$last.par.best)        # every value at the best fit
    list(nll = opt$objective, pooled = exp(all$log_alpha_stock), average = exp(all$mean_log_alpha))
  })
  shrink <- shrink[order(shrink$separate), ]                   # lowest at the bottom, as in the lesson
  index  <- match(shrink$stock, sort(shrink$stock))            # each stock's place in log_alpha_stock
  arrows <- function(f) c(rbind(shrink$separate, f$pooled[index], NA))
  title  <- function(i) paste0("sd_stock held at ", signif(sds[i], 2), ": negative log-likelihood <b>",
                               format(round(fits[[i]]$nll, 2), nsmall = 2), "</b>",
                               if (sds[i] == best) " (the lowest)")
  steps <- lapply(seq_along(sds), function(i) {
    f <- fits[[i]]
    list(label = format(signif(sds[i], 2)), method = "update",
         args = list(list(x = list(I(arrows(f)), I(f$pooled[index]), I(rep(f$average, 2)))),
                     list(title.text = title(i)), list(0, 2, 3)))
  })
  i0 <- which(sds == best)
  f  <- fits[[i0]]
  p <- plotly::plot_ly()
  p <- plotly::add_lines(p, x = arrows(f), y = c(rbind(shrink$stock, shrink$stock, NA)), hoverinfo = "skip",
                         line = list(color = "#999999", width = 1.5), showlegend = FALSE)
  p <- plotly::add_markers(p, x = shrink$separate, y = shrink$stock, name = "Each stock by itself",
                           marker = list(color = "white", size = 8, line = list(color = "#666666", width = 1.5)))
  p <- plotly::add_markers(p, x = f$pooled[index], y = shrink$stock, name = "Pooled",
                           marker = list(color = "black", size = 8))
  p <- plotly::add_lines(p, x = rep(f$average, 2), y = shrink$stock[c(1, nrow(shrink))], hoverinfo = "skip",
                         line = list(color = "black", width = 1, dash = "dash"), name = "The average stock")
  p <- plotly::layout(p, margin = list(t = 80, l = 110), title = list(text = title(i0), y = 0.97, yanchor = "top"),
                      sliders = list(list(active = i0 - 1, steps = steps, x = 0, len = 1, y = 0,
                                          yanchor = "top", pad = list(t = 45),
                                          currentvalue = list(prefix = "sd_stock: "))),
                      xaxis  = list(title = "Productivity (recruits per spawner)"),
                      yaxis  = list(title = "", categoryorder = "array", categoryarray = shrink$stock),
                      legend = list(orientation = "h", x = 0, y = 1.02, yanchor = "bottom"))
  explore_size(p, 680)
}

## ---- Pieces the plots share ----------------------------------------------------------------
## A grey band between two lines
explore_band <- function(p, x, lower, upper, name, fill = "rgba(0,0,0,0.12)") {
  p <- plotly::add_lines(p, x = x, y = lower, line = list(width = 0), hoverinfo = "skip", showlegend = FALSE)
  plotly::add_lines(p, x = x, y = upper, line = list(width = 0), fill = "tonexty",
                    fillcolor = fill, hoverinfo = "skip", name = name)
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
