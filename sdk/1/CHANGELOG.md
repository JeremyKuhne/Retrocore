# SDK 1 change log

What changes in the SDK's major version 1: its `RC_` defines, its headers, the names they bring in from the ROM sources
they include, and its memory maps. Within a major version the SDK only adds ([Versions of the
SDK](../../docs/backlog/Sdk.md#versions-of-the-sdk)): a name keeps its value, a macro its parameters, and a map keeps
its load and high addresses and frees at least the memory and zero page it did. `SdkCompatibilityTests.SdkOneOnlyAdds`
checks that against [`Baselines/Sdk1.txt`](../../tests/Retrocore.Tests/Baselines/Sdk1.txt): each value name a target's
build defines but the linker's `__BSS_` names, with its historical names, each macro a target's `.inc` headers define,
with its parameters, and each map's addresses, free memory and zero page. A change that adds updates the baseline; a fix
that changes a value or a macro's parameters, or takes memory back, is listed here, under the version of the tool that
carries it, with the reason.

## Unreleased (previews from the local feed)

SDK 1 is not yet published, so nothing here is a promise kept to a released project yet. The baseline was first
recorded on 2026-12-18 with:

- **CPUs:** `cpu.inc` for the 6502 family, the 6809 and the Z80.
- **Machines:** `machine.inc` for the Apple-1, the Apple II family, the Apple III, the PET, the BBC Micro, the TRS-80
  Models I, III and 4, and the Color Computer.
- **Environments:** `bare`, `wozmon`, `dos33`, `prodos`, `sos`, `basic`, `dfs`, `level2`, `trsdos`, `cpm`,
  `colorbasic` and `diskbasic`, each with its `environment.inc` and memory maps.

### Added

- **The Commodore 64:** its `machine.inc`, for `bare` and `basic` targets, and the `basic` environment on it, with
  the `c64` map: a PRG at `$0801` whose BASIC line SYSes the program's entry, the program loaded at `$0810`, on a tape
  and a 1541 disk. `BASIC_START` is `$0801` there; it stays `$0401` on every PET.

### Fixes

- **TRS-80 `machine.inc` in `cpm`:** it now stops the build with an error that says it is not for `cpm`. On the
  Model 4, `cpm` pages the ROM out and uses page zero, so the header's ROM calls are not there; it and the environment's
  header both defined `RETURN`, so the build failed on that duplicate instead. A build that included the machine's
  header alone in `cpm`, which assembled but called a ROM that is not there, now fails too.
