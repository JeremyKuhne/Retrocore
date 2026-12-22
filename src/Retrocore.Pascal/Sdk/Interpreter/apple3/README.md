# Apple III Pascal's interpreter

`SOS.INTERP`, the 6502 interpreter that runs Apple III Pascal's p-code under SOS, as Retrocore native assembly. The SOS
System Utilities are a Pascal program, and the same source builds the interpreter on their disk. SOS 1.1's and 1.3's
leave out real numbers and the Compiler's searches. SOS 1.0's have a whole one, older than Pascal 1.0's, that Apple
gives no number: 90 is this source's. Each build assembles byte for byte to the disk's file, up to the length the file's
header gives; the rest of the file's last block is not part of the interpreter.

| Build | `VERSION` | `SYSTEM_UTILITIES` | Origin |
| --- | --- | --- | --- |
| Apple III Pascal 1.0 | 100 | 0 | `$7600` |
| Apple III Pascal 1.1 (the default) | 110 | 0 | `$7300` |
| Apple III Pascal 1.2 | 120 | 0 | `$7200` |
| SOS 1.1's System Utilities | 100 | 1 | `$8300` |
| SOS 1.3's System Utilities | 110 | 1 | `$8300` |
| SOS 1.0's System Utilities | 90 | 0 | `$84EF` |

The origin is where the file's 14-byte header goes, just before the address SOS loads the code at:

```text
Retrocore.Debug --assemble SOS.INTERP.asm SOS.INTERP --origin '$7300'
Retrocore.Debug --assemble SOS.INTERP.asm SOS.INTERP --origin '$7200' --define VERSION=120
```

The output goes on with zeros to `$FFFF`; the interpreter is the header's 14 bytes and the length its last word gives.

`SOS.INTERP.asm` includes the other files, the shared definitions first and then the code in address order: the BIOS,
which turns the p-machine's units into SOS device calls (`BiosVectors.asm` to `AttachedUnits.asm`), the dispatch
tables, `Initialize.asm`, and the fetch, the p-codes and the standard procedures. `ZeroPage.asm` has the p-machine's
registers and `Syscom.asm` SYSCOM; `Pcode.asm`, in the SDK beside it, gives the p-codes' and standard procedures'
numbers. The build of SOS 1.0's utilities takes its BIOS from `Sos10` instead, and its floating point from
`../1.1/RealMath.asm`, Apple Pascal 1.1's.

The p-code handlers are in the `Pcodes` scope and the standard procedures in `StandardProcedures`, named for what
they do as Apple Pascal 1.1's are in `Interpreter/1.1`; each carries its UCSD and Apple names in `Also:` (`ADI`
reaches `Pcodes::AddIntegers`). Where the names came from, and what differs between the releases, is in Retrocore's
`docs/conversions/Apple3PascalInterpreter.md`.
