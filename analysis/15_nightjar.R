# =============================================================================
# 15_nightjar.R
# The nightjar example of the manuscript (Figure 7): the false-positive model
# fitted to the curiango data of crywolf at four classifier thresholds, with
# fp ~ 1 at 0.2, 0.4, 0.6 and 0.8 and fp ~ temp + rh at 0.2 and 0.4. Occupancy
# ~ temp + rh + moon, detection ~ bio + aci, recorder random intercept, 4 chains
# of 1000 + 1000 iterations, seed 1. About 9 min per fit on 16 cores.
#
# VERIFIED=random (default) uses as verified data only the 960 recordings drawn
# at random, as in the main analysis, and writes data/nightjar_fits.rds.
# VERIFIED=all uses all 1,199 verified recordings, as in the sensitivity
# analysis, and writes data/nightjar_fits_all.rds (see R/nightjar_data.R).
# REPEAT=1 refits only fp ~ temp + rh at 0.2 of the random draw with 4 threads
# per chain instead of 2, which changes the order of the parallel sums and so
# the trajectory of the sampler (same seed, same target acceptance rate of
# 0.95, the default of fp_occu()). It is the repeat reported in Appendix S1.6
# (data/nightjar_fit_random_repeat.rds).
#
# Uses crywolf 1.9.0, the version cited in the manuscript, from a private
# library so that the version installed for 07-12 is untouched:
#   R CMD INSTALL -l .lib-crywolf-1.9.0 <crywolf source at tag v1.9.0>
#   RENV_ACTIVATE_PROJECT=FALSE Rscript analysis/15_nightjar.R [output.rds]
# Given another output file name, the script also reports the largest
# difference in posterior means from the stored fits of the same verified data
# (a reproduction check).
# SMOKE=1 runs one short fit only, to test the script.
# Run with the COMPENDIUM ROOT as the working directory.
# =============================================================================
.libPaths(c(".lib-crywolf-1.9.0", .libPaths()))
library(crywolf)
stopifnot(packageVersion("crywolf") == "1.9.0")
source("R/nightjar_data.R")

verified <- Sys.getenv("VERIFIED", "random")
repeat_fit <- Sys.getenv("REPEAT") == "1"
stored <- file.path("data", if (verified == "random") "nightjar_fits.rds" else "nightjar_fits_all.rds")
out_file <- commandArgs(TRUE)[1]
if (is.na(out_file)) out_file <- if (repeat_fit) file.path("data", "nightjar_fit_random_repeat.rds") else stored
smoke <- Sys.getenv("SMOKE") == "1"
nj <- nightjar_data(verified)
message(sprintf("verified recordings (%s): %d, %d with the species, in %d site-nights",
                verified, nrow(nj$verified), sum(nj$verified$y),
                length(unique(nj$verified$site_night))))
runs <- rbind(data.frame(fp = "~ 1", threshold = c(0.2, 0.4, 0.6, 0.8), threads = 4),
              data.frame(fp = "~ temp + rh", threshold = c(0.2, 0.4), threads = 2))
if (repeat_fit) runs <- data.frame(fp = "~ temp + rh", threshold = 0.2, threads = 4)
if (smoke) runs <- runs[1, ]

fit_one <- function(fp, th, threads) {
  t0 <- Sys.time()
  auto <- fp_aggregate(nj$occasions, nj$detections, threshold = th, by = "file")
  d <- fp_data(auto, nj$sites, nj$verified, site = "site_night", recorder = "recorder")
  m <- suppressWarnings(fp_occu(d, occ = ~ temp + rh + moon, det = ~ bio + aci,
                                fp = as.formula(fp), random_recorder = TRUE,
                                chains = 4, parallel_chains = 4,
                                threads_per_chain = threads, seed = 1, refresh = 0,
                                show_messages = FALSE,
                                iter_warmup = if (smoke) 50 else 1000,
                                iter_sampling = if (smoke) 50 else 1000))
  list(fp = fp, threshold = th, table = as.data.frame(summary(m)$table),
       diagnostics = m$diagnostics,
       minutes = as.numeric(difftime(Sys.time(), t0, units = "mins")))
}
fits <- lapply(seq_len(nrow(runs)), function(k) {
  r <- fit_one(runs$fp[k], runs$threshold[k], runs$threads[k])
  message(sprintf("fp %s, threshold %.1f: %.1f min, min bulk ESS %.0f, min tail ESS %.0f, max R-hat %.4f, divergences %d",
                  r$fp, r$threshold, r$minutes, r$diagnostics$min_ess_bulk,
                  r$diagnostics$min_ess_tail, r$diagnostics$max_rhat,
                  as.integer(r$diagnostics$divergences)))
  r
})
res <- list(fits = fits, verified = verified,
            crywolf_version = as.character(packageVersion("crywolf")), date = Sys.time())

if (!repeat_fit && normalizePath(out_file, mustWork = FALSE) != normalizePath(stored) && file.exists(stored)) {
  old <- readRDS(stored)$fits
  res$check <- do.call(rbind, lapply(fits, function(r) {
    o <- Filter(\(f) f$fp == r$fp && f$threshold == r$threshold, old)[[1]]$table
    n <- r$table[match(o$variable, r$table$variable), ]
    data.frame(fp = r$fp, threshold = r$threshold,
               max_abs_diff_mean = max(abs(n$mean - o$mean), na.rm = TRUE))
  }))
  print(res$check)
}
saveRDS(res, out_file)
