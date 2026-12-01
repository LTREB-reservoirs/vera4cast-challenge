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

Every configured variable gets the three engine baselines (100 ensemble members, which keeps each
baseline file under the engine's 5 million row limit).

## The variable list

`group_vars` is generated, then edited in the config:

```sh
Rscript challenge/setup/generate_group_vars.R                                # from the v1 list (draft)
Rscript challenge/setup/generate_group_vars.R path/to/inventory_insitu.csv   # from the v2 inventory
```

The draft lists v1's variables and a `_shallowest`/`_deepest` candidate for every variable with
positions. Run it again with the inventory of a real v2 in-situ run, so the derived variables
are the ones the targets have. Rerunning overwrites hand edits between the markers.

## Setting up

Secrets (Settings → Secrets and variables → Actions):

| Secret | What |
|---|---|
| `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY` | the OSN key for `bio230121-bucket01` (main store, scratch and the organizers' submissions folder) |
| `EDI_ACCESS_KEY` | the EDI data portal, for the targets scripts (named in `ci$targets_secrets`; passed from engine v0.2.0-rc.2) |
| `WORKFLOW_TOKEN` | optional, for the update-engine workflow |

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
