# VERA's position rules, in one place (from vera4cast's targets/target_generation_v2/insitu_targets.R).
#
# Positions are `z` (metres) and `z_ref`: `depth_m` (down from the surface) or `height_m`
# (up from the sediments). A row with no position has neither: `z_ref` is cleared when `z`
# is empty, so a forecast that leaves both empty matches it (the engine rejects `z_ref`
# without `z`).
#
# `<variable>_shallowest` and `<variable>_deepest` are derived variables with no position:
# on each day (or hour), the sample within 2 m of the surface or of the sediments, found
# with that day's water level.

clear_z_ref_without_z <- function(df) {
  dplyr::mutate(df, z_ref = dplyr::if_else(is.na(z), NA_character_, as.character(z_ref)))
}

# Flag the top-most and bottom-most samples within 2 m of the surface or the sediments.
# `water_level`: site_id, datetime (a day, UTC midnight), waterlevel_m.
flag_extremes <- function(df, water_level, hourly = FALSE) {
  df <- if (hourly) {
    df |>
      dplyr::mutate(wl_date = lubridate::as_datetime(lubridate::as_date(datetime))) |>
      dplyr::left_join(water_level, by = c("wl_date" = "datetime", "site_id")) |>
      dplyr::select(-"wl_date")
  } else {
    dplyr::left_join(df, water_level, by = c("datetime", "site_id"))
  }
  df <- dplyr::mutate(df, obs_z_ref = waterlevel_m - z)

  missing <- df |>
    dplyr::filter(is.na(waterlevel_m)) |>
    dplyr::distinct(site_id, date = lubridate::as_date(datetime)) |>
    dplyr::count(site_id, name = "days_missing_water_level")
  if (nrow(missing) > 0) {
    message("Days with targets but no water level (no shallowest/deepest possible):")
    print(missing)
  }

  height <- df |>
    dplyr::filter(z_ref == "height_m", !is.na(observation), !is.na(z)) |>
    dplyr::mutate(position_flag = dplyr::case_when(
      z <= 2 & z == min(z) ~ "bottom_most_2m",
      obs_z_ref <= 2 & z == max(z) ~ "top_most_2m"
    ), .by = c(site_id, datetime, variable))
  depth <- df |>
    dplyr::filter(z_ref == "depth_m", !is.na(observation), !is.na(z)) |>
    dplyr::mutate(position_flag = dplyr::case_when(
      z <= 2 & z == min(z) ~ "top_most_2m",
      obs_z_ref <= 2 & z == max(z) ~ "bottom_most_2m"
    ), .by = c(site_id, datetime, variable))
  dplyr::bind_rows(height, depth)
}

# The derived `_shallowest` and `_deepest` rows of `df` (which keeps its own rows).
derived_extremes <- function(df, water_level, hourly = FALSE) {
  flagged <- flag_extremes(df, water_level, hourly = hourly)
  derived <- flagged |>
    dplyr::filter(!is.na(position_flag)) |>
    dplyr::mutate(
      variable = paste0(variable, ifelse(position_flag == "top_most_2m", "_shallowest", "_deepest")),
      z = NA_real_
    ) |>
    # The shallowest DO is the EXO's, not the top of the RDO string; the shallowest
    # temperature is the temperature string's, not the EXO's.
    dplyr::filter(
      !(variable %in% c("DO_mgL_mean_shallowest", "DOsat_percent_mean_shallowest") & z_ref == "height_m"),
      !(variable == "Temp_C_mean_shallowest" & z_ref == "depth_m")
    )
  if (hourly) {
    derived <- dplyr::filter(derived, !(variable %in% c("DO_mgL_mean_shallowest",
                                                        "DOsat_percent_mean_shallowest")))
  }
  dplyr::select(derived, site_id, datetime, z, z_ref, variable, observation)
}

# One row per site, time, variable and position: duplicates are averaged. With `daily`, times
# are set to the day's midnight UTC first (daily targets are dated like forecasts; some
# functions keep the sampling time, e.g. one row per CTD cast), and a binary variable is 1 on
# a day when any sample is.
average_duplicates <- function(df, daily = FALSE) {
  df <- clear_z_ref_without_z(df)
  if (daily) {
    df <- dplyr::mutate(df, datetime = lubridate::as_datetime(lubridate::as_date(datetime)))
  }
  df |>
    dplyr::summarise(
      observation = if (daily && grepl("_binary_", variable[1])) {
        suppressWarnings(max(observation, na.rm = TRUE))
      } else {
        mean(observation, na.rm = TRUE)
      },
      .by = c(site_id, datetime, variable, z, z_ref)) |>
    dplyr::mutate(observation = ifelse(is.nan(observation) | is.infinite(observation), NA, observation))
}

# Bind the tables VERA's functions return, which type their columns differently (datetime as a
# date, a time or text; z as text or missing): each is converted to the standard columns first.
bind_targets <- function(...) {
  standard <- function(df) {
    if (!"z" %in% names(df)) df$z <- NA_real_
    if (!"z_ref" %in% names(df)) df$z_ref <- NA_character_
    df |>
      dplyr::transmute(site_id = as.character(site_id),
                       datetime = lubridate::as_datetime(datetime),
                       z = as.numeric(z), z_ref = as.character(z_ref),
                       variable = as.character(variable), observation = as.numeric(observation))
  }
  dplyr::bind_rows(lapply(list(...), standard))
}
