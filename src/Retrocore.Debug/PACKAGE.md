# Retrocore

The command line of [Retrocore](https://github.com/JeremyKuhne/Retrocore), emulators and modern development tools for
classic computers. It makes, builds and tests assembly projects for machines such as the Apple II, Commodore 64,
BBC Micro, TRS-80 and IBM PC, with an SDK and the machines' documented ROM sources included.

## Start a project

It needs the [.NET 11 SDK](https://dotnet.microsoft.com/download/dotnet/11.0).

```text
dotnet tool install --global KlutzyNinja.Retrocore
retrocore new 6502 adventure --machines apple2,c64,bbc
cd adventure
retrocore build --all
```

Each machine's program, and a disk or tape image to run it from, is in `artifacts`. `retrocore new --list` has the
templates and their machines.

## Commands

| Command | What it does |
| --- | --- |
| `retrocore new`, `retrocore init` | Start a project in a new folder, or in one that is already there |
| `retrocore build` | Build a project's targets |
| `retrocore test` | Run a project's programs on the emulated machines and compare their screens |
| `retrocore media` | List, read and change the files in disk and tape images |
| `retrocore library` | Look after libraries of disks, tapes and cartridges |

## More

- [The SDK's guide](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Sdk.md)
- [The VS Code extension](https://marketplace.visualstudio.com/items?itemName=KlutzyNinja.retrocore), which edits and
  debugs these projects
- [Retrocore Desktop](https://github.com/JeremyKuhne/Retrocore/releases/latest), the emulators as an app
- [Report a problem](https://github.com/JeremyKuhne/Retrocore/issues)
