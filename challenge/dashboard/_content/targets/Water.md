Daily observations from the two reservoirs, Falling Creek Reservoir (`fcre`) and Beaverdam
Reservoir (`bvre`), and from Tunnel Branch (`tubr`), the stream flowing into Falling Creek:
water temperature, dissolved oxygen, chlorophyll-a and phytoplankton, nutrients, metals,
dissolved gases and fluxes, Secchi depth, water level, and the inflow's discharge and chemistry.
High-frequency sensors report daily; manually sampled variables (`_sample`) are measured weekly
to monthly.

**Positions.** A variable measured at several depths has a row per position: `z` is the position
in metres and `z_ref` says what it is measured from, `depth_m` (down from the surface, used for
samples and the EXO sondes) or `height_m` (up from the sediments, used for the temperature and
oxygen strings, whose sensors stay at a fixed height while the water level changes). A forecast
gives `z` and `z_ref` exactly as the targets do. A variable with no position (Secchi depth,
thermocline depth, water level, the fluxes and the inflow) leaves both empty.

**Shallowest and deepest.** `<variable>_shallowest` and `<variable>_deepest` follow the water as
its level changes: each day, the sample within 2 m of the surface, or of the sediments, found
with that day's water level. They have no position (`z` and `z_ref` empty). For dissolved oxygen
the shallowest value is the EXO sonde's; for temperature, the temperature string's.

Hourly temperature and oxygen profiles are published as supporting data (see the Data page);
they are not forecast or scored.
