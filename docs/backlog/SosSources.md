# Backlog: SOS sources

The SDK has sources for SOS 1.3's kernel, the bootstrap loader and the 1.30-era drivers, each byte-identical to Apple's
disks, and the debugger maps them where SOS loads them. [Sos.md](../Sos.md) describes them. What is left:

- **SOS 1.1's kernel**, as a build of the same source. The System Demo, the SOS 1.1 System Utilities and the
  Pascal 1.0 disks have it, in three builds. SOS 1.0's is on its System Utilities disk. There was no 1.2.
- **The older drivers**, as builds of the sources there are:

  | Driver | Release | Code bytes | Disks |
  | --- | --- | --- | --- |
  | `.CONSOLE` | 1.12 | 3,974 | System Demo, SOS 1.1 System Utilities, Business BASIC 1.1, Pascal 1.0 |
  | `.CONSOLE` | 1.00 | 3,988 | SOS 1.0 System Utilities, Business BASIC 1.0 |
  | `.GRAFIX` | 1.10 | 4,508 | System Demo, Business BASIC 1.1, Pascal 1.0 |
  | `.GRAFIX` | 1.00 | 3,958 | Business BASIC 1.0 |
  | `.RS232` | 1.01 | 1,884 | System Demo, Business BASIC 1.1 |
  | `.FMTD1` | 1.10 and 1.00 | 1,188 | SOS 1.1 and 1.0 System Utilities |
  | `.PRINTER`, serial | 1.00 | 720 | Business BASIC 1.0 |
  | `.SILENTYPE` | 1.00 | 3,676 | Business BASIC 1.0 |

- **Apple's Thunderclock driver**, `.TCLOCK` 1.30, from `TCLOCK.DRIVER` on the REVISION.A01 disk.
- **Apple's programs that run as `SOS.INTERP`**: the Pascal III interpreters and the System Utilities.
- **Not found online**: a RAM disk driver from Apple (the 1988 Apple III drivers list has none), and On Three's 512K RAM
  disk driver 0.2.0.

## Rules

- **Labels** are Apple's, from the listings where there are listings; otherwise they say what a thing does, with the
  SOS Device Driver Writer's Guide's names for the standard parts (DIBs, requests).
- **Comments** are our own, never Apple's.
- **Bytes:** every source assembles byte-identically to the disk's file. Where a listing differs from the shipped bytes,
  the bytes win, and the source says where they differ.
