# Apple III Pascal 1.1's Compiler: renames

The declarations of Apple III Pascal 1.1's Compiler that Apple Pascal 1.3's doesn't have, and the five of 1.3's
renamed here, for [PascalCompilerIII11.md](PascalCompilerIII11.md) (PCIII11-5). Every other name is 1.3's:
[PascalCompiler13Renames.md](PascalCompiler13Renames.md) lists them. The names before are the private named
source's.

| Before | Now | What |
| --- | --- | --- |
| `SEGREC.SEGNUM`, `SEGINFO.INFOSEGNUM`, `SEGINFOREC.SINFONUM` | `NumberOfSegment` | a segment's number in the segment dictionary's records; 1.3's `Number`, which is the segment `NUMBER`'s name to the Compiler |
| `USERLABEL.LABVAL` | `LabelNumber` | a label's number; 1.3's `Number`, likewise (`LabelValue` is a local's name in `CASESTAT`) |
| `ALTMODE` | `EscapeKey` | the system's escape key, 1.2's name |
| `SYSGAP`, `GAPWORDS` | `SystemGap`, `GapWords` | the system's 215 words between `EscapeKey` and `PowersOfTen`, which the Compiler doesn't use, and their type |
| `IPOT`, `IPOTARR` | `PowersOfTen`, `PowerTable` | the system's powers of ten, and their type |
| `XLATEDEV` | `TranslateDevice` | EXTFILEM's procedure 3: a SOS device's name as its Pascal unit |
| `EXTWORD1`, `EXTPROC2` | `FirstDataWord`, `SecondRoutine` | EXTFILEM's data word and procedure 2, which the Compiler doesn't use |
| `TARGET` | `TargetApple` | the Apple the code is for, 3 or 2 |
| `FILESIZE`, `NILFILESIZE` | `FileWords`, `UntypedWords` | a file variable's words before its window, and an untyped file's, by `TargetApple` |
| `UNITSUMS`, `UNITSUMARR` | `UnitSums`, `UnitSumBytes` | each segment's used unit's check, its name's letters summed, and their type |
| `NAMEX` | `NameLetter` | `UseUnit`'s local: a letter of the unit's name |
| `SWAPLESS` | `SwapLess` | `$S-`: COMPOPTI stays resident too |
| `RESOPTIONS` | `KeepOptionsResident` | `KeepRoutineResident`'s procedure for COMPOPTI |
| `CONDTOP`, `CONDSTK`, `CONDSTATES` | `CondDepth`, `CondStates`, `NestedConds` | the `$IFC` nesting's top, its states, and their type |
| `CTVARS` | `CondTree` | the compile-time variables, a tree by name |
| `INOPTION` | `InOption` | scanning an option's tokens |
| `CTVAR`, `CTVARP`, `CVNAMET` | `CondVariable`, `ToCondVariable`, `CondSpelling` | a compile-time variable, in an identifier's words, its pointer and its name's type |
| `CVNAME`, `CVRLINK`, `CVLLINK`, `CVUNUSED`, `CVVALUE`, `CVREST` | `Name`, `Right`, `Left`, `Unused`, `Value`, `Rest` | `CondVariable`'s fields, and the same in the views below (`CR`, `CRR`, `CL` for `CV`) |
| `CTVARR`, `CTVARRP`, `CTVARRR`, `CTVARRRP`, `CRRNAMET` | `RightVar`, `ToRightVar`, `RightRightVar`, `ToRightRightVar`, `LeafSpelling` | the variables one and two `Right`s down, as the code that builds the tree sees them |
| `CTVARL`, `CTVARLP` | `LeftVar`, `ToLeftVar` | the variable `Left` reaches |
| `CTRRRP`, `CTRRLP`, `CTRLP`, `CTLRP`, `CTLLP` | `LinkRRR`, `LinkRRL`, `LinkRL`, `LinkLR`, `LinkLL` | those views' links, which the code only sets to NIL |
| `INITCOND` | `StartConditions` | COMPINIT's: no `$IFC` open, and APPLE, FALSE and TRUE |
| `CONDPUSH`, `CPSTATE`; `CONDPOP` | `PushCond`, `State`; `PopCond` | COMPOPTI's procedures for the nesting |
| `OPTWORD`, `WORDCH`, `OWORD`, `OWLEN`, `OWPOS`, `OWEND` | `ReadOptionWord`, `Letter`, `Spelled`, `WordLength`, `Place`, `ResumeAt` | COMPOPTI's: an option's word as its letter |
| `SETCVAR`, `SETNAME`, `SETVAL`, `SETERR`, `SETNODE`, `CANENTER` | `SetVariable`, `NewName`, `NewValue`, `ReportError`, `Visited`, `CanEnter` | COMPOPTI's: sets a compile-time variable, entering it if new |
| `SETCNAME`, `SETCVAL` | `SetcName`, `SetcValue` | `$SETC`'s variable and value |
| `CTVALOF`, `LOOKNAME`, `LOOKNODE` | `ValueOfVariable`, `SoughtName`, `Visited` | COMPOPTI's: a compile-time variable's value |
| `CTEXPR`, `EXPRVAL`, `RELOPER` | `CondExpression`, `ExpressionValue`, `RelOperator` | `$IFC`'s expression |
| `CTSIMPLE`, `SIMPVAL`, `NEGATED`, `SIMPOP` | `CondSimple`, `SumValue`, `IsNegated`, `AddOperator` | its simple expression |
| `CTTERM`, `TERMVAL`, `TERMOP` | `CondTerm`, `TermValue`, `MulOperator` | its term |
| `CTFACTOR`, `CTVALUE` | `CondFactor`, `CondValue` | its factor, and the value of an option's whole expression |
| `OPTENDCH`, `OSTART` | `EndCharacter`, `NameStart` | `EndOptions`'s parameter; `ScanOptionName`'s local |
| `PUTNUM`, `PNUM`, `PNCOL`, `PNSTARTED`, `PNDIGIT`, `PNPOWER` | `PutNumber`, `Shown`, `Column`, `Started`, `DigitCharacter`, `Power` | `WriteListingLine`'s: a number into the listing's line |
| `LINDENT` | `Indent` | `WriteListingLine`'s local: the line's indent |
| `STRLVP`, `STRBUF` | `UnusedConstant`, `ScannedChars` | `ScanString`'s parameter, and its buffer (1.3's `Characters`, whose first 8 letters are `Character`'s here) |
| `STDPARM2`, `SP2NEXTP` | `SecondFormal`, `NoThirdFormal` | STRTONUM's second parameter, and its `Next` |
| `NSPARM2` to `NSPARM5`, `NSPARM2P` to `NSPARM5P`, `NS5NEXTP` | `SecondNumFormal` to `FifthNumFormal`, `ToSecondNumFormal` to `ToFifthNumFormal`, `NoSixthNumFormal` | NUMTOSTR's second to fifth parameters, their pointers, and the fifth's `Next` |
| `SP2HEAD` ... `NS5PAD` | `Head`, `DataType`, `Next`, `Class`, `Padding` | those parameters' fields, as `FormalEntry`'s |
| `SPNEXTV` | `NextNumFormal` | `FormalEntry`'s `Next` as NUMTOSTR's second parameter |
| `PROCIDVIEW`, `PROCVIEWP`, `PVNAMET`, `PVTYPEP` | `RoutineView`, `ToRoutineView`, `ViewSpelling`, `ResultSizePointer` | a routine's identifier as `BODYPART` takes it |
| `PVNAME`, `PVLINKS`, `PVTYPE`, `PVNEXT`, `PVKLASS`, `PVLEV`, `PVWORDS`, `PVLOCALLC` | `Name`, `Links`, `DataType`, `Next`, `ClassAndLevel`, `RoutineLevel`, `RoutineWords`, `LocalsStart` | its fields |
| `DFPROCV` | `RoutineAsView` | `LexicalEntry`'s routine as a `RoutineView` |
| `CSTSTRVIEW` | `ValueStringView` | `ValueEntry`'s variant 1 |
| `WORDS2C`, `WORDS6`, `WORDS6B` | `TwoLastWords`, `SixSpareWords`, `SixMoreWords` | spare words' types |
| `UNUSEDIF`; `UNUSEDCP`, `UNUSEDCQ`, `UNUSEDTM`, `UNUSEDSTP` | `UnusedPair`; `Unused` | locals no code uses |
| `INITSLOT`, `SEGNUMB` | `ClearedSlot`, `EachSegment` | COMPINIT's local, the slot `SetGlobals` clears; `EmitUnitCode`'s segment |
