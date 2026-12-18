# The adventure sample

An interpreter for Scott Adams adventures, in native 6502 assembly, the first sample of the
[Retrocore SDK plan](../../docs/backlog/Sdk.md#the-first-sample-a-scott-adams-interpreter). It plays games in the
ScottFree `.dat` text format, once [`tools/packer.cs`](tools/packer.cs) has packed them into the engine's own
[format](PackedFormat.md). The interpreter is our own code, written from the format's documented behavior.

It runs on five machines as `bare` targets of its project file, [`retrocore.json`](retrocore.json): the Apple-1 with
32K, the Apple II Plus, the Apple III, the PET 4032 and the BBC Micro model B. Every target assembles the same core,
unchanged, with its machine's platform folder before it, and links Pirate Adventure in, packed by the project's
step. Another target, `apple2-test`, links the test game instead (`TEST_GAME`, in `src/linked-game.s`). The targets
in each machine's own environment follow as the SDK's environments arrive: `apple1-wozmon` builds the Apple-1's
program as Woz Monitor hex to type in and an ACI tape, and `apple2-dos` builds a DOS 3.3 disk whose `HELLO` starts the
engine, which loads Pirate Adventure from the disk as `PIRATE.DAT` (`GAME_LINKED` is 0 there, and
`src/platform/dos33/game.s` loads the game), and `bbc-dfs` builds a DFS disk whose `!BOOT` runs the engine, which
loads the game with OSFILE as `$.PIRATE` (`src/platform/dfs/game.s`). `pet-basic` builds a PRG whose BASIC line
`SYS`es the engine, on a tape that a launch `LOAD`s and `RUN`s; `pet-disk` boots the same program from a 4040 disk,
once the drive's ROMs are found (they are not the SDK's). `apple2-prodos` builds a ProDOS disk, once ProDOS 2.4.3's
disk is found (ProDOS is not the SDK's), whose ProDOS starts the engine as its system file, which reads the game
through the MLI (`src/platform/prodos/`: `start.s`, the `JMP` at its first byte, and `game.s`). The PET links its game in, as the plan has it. The packer writes the game's size beside it, `obj/pirate.inc`, for the
buffer it loads into.

```text
sample/adventure/
  retrocore.json              the project: the core's sources, the steps that pack the games, and the targets
  src/core/                   the engine, which uses no machine's addresses
  src/linked-game.s           the packed game, linked in as Game: Pirate Adventure, or the test game
  src/platform/<family>/      console.s, the machine's screen and keyboard
  src/platform/<environment>/ an environment's own platform files, after the family's: dos33/, dfs/, prodos/ and
                              sos/game.s load the game, sos/console.s replaces the Apple III's console, and
                              prodos/start.s starts the system file
  tools/packer.cs             .dat to the packed format, and the C# reference engine
  games/test.dat              a small test adventure of our own, MIT
  games/test-*.in, *.out      its transcripts: the commands, and what the screen shows
  games/pirate.dat            Pirate Adventure, by Scott and Alexis Adams (not ours: see games/README.md)
  games/pirate-*.in, *.out    its transcripts: one that wins, one that dies
  tests/*.transcript          the openings `dotnet retrocore test` plays on the targets under emulation
  PackedFormat.md             the packed format, and the rules the engines play by
```

| Target | Machine | Console | Loads at |
| --- | --- | --- | --- |
| `apple1` | Apple-1, 32K | the Woz Monitor's ECHO, and the PIA's keyboard | `$0300` |
| `apple1-wozmon` | Apple-1, 32K, as Woz Monitor hex and an ACI tape | the Woz Monitor's ECHO, and the PIA's keyboard | `$0300` |
| `apple2` | Apple II Plus | the Monitor's COUT and GETLN1 | `$6000` |
| `apple2-dos` | Apple II Plus, from a DOS 3.3 disk, the game loaded from `PIRATE.DAT` | the Monitor's COUT and GETLN1 | `$6000` |
| `apple2-prodos` | Apple II Plus, from a ProDOS 2.4.3 disk, the game read from `PIRATE.DAT` | the Monitor's COUT and GETLN1 | `$2000` |
| `apple2-test` | Apple II Plus, the test game | the Monitor's COUT and GETLN1 | `$6000` |
| `apple3` | Apple III | its own text page 1 and keyboard routines | `$2000` |
| `apple3-sos` | Apple III, from a SOS boot disk, the game read from `PIRATE.DAT` | SOS's `.CONSOLE`, through SOS calls | `$2000` |
| `pet` | PET 4032 | the kernal's jump table | `$0800` |
| `pet-basic` | PET 4032, from a TAP tape: `LOAD`, then `RUN` | the kernal's jump table | `$0410` |
| `pet-disk` | PET 4032, from a 4040 disk, with the drive's ROMs | the kernal's jump table | `$0410` |
| `bbc` | BBC Micro model B | the MOS's OSWRCH and OSWORD 0 | `$2000` |
| `bbc-dfs` | BBC Micro model B, from a DFS disk, the game loaded from `$.PIRATE` | the MOS's OSWRCH and OSWORD 0 | `$1900` |

Each bare console includes the SDK's `<machine.inc>` for its machine's names, and takes the screen's width from the
SDK's `RC_SCREEN_COLUMNS`; the `sos` console includes `<environment.inc>` for SOS's calls, and wraps to 40 columns,
as the transcripts do, on SOS's 80-column console. The bare Apple III's console is built but not played under the debugger: a bare program
there shows text once a character set is loaded, which SOS does as it boots. `apple3-sos` plays instead: its console,
`src/platform/sos/console.s`, takes the bare one's place and calls SOS's console driver, and
`src/platform/sos/game.s` reads `PIRATE.DAT` from the boot disk.

## Building and running

The sample is a repository of its own in waiting: it pins the `retrocore` tool in `.config/dotnet-tools.json`, so a
clone of it builds every target with the .NET 11 SDK and a source for the tool's package:

```powershell
dotnet tool restore
dotnet retrocore build --all --allow-missing-media
```

`--allow-missing-media` lets `apple2-prodos` build its program alone where ProDOS 2.4.3's disk is not found (it is not
the SDK's); without it, a target whose image cannot be built fails the build.

`retrocore` is on no public feed yet. `tools/Publish-LocalFeed.ps1 -Update sample/adventure`, run in Retrocore, packs
the tool into a folder feed on this machine, adds it as a NuGet source of your user, and pins the version it packed
here, after which `dotnet tool restore` works as it is (leave that pin out of a commit). Otherwise `dotnet tool
restore` needs a folder that holds `retrocore.0.1.0-dev.nupkg`, the version the sample pins: what `dotnet pack
src/Retrocore.Debug -c Release -o <folder>` makes in Retrocore (a preview build's artifact is another version, which
the pin would have to name). `--add-source <folder>` gives one; a `nuget.config` above the clone whose
`packageSourceMapping` takes `retrocore` from that folder alone is safer, so that no package of that name on nuget.org
stands in for it. Here, inside Retrocore, the Release build serves as well, from this folder:

```powershell
dotnet ../../artifacts/AnyCPU/Release/Retrocore.Debug/net11.0/Retrocore.Debug.dll build --all --allow-missing-media
```

Its own `.github/workflows/build.yml` builds every target and plays the transcripts once the sample is the root of a
repository and the tool is on a source the workflow can restore it from; until the tool is published, its restore
fails unless its restore step adds a source or the repository has a nuget.config that does. In Retrocore, GitHub
runs only the root's workflows. Retrocore's [`fresh-clone.yml`](../../.github/workflows/fresh-clone.yml) workflow,
run by hand, checks that a fresh clone of the sample's files alone restores the tool from a local pack and builds
every target ([`tools/Test-FreshClone.mjs`](../../tools/Test-FreshClone.mjs)).
`.vscode/extensions.json` recommends the Retrocore extension. What changes on the move: the links into Retrocore's `docs/`, `sdk/` and `tools/` here, and into its
`LICENSE` in [games/README.md](games/README.md), become links to Retrocore's repository on GitHub, the repository
gets Retrocore's `LICENSE` (the tools' headers name it), and the Release-build command above goes.

The project's `steps` pack each game with the packer into `obj/` first, printing each part's size, and are skipped
while the packer and the games are unchanged. The build writes each target's binary, debug information and map to
`artifacts/<target>/`. To debug a target, launch it as a `project`:

```jsonc
{
    "type": "retrocore", "request": "launch", "name": "Adventure",
    "project": "${workspaceFolder}/sample/adventure",
    "target": "pet"
}
```

The editor analyzes each source through the target that assembles it, the active one when it does, so the core's
files open with their symbols and with the platform's names that target gives them.

## Testing

Once a build has packed the games, the reference engine plays a transcript and checks it against what the screen
should show:

```powershell
dotnet run tools/packer.cs -- play obj/test.bin games/test-win.in --echo --expect games/test-win.out
```

`play` without `--expect` writes the transcript instead, and without `--echo` leaves the commands out, as the
engine itself writes it. `--columns` sets the screen's width, 40 by default.

`dotnet retrocore test --allow-missing-media` plays the openings in `tests/` on the targets under emulation, with no
window: Pirate Adventure's flat in London and the stairs on every target that plays it, the Apple-1's typed as keys (its
console reads the keyboard itself), and the lighthouse's welcome and its dark cave on `apple2-test`. It skips
`apple2-prodos` without ProDOS 2.4.3. Each transcript is a line typed after `> ` or text the screen must show; see the
SDK's [Testing under emulation](../../docs/backlog/Sdk.md#testing-under-emulation).

[`tools/Test-AdventureDap.mjs`](../../tools/Test-AdventureDap.mjs) plays both of Pirate Adventure's transcripts, the
win from start to finish and the death, on the Apple-1 with 32K, the PET 4032, the Apple II and the BBC Micro, the
win on `apple1-wozmon`, whose hex it checks against what the launch loaded, both on `apple2-dos` and `bbc-dfs`, each
booted from its disk, both on `pet-basic`, from its tape, the win on `pet-disk` (reported as skipped without the 4040's
ROMs), both on `apple2-prodos`, booted from its ProDOS disk (skipped without ProDOS 2.4.3), both on `apple3-sos`,
booted from its SOS disk, and the test game's three on
`apple2-test` alone, under the debug adapter, through project launches, and checks that what the
6502 engine writes matches the transcript's `.out`, character for character. Give target names to play only those,
such as `node tools/Test-AdventureDap.mjs apple1 pet`.

## The platform layer

Everything machine-specific is in a platform folder's `console.s`, which the build assembles before the core, so its
constants are known where the core sizes its buffers. Each provides:

| Name | What it is |
| --- | --- |
| `SCREEN_COLUMNS` | The screen's width; the engine wraps its text a column short of it |
| `TextPointer`, `TablePointer`, `ActionPointer`, `WordPointer` | Four two-byte pointers in zero page |
| `Console::Start` | Sets up the screen and keyboard |
| `Console::Write` | Writes the character in A, `$0A` for a new line; keeps A, X and Y |
| `Console::ReadLine` | Reads a line into `InputLine`, in capitals, ending in 0, at most `INPUT_SIZE - 1` characters; the line typed is shown, and the screen's line ends after it |
| `Console::Clear` | Clears the screen |
| `Console::Pause` | Waits about two seconds |
| `Console::Finish` | Stops at the game's end; it need not return |

`src/linked-game.s` puts the packed game at `Game`, and the project's `entry` is `Engine::Start`. The engine's state
is in the `BSS` section, which it clears itself, from `__BSS_RUN__` and `__BSS_SIZE__`. It clears the console's `BSS`
too, just after `Console::Start` returns, so anything `Console::Start` sets in `BSS` is cleared.

The targets give no linker configuration of their own. The build makes one from the SDK's memory map for each
machine, which places `CODE`, `RODATA` and `BSS` from the map's load address and defines those two symbols, and it
fails if they reach anything the machine keeps ([sdk/1/README.md](../../sdk/1/README.md#memory-maps)).

## Pirate Adventure

Pirate Adventure is Scott and Alexis Adams' game. Its file, `games/pirate.dat`, is in this repository, with
[games/README.md](games/README.md) recording where it is hosted and on what terms, and the reference engine plays it
(`games/pirate-win.in` wins). Every target but `apple2-test` plays it: linked in, or loaded from the target's disk.
