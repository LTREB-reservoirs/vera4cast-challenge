# VERA Forecasting Challenge, version 2

The Virginia Ecoforecast Reservoir Analysis (VERA) Forecasting Challenge, run by the
[challenge-ci](https://github.com/eco4cast/challenge-ci) engine. Participants forecast daily
water quality and meteorology at Falling Creek Reservoir (`fcre`), Beaverdam Reservoir (`bvre`)
and Tunnel Branch (`tubr`), from public git repositories. Version 1 stays in
[LTREB-reservoirs/vera4cast](https://github.com/LTREB-reservoirs/vera4cast) until it retires.

What changes from v1: positions are `z` and `z_ref` (`depth_m` files are refused with a
message), `<variable>_shallowest` and `<variable>_deepest` follow the water level, participants
submit from repositories (registered with the issue form), and the engine's dashboard, catalog
(the `catalog` branch) and baselines (`climatology`, `persistenceRW`, `mean`) replace v1's.

```
challenge_configuration.yaml   every setting (group_vars between the GENERATED markers come from challenge/setup)
sites.csv                      the sites, and which target group (water, meteorology) each is in
challenge/targets/             water_targets.R and meteorology_targets.R, and the functions they use (R/)
challenge/setup/               generate_group_vars.R and its inputs (VERA's variable sheet, the v1 variable list)
challenge/dashboard/           dashboard text, banner and the Learn more page
challenge/images/              catalog and theme thumbnails
challenge/Dockerfile           the engine's image plus what the targets scripts need
registry/forecast_repos.csv    the registered repositories (vera4cast-models-v2 uploads to the bucket)
.github/                       the registration issue form and the triggers of the engine's workflows
```

## Target groups

- **Water**: `challenge/targets/water_targets.R`. The in-situ observations (fcre, bvre) and the
  inflow (tubr) are one group because they share variable names. The functions in
  `challenge/targets/R/` are copies of vera4cast's `targets/target_functions_v2/`; the position
  rules (the 2 m shallowest/deepest rule, `z_ref` empty when `z` is) are in
  `challenge/targets/R/positions.R`. Hourly profiles are published as supporting data
  (`hourly-insitu`).
- **Meteorology**: `challenge/targets/meteorology_targets.R`, the fcre met station. Its
  `max_horizon` (274 days) is the seasonal driver model's; hourly values are supporting data
  (`hourly-met`).

**Weather (supporting data)**: the `weather` stage (`.github/workflows/weather.yaml`, 07:47 and 11:47
UTC) publishes NOAA GEFS from dynamical.org at fcre and bvre, hourly: `gefs-forecast` (each 00 UTC run
of the 35-day forecast, 31 members, one file per `reference_date`) and `gefs-analysis` (one file per
year). The two sites share a GEFS grid cell. Backfill by running the workflow with `from` and `to`, a
few months of runs at a time (each run takes about 15 s and 1 MB).

Every configured variable gets the three engine baselines (100 ensemble members, which keeps each
baseline file under the engine's 5 million row limit).

## The variable list

`group_vars` is generated, then edited in the config:

```sh
Rscript challenge/setup/generate_group_vars.R challenge/setup/inventory_insitu_v2.csv
```

`inventory_insitu_v2.csv` lists the variables of the v2 Water targets from the targets dry run of
2026-12-02 (90 daily variables, and `DRSI_mgL_sample_shallowest`). With no argument the script
falls back to the v1 variables plus a `_shallowest`/`_deepest` candidate for every variable with
positions. Rerunning overwrites hand edits between the markers.

## Setting up

Secrets (Settings → Secrets and variables → Actions):

| Secret | What |
|---|---|
| `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY` | the OSN key for `bio230121-bucket01` (main store, scratch and the organizers' submissions folder) |
| `EDI_ACCESS_KEY` | the EDI data portal, for the targets scripts (named in `ci$targets_secrets`; passed from engine v0.2.0-rc.4) |
| `WORKFLOW_TOKEN` | optional, for the update-engine workflow |

Registration by issue needs the label `register-repo` to exist (`gh label create register-repo`:
GitHub adds a form's label only if it does), and the register trigger to grant `packages: read` next to
`contents: write` and `issues: write` (it pulls the challenge image). If an issue gets no reply, edit it to
run the workflow again; see the template's *Set up registration* for what each failure means.

Then build the image (Actions → challenge-image), turn on GitHub Pages (the `gh-pages` branch),
and check the repository:

```sh
Rscript -e 'challengeci::run_stage()' check
```

Dry-run a targets script locally (it writes to `dry-run/`, nothing to the store):

```sh
DRY_RUN=true EDI_ACCESS_KEY=... Rscript challenge/targets/water_targets.R
```

The pipeline and submissions schedules are commented out while v2 is staged; run them from the
Actions tab.
