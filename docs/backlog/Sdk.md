# Backlog: the Retrocore SDK

What is left of the plan for the [Retrocore SDK](../Sdk.md), which builds one project for several machines.

## Publishing

The `retrocore` tool goes on NuGet.org, or any public feed, only once the whole flow has been tried locally from end to
end and works well, and together with the VS Code extension. Until then
[`tools/Publish-LocalFeed.ps1`](../../tools/Publish-LocalFeed.ps1) packs it into a local folder feed. Then:

- **The adventure sample moves to a repository of its own,** with its history. It is ready to: it pins the tool,
  recommends the extension and has its own workflow, and [its README](../../sample/adventure/README.md) lists what else
  changes on the move. This repository's tests then build it at a pinned commit.
- **Generated workflows restore the tool** without a source of the user's own.

## A second major version

Within a major the SDK only adds, so none of this is needed until something has to be removed or renamed:

- The tool and the extension ship the current and the previous major. A project on the previous one builds, with a
  warning that names the next, and one that uses a removed name fails on the current one.
- The new major keeps each old name through `;; Also:` and `Deprecated:`, which both warn already.

## Environments and machines

- **The Model I under TRSDOS** (`trsdos`) and **the Model 4P** and **the Apple II without its Plus** under CP/M (`cpm`)
  refuse to build. The Model I needs a DOS disk in the SDK's list of boot media, and each a memory map read from the
  running system.
- **TRSDOS 1.3 on the Model III.** Its targets build on LDOS 5.1.3 alone, though the [disk tools](../DiskImages.md) now
  write TRSDOS 1.3's file system.
- **TRSDOS 6.0 on the Model 4P** does not show its date prompt on Retrocore's 4P, so the 4P's targets start with 6.2
  (`Model4PDoesNotBootTrsdos60`). No document found says whether a real 4P boots it.
- **Boot media in the user's libraries.** A build looks in the target's `bootImage`, the set's own variable and
  `RETROCORE_CACHE`, but not in the [libraries](../Devices.md#libraries) that Desktop and VS Code show.
- **An image that starts from a template disk** (`image.template`). The schema has it, and every environment refuses it.
- **More SOS drivers.** A target's boot disk has the console's driver alone. The SDK builds Apple's others (RS-232,
  printer, graphics, audio and the rest) from source, and a target was to add them by name.
- **Launching a target with no image** (`"image": false`), by booting to its environment's ready point and loading the
  file as its loader would. It only builds now.
- **The bare Apple III** shows no text until a program loads a character set, so the adventure's `apple3` target builds
  but is not played. It is played under SOS.
- **ProDOS's BASIC form** has the system form's zero page in its map, not yet checked against Applesoft's use of it.

## Headers and languages

- **Generated headers,** where a machine has no entries file or its file covers too little, from the source generator's
  walk of a ROM's exports and their documentation
  ([`RomAssemblyGenerator`](../../src/Retrocore.Generators/RomAssemblyGenerator.cs)).
- **Headers in other dialects.** No test includes the native headers from a ca65 or a Merlin source and compares the
  bytes with a native twin's.
- **Pascal sources.** `kind` takes `asm` and `basic`; Apple Pascal, which has its own [guide](../Pascal.md), was to come
  after BASIC.
- **BASIC's own memory.** The maps do not keep a BASIC program's variables and strings, so a large program can grow into
  the routines it loads, unwatched.

## Building

- **A library for step tools,** `Retrocore.Sdk.Tools`, with the media layer for disk and tape images and the assembler's
  symbols. Nothing gives a step's tool these yet.

## Testing and debugging

- **Transcripts matched character for character** against a console, as the adventure's debug adapter script does. A
  transcript matches rows of the screen now, and only the Apple-1 has a console to read.
- **Memory guard warnings in `retrocore test`.** A play does not fail on them.
- **The memory guard** does not watch an 8088's program, nor a CP/M program on the SoftCard's Z80.

## Undecided

- **Saving the adventure's game,** to disk on the disk targets and to tape or not at all on the Apple-1. The engine now
  says that it can't.
