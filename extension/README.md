# Retrocore

Write assembly and BASIC for classic computers, run it on an emulated machine beside your code, and debug it by its
source: breakpoints, stepping, variables, memory and the call stack, through the machine's own ROM.

## What you can do

- **Start a machine** with **Retrocore: Start Machine…**, bare or with a program, disk, tape or cartridge. You need no
  `launch.json`. A machine runs your own ROM files, or ones built from documented source that you can step through.
- **Debug what you wrote.** Start a machine with an assembly source or a BASIC program, or press F5 in a project. Stepping
  goes on into the ROM and, on many machines, the operating system, in their commented sources.
- **See errors as you type** in assembly, with completion, hovers, go to definition and references. Assembly is in
  [Retrocore's syntax](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/NativeAssembly.md), or ca65's, Merlin's or MACRO-10's.
- **Edit BASIC** in the dialects of more than twenty of the machines' BASICs, tokenized files included.
- **Make a project** with **Retrocore: New Project…**, one program built for several machines, and tested in CI with the
  `retrocore` command.
- **Open disk images**, copy files in and out, and keep your disks and tapes in
  [media libraries](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Libraries.md).

## Machines

| Maker | Machines |
| --- | --- |
| Apple | [Apple-1](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Apple1.md), [Apple II family](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Apple2.md), [Apple III](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Apple3.md), [IIgs](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/AppleIIgs.md), [Lisa](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Lisa.md), [Macintosh](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Macintosh.md) |
| Commodore | [PET](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Pet.md), [VIC-20](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Vic20.md), [64](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/C64.md), [128](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/C128.md) |
| Tandy, Dragon | [TRS-80 Model I](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Trs80ModelI.md), [III, 4 and II](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Trs80Model3And2.md), [Model 100](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Trs80Model100.md), [Color Computer](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Coco.md), [Dragon](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Dragon.md), [Tandy 1000](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Tandy1000.md) |
| Atari | [400, 800, XL and XE](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Atari800.md), [ST](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/AtariST.md) |
| IBM | [PC and PC XT](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/IbmPc.md), [PC AT](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/IbmPcAt.md), [PCjr](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Pcjr.md) |
| Sinclair, Amstrad, Acorn | [ZX80 and ZX81](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Zx81.md), [ZX Spectrum](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Spectrum.md), [Amstrad CPC](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/AmstradCpc.md), [BBC Micro](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/BbcMicro.md) |
| Others | [Altair 8800](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Altair8800.md), [IMSAI 8080](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Imsai8080.md), [Sol-20](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Sol.md), [Kaypro](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Kaypro.md), [ColecoVision](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/ColecoVision.md), [Adam](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/ColecoAdam.md), [TI-99/4A](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Ti99.md), [MSX](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Msx.md), [Jupiter Ace](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/JupiterAce.md), [Ohio Scientific 400](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Osi400.md), [Xerox Alto](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/XeroxAlto.md) |

## What it needs

- VS Code 1.140 or later, on Windows, macOS or Linux.
- The **.NET 11 runtime**, for everything but highlighting. If it is missing, the extension offers to install it for
  VS Code alone, or opens [its download page](https://dotnet.microsoft.com/download/dotnet/11.0).

## More

[The guide](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/VSCode.md) covers every feature, launch option and machine.
Report a problem in [the repository](https://github.com/JeremyKuhne/Retrocore/issues).
