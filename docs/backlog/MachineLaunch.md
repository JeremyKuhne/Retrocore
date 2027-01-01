# Backlog: choosing and starting a machine

Status: **the agreed parts are built:** Start Machine and its catalog, one [ROM
rule](../Development.md#roms-dumps-or-the-sdks-build) for every machine whose launch takes `roms`, and the machine that
is off ([Devices.md](../Devices.md#a-machine-that-is-off)). Favorites became [machine files](../MachineFiles.md). What is
below are **ideas, not agreed**:

- **Better starter configurations and snippets**, generated from the machine catalog
  ([machines.ts](../../extension/src/machines.ts)): one per machine, without this repository's paths, so a new
  `launch.json` is useful. Today's `initialConfigurations` point at `${workspaceFolder}\artifacts\...`.
- **Choosing the machine from the file being debugged**: a Z80 source to the Model I, an Applesoft or Integer BASIC file
  to a matching Apple II, a quick pick when it cannot tell.
- **A machine setup panel**: a webview form for the whole machine, sharing the catalog and the start flow
  ([startFlow.ts](../../extension/src/startFlow.ts)).
