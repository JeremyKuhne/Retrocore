# Backlog: SOS sources

The SDK has sources for the kernels of SOS 1.3, 1.1 and 1.0, the bootstrap loader, SOS 1.3's drivers and SOS 1.1's, each
byte-identical to Apple's disks, and the debugger maps them where SOS loads them. [Sos.md](../Sos.md) describes them.
What is left:

- **The older drivers**, as builds of the sources there are:

  | Driver | Release | Code bytes | Disks |
  | --- | --- | --- | --- |
  | `.CONSOLE` | 1.00 | 3,988 | SOS 1.0 System Utilities, Business BASIC 1.0 |
  | `.GRAFIX` | 1.00 | 3,958 | Business BASIC 1.0 |

- **The `.PROFILE` driver 1.00** by MicroMagic and Quark, 2,210 bytes, on another Business BASIC disk
  (`Apple3BusBasic.dsk`). It isn't Apple's.
- **SOS 1.0's System Utilities' interpreter** (`Apple3SOS1.0SysUtils.dsk`), 15,107 bytes at `$84FD`: Apple III Pascal's
  with an earlier BIOS. The [source](../conversions/Apple3PascalInterpreter.md) builds the later five.
- **Not found online**: a RAM disk driver from Apple (the 1988 Apple III drivers list has none), On Three's 512K RAM
  disk driver 0.2.0, and `.TCLOCK` 1.01, whose only copy (`ThunderClock.po` on apple3.org) has lost a byte everywhere it
  had a carriage return.

## Rules

- **Labels** are Apple's, from the listings where there are listings; otherwise they say what a thing does, with the
  SOS Device Driver Writer's Guide's names for the standard parts (DIBs, requests).
- **Comments** are our own, never Apple's.
- **Bytes:** every source assembles byte-identically to the disk's file. Where a listing differs from the shipped bytes,
  the bytes win, and the source says where they differ.
