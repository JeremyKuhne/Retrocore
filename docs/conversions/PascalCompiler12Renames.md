# Apple Pascal 1.2's Compiler: renames

The declarations of 1.2's Compiler that 1.3's doesn't have, for [PascalCompiler12.md](PascalCompiler12.md) (PC12-4).
Every other name is 1.3's: [PascalCompiler13Renames.md](PascalCompiler13Renames.md) lists them. The names before are
the private named source's; the decompiler's own are given where that source had no other.

| Before | Now | What |
| --- | --- | --- |
| `TITLESTR` (the decompiler's `T87`) | `FileTitle` | type, `STRING[40]` |
| `ALTMODE` (the decompiler's `SYS15`) | `EscapeKey` | the system's global, `CHAR` |
