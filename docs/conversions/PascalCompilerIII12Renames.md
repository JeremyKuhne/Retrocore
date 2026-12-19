# Apple III Pascal 1.2's Compiler: renames

The declarations of Apple III Pascal 1.2's Compiler that Apple III Pascal 1.1's doesn't have, the two of III 1.1's
renamed here, and the names of the system units' interfaces, for [PascalCompilerIII12.md](PascalCompilerIII12.md)
(PCIII12-5). Every other name is III 1.1's: [PascalCompilerIII11Renames.md](PascalCompilerIII11Renames.md) and
[PascalCompiler13Renames.md](PascalCompiler13Renames.md) list them. The names before are the private named source's.

| Before | Now | What |
| --- | --- | --- |
| `SIMPLEEXPRESSION.SIGNED` | `HasSign` | the expression starts with a sign; III 1.1's `Negated`, which here is the sign's being minus |
| `SIMPLEEXPRESSION.NEGATED` | `Negated` | the sign is minus |
| `IFSTATEMENT.UNUSEDIF` | `UnusedWord` | a word `IfStatement` never uses; III 1.1's `UnusedPair`, two words there |
| `CONSTANT.LONGX` | `LongIndex` | the counter of a negated long integer's words |
| `CSTREALVIEW` | `ValueRealView` | the constant record's variant for a real, beside `ValueStringView` and `ValueSetView` |
| `SYSCOMREC`, `SCWORDS`, `SCLOW`, `ESCAPE` | `CommonArea`, `AreaWords`, `LowByte`, `Escape` | the system's communication area, of which the Compiler reads only word 44's high byte, the escape key |
| `SYSCOMPTR`, `SYSCOM` | `ToCommonArea`, `SystemArea` | the pointer to it, and the system's global that holds it |
| `GFILEWORDS`, `GFILES` | `FileTable`, `SystemFiles` | the system's six standard files, which the Compiler doesn't use |
| `SYSCODE`, `SYSSYM` | `SystemCodeFile`, `SystemTextFile` | the code file the Compiler writes and the source, as the system holds them |
| `WORKCODE`, `WORKSYM` | `WorkCodeFile`, `WorkTextFile` | PASCALCO's copies of them, III 1.1's names for the system's |
| `GOTCODE`, `GOTSYM` | `HaveCodeFile`, `HaveWorkText` | there is a work code file, a work text |
| `WORKVID`, `SYMVID`, `CODEVID`, `VIDWORDS` | `WorkVolume`, `TextVolume`, `CodeVolume`, `VolumeWords` | the work file's, the work text's and the work code file's volumes |
| `WORKTID`, `SYMTID`, `CODETID`, `TIDWORDS`, `TIDSTR` | `WorkName`, `TextName`, `CodeName`, `NameWords`, `LocalName` | their names in their directories, and a name's type |
| `WORKDIR`, `SYMDIR`, `CODEDIR`, `DIRWORDS` | `WorkDirectories`, `TextDirectories`, `CodeDirectories`, `DirectoryWords` | their directories |
| `FILELEVEL` | `FileLevel` | SOS's file level the Compiler opens its files at |
| `PATHNAME`, `FULLTITLE` | `PathName`, `FullTitle` | a title or path as the system's procedures take it |
| `FOPEN.F`, `FTITLE`, `FOPENOLD`, `JUNK` | `FileVariable`, `Title`, `OpenOld`, `Unused` | `OpenFile`'s parameters |
| `SYSP10` to `SYSP30` | `System10` to `System30` | the system's procedures 10 to 30, which the Compiler doesn't call |
| `SCANTITLE`, `FTITLE`, `FPATH`, `FTID`, `FSEGS`, `FKIND` | `ScanTitle`, `Title`, `Path`, `Name`, `Size`, `Kind` | the system's procedure 31, which splits a title, and its parameters |
| `UNUSEDP1`, `UNUSEDP2` | `UnusedOne`, `UnusedTwo` | PASCALCO's parameters, which it doesn't use |
| `INITSEGS`, `UNITSEGS` | `UnitsToStart`, `UnitStartSet` | the used units whose initialization is called, by segment, and their type |
| `USEUNIT.INITSEG` | `StartSegment` | the used unit's segment, when its initialization is called |
| `NOINIT` | `EmptyStartup` | the body just compiled has no code |
| `USESDECLARATION.INUSING` | `AlreadyUsed` | the unit a used interface names is already in `UsedUnits` |
| `SKIPPING` | `Skipping` | COMPOPTI reads through a part `$IFC` leaves out |
| `COMPOPTI.SAVEVAL`, `SAVECONST` | `SavedValue`, `SavedConstant` | `TokenValue` and `TokenConstant` before that part |
| `COMPINIT.LISTROW`, `LISTCOL`, `LISTERR`, `LISTKEY`, `LISTANSW`, `LISTMSG` | `PromptRow`, `PromptColumn`, `ListingError`, `ErrorKey`, `ListingAnswer`, `ErrorMessage` | the listing file's prompt |
| `GETFILES` | `AskForFiles` | asks for the text and the code file, and opens them |
| `GETFILES.CSEGS`, `CHARPOS`, `ANSROW`, `ANSCOL`, `NEWASK`, `CODEMOVED`, `SCANNED`, `CKIND`, `ANSWER`, `OPENTITLE`, `CODETITLE`, `TEXTTITLE` | `CodeSize`, `Position`, `AnswerRow`, `AnswerColumn`, `BlankFirst`, `CodeMoved`, `ScanResult`, `CodeKind`, `Answer`, `OpenTitle`, `CodeTitle`, `TextTitle` | its locals |
| `QUITINIT` | `QuitCompile` | closes the code file and stops the Compiler |
| `OPENED`, `OTITLE`, `OERR`, `OKEY`, `OMSG` | `Opened`, `Title`, `Result`, `Key`, `Message` | whether a file opened, showing SOS's message if not |
| `GETXY`, `SHOWBOX`, `READNAME`, `IOERRMSG`, `DIRINIT` | `GetCursor`, `ShowBox`, `ReadFileName`, `IoErrorMessage`, `StartDirStuff` | DIRSTUFF's procedures 2, 3, 12, 14 and 16 |
| `KEYSET`, `DIRDATA`, `LASTNAME`, `CODENAME` | `KeySet`, `EarlierData`, `LastFileName`, `ForCodeFile` | DIRSTUFF's type and data |
| `DIRPR4` to `DIRPR15` | `Dir4` to `Dir15` | DIRSTUFF's procedures the Compiler doesn't call |
| `SOSTOPAS`, `PASTOSOS`, `SETLEVEL` | `SosToPascal`, `PascalToSos`, `SetFileLevel` | EXTFILEM's procedures 3, 4 and 22 |
| `EXTWORD1`, `EXTPROC2`, `EXTPR5` to `EXTPR21` | `FirstDataWord`, `Ext2`, `Ext5` to `Ext21` | EXTFILEM's data word and the procedures the Compiler doesn't call |
