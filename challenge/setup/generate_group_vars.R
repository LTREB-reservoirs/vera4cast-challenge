# Writes the `group_vars` of the Water and Meteorology groups into challenge_configuration.yaml,
# between the "BEGIN GENERATED" and "END GENERATED" lines of each group. Run once, and again
# when the variable list changes; afterwards the config is the place to edit a variable
# (this script overwrites hand edits between the markers).
#
# Usage, from the repository root:
#   Rscript challenge/setup/generate_group_vars.R [inventory_insitu.csv]
#
# Variables: from the Phase 0 inventory of the v2 in-situ targets when given (the
# `summarize_inventory.R` output: duration, variable, kind, ...), else from the v1 targets
# (v1_daily_variables.csv) plus a `_shallowest` and `_deepest` candidate for every variable
# measured at several positions. Inflow and meteorology variables come from the v1 list either
# way (their v2 scripts keep the v1 variables). Only daily (P1D) variables are configured; the
# hourly targets are supporting data.
#
# Names, descriptions and themes: target_metadata.csv, a copy of VERA's variable sheet
# (target_metadata_gsheet of the v1 config, 2026-12-01), which this replaces.

args <- commandArgs(trailingOnly = TRUE)
setup <- "challenge/setup"
config_path <- "challenge_configuration.yaml"

v1 <- readr::read_csv(file.path(setup, "v1_daily_variables.csv"), show_col_types = FALSE)
sheet <- readr::read_csv(file.path(setup, "target_metadata.csv"), show_col_types = FALSE,
                         name_repair = "minimal")
sheet <- tibble::tibble(variable = sheet[[2]], long_name = sheet[[1]], description = sheet[[3]],
                        duration = sheet$duration, theme = tolower(sheet$class)) |>
  dplyr::filter(!is.na(variable), !is.na(long_name), duration %in% "P1D") |>
  dplyr::mutate(theme = dplyr::recode(theme, physcial = "physical")) |>
  dplyr::distinct(variable, .keep_all = TRUE)

# Variables the sheet lacks or names differently.
extra_meta <- tibble::tribble(
  ~variable,                 ~long_name,                                   ~description,                                                                                  ~theme,
  "TotalConc_ugL_sample",    "Total phytoplankton biomass at the EXO depth", "Total phytoplankton biomass (FluoroProbe) at the depth of the EXO sonde (ug/L)",             "biological",
  "TotalConcCM_ugL_sample",  "Total phytoplankton biomass at the chlorophyll maximum", "Total phytoplankton biomass (FluoroProbe) at the depth of the chlorophyll maximum (ug/L)", "biological",
  "MixedAlgaeCM_ugL_sample", "Cryptophyte biomass at the chlorophyll maximum", "Cryptophyte biomass (FluoroProbe) at the depth of the chlorophyll maximum (ug/L)",       "biological",
  "WaterLevel_m_mean",       "Water level",                                 "Daily mean water level: depth of the water column at the deepest point (m)",                    "physical",
  "RDOTemp_C_6",             "Water temperature at the 6 m RDO sensor",     "Daily mean water temperature from the dissolved oxygen sensor at 6 m in Beaverdam Reservoir (C)", "physical",
  "RDOTemp_C_8",             "Water temperature at the 8 m RDO sensor",     "Daily mean water temperature from the dissolved oxygen sensor at 8 m in Beaverdam Reservoir (C)", "physical",
  "RDOTemp_C_13",            "Water temperature at the 13 m RDO sensor",    "Daily mean water temperature from the dissolved oxygen sensor at 13 m in Beaverdam Reservoir (C)", "physical"
)
meta <- dplyr::bind_rows(sheet, dplyr::anti_join(extra_meta, sheet, by = "variable"))

# Water variables -----------------------------------------------------------------
derived <- function(vars) c(paste0(vars, "_shallowest"), paste0(vars, "_deepest"))
if (length(args) >= 1) {
  inventory <- readr::read_csv(args[1], show_col_types = FALSE) |> dplyr::filter(duration == "P1D")
  insitu <- inventory$variable
  source_note <- paste("the Phase 0 inventory", basename(args[1]))
} else {
  insitu_v1 <- dplyr::filter(v1, file == "insitu")
  # Derived variables need a water level (from 2018) and several positions; silica ended in
  # 2014 and the RDO temperatures are each one sensor.
  positioned <- insitu_v1$variable[insitu_v1$n_depth > 0 &
                                     !insitu_v1$variable %in% c("DRSI_mgL_sample", "RDOTemp_C_6",
                                                                "RDOTemp_C_8", "RDOTemp_C_13")]
  insitu <- c(insitu_v1$variable, derived(positioned))
  source_note <- "the v1 targets plus candidate _shallowest/_deepest variables (no inventory yet)"
}
water <- unique(c(insitu, dplyr::filter(v1, file == "inflow")$variable))
meteorology <- dplyr::filter(v1, file == "met")$variable

# One entry ---------------------------------------------------------------------------
describe <- function(variable) {
  base <- sub("_(shallowest|deepest)$", "", variable)
  where <- regmatches(variable, regexpr("(shallowest|deepest)$", variable))
  m <- meta[meta$variable == base, ]
  if (nrow(m) == 0) {
    warning("No metadata for ", variable, "; using its name")
    m <- tibble::tibble(long_name = base, description = base, theme = NA_character_)
  }
  long_name <- gsub("[^A-Za-z0-9]+", "_", trimws(m$long_name[1]))
  long_name <- sub("_+$", "", substr(long_name, 1, 60))
  description <- gsub("\\s+", " ", trimws(m$description[1]))
  if (length(where) == 1) {
    long_name <- paste0(long_name, "_", where)
    description <- paste0(description, if (where == "shallowest")
      ". The sample within 2 m of the surface (z empty)" else
        ". The sample within 2 m of the sediments (z empty)")
  }
  latency <- if (grepl("_sample$", base)) "irregular (manual samples, weekly to monthly)" else "~ 1 day"
  list(duration = "P1D", long_name = long_name, description = description,
       theme = m$theme[1], latency = latency)
}

# `theme`, when given, replaces the sheet's theme for every variable of the group.
entries <- function(vars, max_horizon, theme = NULL) {
  out <- lapply(vars, function(v) {
    e <- describe(v)
    e$max_horizon <- max_horizon
    if (!is.null(theme)) e$theme <- theme
    e[c("duration", "max_horizon", "long_name", "description", "theme", "latency")]
  })
  rlang::set_names(out, vars)
}

# One line per setting, strings double-quoted, so long descriptions are not folded.
as_block <- function(group_vars, indent) {
  quote <- function(x) paste0('"', gsub('"', '\\\\"', x), '"')
  value <- function(x) if (is.numeric(x)) as.character(as.integer(x)) else quote(x)
  pad <- strrep(" ", indent)
  lines <- unlist(lapply(names(group_vars), function(variable) {
    e <- group_vars[[variable]]
    e <- e[!vapply(e, function(x) length(x) == 0 || is.na(x), logical(1))]
    c(paste0(pad, "  ", variable, ":"),
      paste0(pad, "    ", names(e), ": ", vapply(e, value, character(1))))
  }))
  c(paste0(pad, "group_vars:"), lines)
}

replace_block <- function(config, group, lines) {
  begin <- grep(paste0("# BEGIN GENERATED group_vars: ", group), config, fixed = TRUE)
  end <- grep(paste0("# END GENERATED group_vars: ", group), config, fixed = TRUE)
  stopifnot(length(begin) == 1, length(end) == 1, end > begin)
  note <- sub("# BEGIN.*", "", config[begin])
  c(config[seq_len(begin)],
    paste0(note, "# From ", source_note, " and the variable sheet; ", length(lines), " lines."),
    lines, config[end:length(config)])
}

config <- readLines(config_path)
config <- replace_block(config, "Water", as_block(entries(water, 35), indent = 4))
# The longest driver model, cfs (seasonal, 274 days), sets the meteorology horizon; the
# group's baselines forecast 35 days (`args: {horizon: 35}` in the config). The met station's
# variables have a theme of their own, meteorology (the sheet calls them physical).
config <- replace_block(config, "Meteorology",
                        as_block(entries(meteorology, 274, theme = "meteorology"), indent = 4))
writeLines(config, config_path)
message("Water: ", length(water), " variables; Meteorology: ", length(meteorology), " variables.")
