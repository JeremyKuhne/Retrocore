# Apple Pascal 1.1's Compiler: renames

The declarations of 1.1's Compiler that 1.2's doesn't have, or has in another place or use, for
[PascalCompiler11.md](PascalCompiler11.md) (PC11-4). Every other name is 1.2's:
[PascalCompiler12Renames.md](PascalCompiler12Renames.md) and [PascalCompiler13Renames.md](PascalCompiler13Renames.md)
list them. The names before are the private named source's.

| Before | Now | What |
| --- | --- | --- |
| `CSTFIELDS` | `ValueFields` | `ValueEntry`'s variant of a real and a long integer's words (1.2's `ValueFields` is the string's) |
| `CSTSTRVIEW` | `ValueStringView` | `ValueEntry`'s variant of a string |
| `LEXFIELDS` | `LexicalFields` | the lexical stack entry's variant of its procedure as an identifier |
| `LEXPROCVIEW` | `LexicalRoutineView` | its variant of the procedure as `BODYPART` takes it |
| `DFPROCV` | `BodyRoutine` | that variant's field, a `ViewedRoutine` |
| `PROCIDVIEW` | `RoutineView` | type, a procedure's identifier as `BODYPART` reads it |
| `PVNAME`, `PVLINKS`, `PVTYPE`, `PVNEXT`, `PVKLASS`, `PVLEV`, `PVWORDS`, `PVLOCALLC` | `Name`, `Links`, `ResultType`, `Next`, `ClassAndLevel`, `Level`, `RoutineWords`, `LocalsStart` | `RoutineView`'s fields |
| `PROCVIEWP` | `ViewedRoutine` | type, a pointer to a `RoutineView` |
| `PVNAMET` | `ViewSpelling` | type, `Name`'s, eight characters |
| `PVTYPEP` | `SizePointer` | type, a pointer to a type's first word |
| `UNUSEDDW` | `BaseWord` | `DECLARAT`'s word it uses for its address (1.2's is `Unused`) |
| `ONEWORD` | `WordAsArray` | type, `BaseWord`'s |
| `WITHLC` | `AddressWords` | `WithStatement`'s words for the records' addresses (1.2's, unused, is `Unused`) |
| `RESNEW` | `NewEntry` | `MakeResident`'s new entry (1.2's is `AddResident`'s) |
