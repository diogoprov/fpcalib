# Nightjar (curiango) data of the crywolf package in the form used by the
# manuscript: custom classifier, one-minute occasions, nights as sites,
# covariates standardized. Copied from dev/curiango-common.R of crywolf 1.9.0.
# verified = "random" keeps only the 960 recordings drawn at random (the main
# analysis); "all" keeps all 1,199, including the 239 added with classifier
# scores (the sensitivity analysis). The stage of each verified recording is in
# data/nightjar_verified_stage.csv.
nightjar_data <- function(verified = c("random", "all")) {
  verified <- match.arg(verified)
  zs <- function(v) as.numeric(scale(v))
  m <- crywolf::curiango$minutes
  nt <- crywolf::curiango$nights
  occasions <- data.frame(file = paste(m$site_night, format(m$time, "%Y%m%d_%H%M")),
                          site_night = m$site_night, time = m$time,
                          bio = zs(m$bio), aci = zs(m$aci), recorder = m$site)
  v <- crywolf::curiango$verified
  stage <- utils::read.csv(file.path("data", "nightjar_verified_stage.csv"), stringsAsFactors = FALSE)
  v$stage <- stage$stage[match(paste(v$site, format(v$time, "%Y-%m-%d %H:%M:%S")),
                               paste(stage$site, stage$time))]
  stopifnot(!anyNA(v$stage))
  if (verified == "random") v <- v[v$stage == "random", ]
  list(occasions = occasions,
       detections = data.frame(file = occasions$file, confidence = m$conf_custom),
       sites = data.frame(site_night = nt$site_night, temp = zs(nt$temp), rh = zs(nt$rh),
                          moon = zs(log(nt$moon))),
       verified = data.frame(site_night = v$site_night, y = v$y))
}
