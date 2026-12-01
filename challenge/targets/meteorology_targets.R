# Meteorology targets: the Falling Creek Reservoir met station (fcre), daily; the hourly
# values are published as supporting data. No positions: `z` and `z_ref` are empty.
#
# Ported from LTREB-reservoirs/vera4cast targets/target_generation_v2/met_targets.R.
#
# Run from the repository root:  Rscript challenge/targets/meteorology_targets.R
#
# Environment variables
#   EDI_ACCESS_KEY                          the EDI data portal (historical data)
#   S3_ACCESS_KEY_ID, S3_SECRET_ACCESS_KEY  main store, for the upload
#   DRY_RUN=true                            write to a local folder instead

library(challengeci)
suppressPackageStartupMessages(library(tidyverse))

cfg <- read_config()
group <- "Meteorology"
source("challenge/targets/R/target_generation_met.R")
source("challenge/targets/R/positions.R")

edi_access_key <- Sys.getenv("EDI_ACCESS_KEY")
if (!nzchar(edi_access_key)) stop("EDI_ACCESS_KEY is not set.")
current_met <- "https://raw.githubusercontent.com/FLARE-forecast/FCRE-data/fcre-metstation-data-qaqc/FCRmet_L1.csv"
historic_met <- paste0("https://pasta.lternet.edu/package/data/eml/edi/389/10/d3f3d2fa40c41fdcd505ae49b2fdcf8b?key=",
                       edi_access_key)

met <- function(interval) {
  target_generation_met(current_met = current_met, historic_met = historic_met, time_interval = interval) |>
    select(site_id, datetime, z, z_ref, variable, observation)
}

configured <- dplyr::filter(target_variables(cfg), group == !!group)$variable
daily <- met("daily") |> average_duplicates(daily = TRUE)
unconfigured <- setdiff(unique(daily$variable), configured)
if (length(unconfigured) > 0) message("Not configured, left out: ", toString(sort(unconfigured)))

daily |>
  filter(variable %in% configured) |>
  format_targets(cfg, duration = "P1D") |>
  check_targets(cfg, group) |>
  write_targets(cfg, group)

met("hourly") |>
  write_supporting_data(cfg, "hourly-met", duration = "PT1H")
