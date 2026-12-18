# Apple Pascal 1.0's Compiler: renames

The declarations of 1.0's Compiler that 1.1's doesn't have, or has as a segment of its own, for
[PascalCompiler10.md](PascalCompiler10.md) (PC10-4). Every other name is 1.1's:
[PascalCompiler11Renames.md](PascalCompiler11Renames.md), [PascalCompiler12Renames.md](PascalCompiler12Renames.md)
and [PascalCompiler13Renames.md](PascalCompiler13Renames.md) list them. The names before are the private named
source's.

| Before | Now | What |
| --- | --- | --- |
| `STATEMENT` | `Statement` | `BODYPART`'s procedure that compiles a statement (1.1's segment `STATEMEN`) |
| `CASESTATEMENT` | `CaseStatement` | `Statement`'s procedure for CASE (1.1's segment `CASESTAT`) |
| `FORSTATEMENT` | `ForStatement` | `Statement`'s procedure for FOR (1.1's segment `FORSTATE`) |
| `NOSWAP` | `NoSwapping` | `$S-`, or memory enough: don't swap; 1.1's `Swapping` the other way round |
| `SEPUNIT` | `InSeparateUnit` | compiling a `SEPARATE UNIT` |
| `USESEPRT` | `UsesSeparate` | the unit being used is a separate one, of kind 4 |
| `OTHERWSY` | `KeywordSeparateToken` | token 54, `SEPARATE` (1.1's `CaseElseToken`, which 1.1 doesn't read) |
| `LIBLIST` | `Libraries` | the list of libraries the program's units are used from |
| `LIBP` | `LibraryReference` | type, a pointer to a `LibraryItem` |
| `LIBENTRY` | `LibraryItem` | type, a library and the segments used from it |
| `LNAME`, `LNEXT`, `LSEGS` | `Title`, `Next`, `UsedSegments` | `LibraryItem`'s fields |
| `LIBTITLE` | `LibraryTitle` | type, a library's file name, 24 characters |
| `NEWLIB` | `EnterLibrary` | `DeclareUses`'s procedure that enters `LibraryName` in `Libraries` |
| `NEWENTRY`, `NAMEPOS`, `NAMELEN` | `Entry`, `NameStart`, `NameLength` | `EnterLibrary`'s locals |
| `FISPACKD` | `OffsetFlag` | `SymbolEntry`'s word 10 seen as a BOOLEAN |
| `SYSFILES` | `SystemFiles` | type, the system's globals before `WorkCodeFile` seen as pointers to files |
| `DIGNO` | `Digit` | `NextToken`'s local, unused |
| `STFSTVIEW`, `SZFRM2` | `TypeListView`, `HeadOfLists` | `TypeEntry`'s view whose words 2 and 3 are a record's `FirstField` and the `LastConstant`: 1.1's `TypeFileView` holds `ComponentType` there |
