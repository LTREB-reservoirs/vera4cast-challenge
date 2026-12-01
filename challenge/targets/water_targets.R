# Water targets: the in-situ reservoir observations (fcre, bvre) and the inflow (tubr), daily,
# with positions `z`/`z_ref`; and the hourly in-situ profiles, published as supporting data.
#
# Ported from LTREB-reservoirs/vera4cast targets/target_generation_v2/insitu_targets.R and
# inflow_targets.R. The in-situ and inflow observations are one target group because they
# share variable names (Temp_C_mean, TN_ugL_sample, ...) at different sites, and a variable
# belongs to one group.
#
# Run from the repository root:  Rscript challenge/targets/water_targets.R
#
# Environment variables
#   EDI_ACCESS_KEY                          the EDI data portal (historical data)
#   S3_ACCESS_KEY_ID, S3_SECRET_ACCESS_KEY  main store, for the upload
#   DRY_RUN=true                            write to a local folder instead

library(challengeci)
suppressPackageStartupMessages(library(tidyverse))

cfg <- read_config()
group <- "Water"
for (f in list.files("challenge/targets/R", full.names = TRUE)) source(f)

edi_access_key <- Sys.getenv("EDI_ACCESS_KEY")
if (!nzchar(edi_access_key)) stop("EDI_ACCESS_KEY is not set.")
edi <- function(path) paste0("https://pasta.lternet.edu/package/data/eml/edi/", path, "?key=", edi_access_key)

fcr_edi <- edi("271/10/814580ebec0385c66f0a0a97c38e9136")
fcr_latest <- "https://raw.githubusercontent.com/FLARE-forecast/FCRE-data/fcre-catwalk-data-qaqc/fcre-waterquality_L1.csv"
bvr_edi <- edi("725/6/37e2587d2ab477068b295f97f1598cf9")
bvr_latest <- "https://raw.githubusercontent.com/FLARE-forecast/BVRE-data/bvre-platform-data-qaqc/bvre-waterquality_L1.csv"

# Water level ------------------------------------------------------------------
message("Water level")
water_level_df <- target_generation_waterlevel_daily(fcr_files = c(fcr_edi, fcr_latest),
                                                     bvr_files = c(bvr_edi, bvr_latest))
water_level_df$datetime <- lubridate::as_datetime(water_level_df$datetime)
water_level <- water_level_df |>
  select(datetime, site_id, waterlevel_m = observation)

# Variables with positions --------------------------------------------------------
message("EXO")
exo_daily <- target_generation_exo_daily(c(fcr_edi, fcr_latest), c(bvr_latest, bvr_edi),
                                         waterlevel_file = water_level_df)
message("FluoroProbe")
fluoro_daily <- target_generation_FluoroProbe(
  current_file = "https://raw.githubusercontent.com/CareyLabVT/Reservoirs/refs/heads/master/Data/DataNotYetUploadedToEDI/FluoroProbe/fluoroprobe_L1.csv",
  historic_file = edi("272/10/6d7576cc758ca378fe004ad0ac9eed85"))
message("Thermistors")
fcr_thermistor <- target_generation_ThermistorTemp_C_daily(current_file = fcr_latest, historic_file = fcr_edi,
                                                           waterlevel_file = water_level_df)
bvr_thermistor <- target_generation_ThermistorTemp_C_daily(current_file = bvr_latest, historic_file = bvr_edi,
                                                           waterlevel_file = water_level_df) |>
  mutate(site_id = "bvre")
message("Chemistry")
chem_data <- target_generation_chemistry_daily(current_data_file = NULL,
                                               historic_data_file = edi("199/13/3f09a3d23b7b5dd32ed7d28e9bc1b081"),
                                               waterlevel_file = water_level_df)
message("Metals")
metals_data <- target_generation_metals_daily(
  current_data_file = "https://raw.githubusercontent.com/CareyLabVT/Reservoirs/refs/heads/master/Data/DataNotYetUploadedToEDI/Metals_Data/metals_L1.csv",
  edi_data_file = edi("455/9/9a072c4e4af39f96f60954fc4f7d8be5"),
  waterlevel_file = water_level_df)
message("Silica")
silica_data <- target_generation_silica_daily(current_data_file = NULL,
                                              historic_data_file = edi("542/1/791ec9ca0f1cb9361fa6a03fae8dfc95"))
message("GHG")
ghg_data <- target_generation_ghg_daily(
  current_data_file = "https://raw.githubusercontent.com/CareyLabVT/Reservoirs/master/Data/DataNotYetUploadedToEDI/Raw_GHG/L1_manual_GHG.csv",
  edi_data_file = edi("551/10/ee8e65a2a380c9fb63bbf7f4a542c895"),
  waterlevel_file = water_level_df)

with_position <- bind_rows(exo_daily, fcr_thermistor, bvr_thermistor, fluoro_daily,
                           chem_data, metals_data, ghg_data, silica_data) |>
  mutate(datetime = lubridate::as_datetime(datetime)) |>
  select(site_id, datetime, z, z_ref, variable, observation)

# Variables with no position ------------------------------------------------------
message("Secchi")
secchi_daily <- target_generation_daily_secchi_m(
  current = "https://raw.githubusercontent.com/CareyLabVT/Reservoirs/master/Data/DataNotYetUploadedToEDI/Secchi/secchi_L1.csv",
  edi = edi("198/14/547f9a388a26711b4b10e4c7ad7e1a4e")) |>
  filter(site_id %in% c("fcre", "bvre"))
message("Eddy flux")
eddy_flux <- generate_EddyFlux_ghg_targets_function(
  flux_current_data_file = "https://raw.githubusercontent.com/FLARE-forecast/FCRE-data/fcre-eddyflux-data-qaqc/EddyFlux_streaming_L1.csv",
  flux_edi_data_file = edi("1061/5/9686456c091a205d2444fb01342eeedc"),
  met_current_data_file = "https://raw.githubusercontent.com/FLARE-forecast/FCRE-data/fcre-metstation-data-qaqc/FCRmet_L1.csv",
  met_edi_data_file = edi("389/10/d3f3d2fa40c41fdcd505ae49b2fdcf8b"))
message("CTD (MOM)")
mom_daily <- targets_generation_daily_MOM(
  current_file = "https://raw.githubusercontent.com/CareyLabVT/Reservoirs/master/Data/DataNotYetUploadedToEDI/Raw_CTD/ctd_L1.csv",
  historic_file = edi("200/16/d8de9befde67007072850897d5dd2e06"))
message("Thermocline depth")
thermocline_depth <- bind_rows(generate_thermocline_depth(current_file = fcr_latest, historic_file = fcr_edi),
                               generate_thermocline_depth(current_file = bvr_latest, historic_file = bvr_edi))
message("Schmidt stability")
schmidt_stability <- generate_schmidt.stability(current_file = fcr_latest, historic_file = fcr_edi)

no_position <- bind_rows(secchi_daily, eddy_flux, mom_daily, thermocline_depth, schmidt_stability,
                         water_level_df) |>
  mutate(datetime = lubridate::as_datetime(datetime), z = NA_real_) |>
  select(site_id, datetime, z, z_ref, variable, observation)

# Inflow (tubr) -------------------------------------------------------------------
message("Inflow")
inflow_daily <- target_generation_inflows(
  historic_inflow = edi("202/14/91713d7c24533b742efa21cb3acf8f8a"),
  current_inflow = "https://raw.githubusercontent.com/FLARE-forecast/FCRE-data/fcre-weir-data-qaqc/FCRWeir_L1.csv",
  historic_nutrients = edi("199/13/3f09a3d23b7b5dd32ed7d28e9bc1b081"),
  historic_silica = edi("542/1/791ec9ca0f1cb9361fa6a03fae8dfc95"),
  historic_ghg = edi("551/10/ee8e65a2a380c9fb63bbf7f4a542c895"),
  current_ghg = "https://raw.githubusercontent.com/CareyLabVT/Reservoirs/master/Data/DataNotYetUploadedToEDI/Raw_GHG/L1_manual_GHG.csv") |>
  select(site_id, datetime, z, z_ref, variable, observation)

# Daily targets ---------------------------------------------------------------------
targets <- bind_rows(with_position,
                     derived_extremes(with_position, water_level),
                     no_position,
                     inflow_daily) |>
  average_duplicates(daily = TRUE)

# Only the configured variables are targets; report the rest so a new variable is noticed.
configured <- dplyr::filter(target_variables(cfg), group == !!group)$variable
unconfigured <- setdiff(unique(targets$variable), configured)
if (length(unconfigured) > 0) message("Not configured, left out: ", toString(sort(unconfigured)))

targets |>
  filter(variable %in% configured) |>
  format_targets(cfg, duration = "P1D") |>
  check_targets(cfg, group) |>
  write_targets(cfg, group)

# Hourly profiles: supporting data, not forecast or scored --------------------------
message("Hourly thermistors")
hourly <- bind_rows(target_generation_ThermistorTemp_C_hourly_v2(current_file = fcr_latest, historic_file = fcr_edi),
                    target_generation_ThermistorTemp_C_hourly_v2(current_file = bvr_latest, historic_file = bvr_edi)) |>
  mutate(datetime = lubridate::as_datetime(datetime)) |>
  select(site_id, datetime, z, z_ref, variable, observation)

bind_rows(hourly, derived_extremes(hourly, water_level, hourly = TRUE)) |>
  average_duplicates() |>
  write_supporting_data(cfg, "hourly-insitu", duration = "PT1H")
