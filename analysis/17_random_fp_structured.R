# =============================================================================
# 17_random_fp_structured.R
# Answers a question of the December 2026 review (comment c623): does letting
# the false-positive rate vary among sites at random, without the covariate it
# tracks, recover the environmental effect under structured confusion? Fits the
# site random effect on the false-positive rate (random_fp) to the four
# structured core cells of 01_run_simulation.R (p10 = 0.05, 0.20; 10% and 30%
# of sites verified; gamma_FP = 1.5, cor(w, x) = 0.7), first 100 replicates,
# the same 400 datasets as the constant-rate and fp ~ x fits of
# 07_revision_checks.R, regenerated from their seeds and checked against the
# original run before fitting. Uses 2000 + 2000 iterations, as
# 12_random_fp_long.R, because random_fp mixed poorly with 1000 + 1000.
#
# Inputs:  data/fp_sim_results.rds (regeneration check)
# Outputs: data/revision_rfp_struct_jobs/*.rds (one per task),
#          data/fp_revision_rfp_struct_results.rds
# Each task is saved as soon as it ends and skipped on a rerun. The seeds come
# from the 300-replicate design of the structured cells and do not depend on
# REPS, so a pilot with REPS = 1 writes job files that a full run reuses.
# Run from the compendium root, without the renv library:
#   RENV_ACTIVATE_PROJECT=FALSE WORKERS=16 Rscript analysis/17_random_fp_structured.R
# =============================================================================
library(crywolf)
source("R/fp_sim_pilot.R")
source("R/fp_revision.R")

# ⚙️ Settings ----
# ==========================================================================
reps <- as.integer(Sys.getenv("REPS", "100"))       # replicates per cell
workers <- as.integer(Sys.getenv("WORKERS", "16"))  # parallel fits, one core each
iter <- 2000                                        # warm-up = sampling iterations
job_dir <- file.path("data", "revision_rfp_struct_jobs")
dir.create(job_dir, showWarnings = FALSE)
stamp <- function() format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z", tz = "America/Campo_Grande")

# 1. Tasks: the structured core cells are the first four of the confusion
#    design, whose original run had 300 replicates (seeds from base 5000)
des <- revision_designs()
tasks <- revision_tasks(des$conf, 300, 5000, "conf") |> dplyr::filter(cell <= 4)
tasks <- tasks[tasks$rep <= reps, ]

ok <- check_regeneration(tasks, des, readRDS(file.path("data", "fp_sim_results.rds")))
if (!all(ok)) stop(sum(!ok), " regenerated datasets differ from the original run.")
message(stamp(), " ✅ ", nrow(tasks), " datasets regenerated and matched.")

# 2. Fits
crywolf::fp_compile()   # once, before the workers
run_one <- function(rep, cell, seed, run) {
  f <- file.path(job_dir, sprintf("%s-cell%02d-rep%03d.rds", run, cell, rep))
  if (file.exists(f)) return(readRDS(f))
  cfg <- des[[run]][cell, , drop = FALSE]
  sim <- regenerate(cfg, seed)
  out <- cbind(run = run, rep = rep, cell = cell, seed = seed,
               p10 = cfg$p10, verified_coverage = cfg$verified_coverage,
               regime = "structured",
               fit_revision(to_fp_data(sim), sim, "random_fp", seed, iter = iter))
  out$model <- "random_fp_long"
  tmp <- paste0(f, ".tmp"); saveRDS(out, tmp); file.rename(tmp, f)   # atomic write
  out
}
future::plan(future::multisession, workers = workers)
t0 <- Sys.time()
res <- furrr::future_pmap(tasks, run_one,
                          .options = furrr::furrr_options(seed = TRUE, chunk_size = 1)) |>
  purrr::list_rbind()
attr(res, "hours") <- as.numeric(difftime(Sys.time(), t0, units = "hours"))
saveRDS(res, file.path("data", "fp_revision_rfp_struct_results.rds"))
message(stamp(), " 🏁 done: ", nrow(res), " fits in ", round(attr(res, "hours"), 2), " h; ",
        "median ", round(median(res$seconds) / 60, 1), " min per fit")
