# Microsoft 6502 BASIC

`m6502.asm` is Microsoft's BASIC 1.1 6502 source from
[microsoft/BASIC-M6502](https://github.com/microsoft/BASIC-M6502), retained unchanged. Its LF-normalized SHA-256 is
`F3EC99C91DEDB8EB3441DED866F45797BB3E03ED26567A253E24CECF23CD63AC`.
The native shared `MsBasic.*.asm` modules are derived from this MIT-licensed source; the original `LICENSE` is kept
beside it.

The Applesoft and Commodore PET MACRO-10 overlays refer to this shared base. Apple's native `AppleSoft.asm`
includes floating-point and interpreter code from the `MsBasic.*.asm` modules here; Apple-specific I/O,
graphics and command code remains under `AppleSoft`.

The repository keeps this folder in `src/Retrocore.Basic/Roms`; the SDK ships it as `Sdk/Roms/Microsoft6502Basic`,
beside `Sdk/Roms/Apple2` and `Sdk/Roms/Commodore`. The debug host and editor resolve both layouts. The overlays name
the repository path and use the SDK's shared folder when shipped. Applesoft's native includes use the SDK-relative
path, `../../Microsoft6502Basic`, so the shipped listing also assembles with a plain file resolver. When using
`FileAssemblySourceResolver` directly on the repository's native root, add a path two folders below
`src/Retrocore.Basic/Roms`, such as `Microsoft6502Basic/AppleSoft` (it need not exist), to
`AssemblyOptions.IncludePaths`.

`MsBasic.Switches.asm` defines common Microsoft configuration values. `REALIO` defaults to 4 for Apple;
Commodore selects 3. Native modules require integer arrays, five-byte floating point and long errors.
`TIME` is only partially wired: `MsBasic.FloatOutput.asm`, used by Applesoft, passes it to the time-output
code and table; the PET floating-point composition supplies those choices directly. It does not enable or
disable clock support throughout the interpreter. `EXTIO` and `DISKO` are legacy configuration metadata in
the native sources and do not select code. Changing any of these three values is not a way to build a fully
different I/O configuration; platform modules and the interpreter macro arguments make those choices.
The shipped Applesoft root requires `TIME=0`, `EXTIO=0` and `DISKO=0`; each PET BASIC root requires
`TIME=1`, `EXTIO=1` and `DISKO=1`. The roots assert these values and reject alternate overrides rather
than silently implying a different configuration. Those assertions do not apply to a custom root:
it can supply its own values and independently compose the appropriate clock, channel, disk and
time-output macros.

The math modules put their routines in two scopes, `Float` and `Functions`, and the statement modules their handlers in
`Statements`, which `MsBasic.Families.asm` declares;
each module includes it, and only the first inclusion declares them. `MsBasic.FloatConstants.asm` defines macros for
the five-byte `ADDITIONAL_PRECISION = 1` constants and polynomial tables shared by Applesoft and all three PET BASIC
versions. A native variant can emit each block where its ROM needs it. `MsBasic.AdditionCore.asm` supplies
addition, normalization and shifting. `MsBasic.Logarithm.asm` provides the shared `Functions::Log` routine, which
must immediately precede `Float::MultiplyPacked` because it falls through to that routine.
`MsBasic.ArithmeticCore.asm` supplies multiplication and division,
including the short zero-result branch used by PET BASIC 1; `MsBasic.MovementCore.asm` supplies the movement and
rounding routines. `MsBasic.ConversionCore.asm` supplies sign, comparison and integer conversion;
`MsBasic.DecimalInputCore.asm` supplies decimal input with either exponent limit;
`MsBasic.OutputCore.asm` supplies decimal output with either positive-sign convention; and
`MsBasic.TranscendentalCore.asm` provides power, exponential, polynomial evaluation and trigonometric routines.
`MsBasic.RandomCore.asm` provides the random-number generator, including the PET timer-seeding variant.

The interpreter modules also retain each variant's original bytes:

| Module | Selection |
| --- | --- |
| `MsBasic.ArrayMultiplication.asm` | Shared unsigned array multiplication, with no switches. |
| `MsBasic.Arrays.asm` | Array lookup and allocation, selecting existing-array support, allocation-counter initialization and the early offset bug independently. |
| `MsBasic.Assignment.asm` | `AssignmentStart` supplies LET and the `INPCOM` entry. `StringAssignment` selects optional platform hooks for a disk-status source and linked-string collection. |
| `MsBasic.CharacterReader.asm` | The uppercase-letter test and `CharacterReader` template. The latter takes seed byte `$59` for BASIC 1, `$58` for Applesoft, BASIC 2/4 and the VIC-20; startup copies only the first four seed bytes. |
| `MsBasic.ExpressionCore.asm` | `ExpressionCore 1` carries a `PushSignedFac` return address across a page, as BASIC 4 does; Applesoft, BASIC 1/2 and the VIC-20 use `0`. |
| `MsBasic.OperandEvaluation.asm` | Shared operand and function dispatch, with independent choices for the PI token and Boolean or signed 16-bit logical operators. |
| `MsBasic.VariableInput.asm` | Shared READ and GET/INPUT variable processing, with independent buffer, channel, character-mask and retry choices. |
| `MsBasic.VariableLookup.asm` | Variable-name parsing and scalar lookup, with independent choices for reserved names, zero storage, caller checks and linked-array fixups. |
| `MsBasic.Dim.asm` | Shared comma-separated DIM statement entry before each variant's variable lookup. |
| `MsBasic.Lister.asm` | Shared LIST range parsing, line walking and token expansion, with independently selected vendor and revision behaviors. |
| `MsBasic.Print.asm` | Shared PRINT expression and separator dispatch, retaining each variant's carry and numeric-output behavior. |
| `MsBasic.StringOutput.asm` | Shared output of quote- or zero-terminated text and descriptor-addressed strings. |
| `MsBasic.StringConversion.asm` | Shared STR$ and output-buffer-to-string entries. |
| `MsBasic.StringConcatenation.asm` | Concatenation, backward string moves and temporary release, independently selecting linked or unlinked release. |
| `MsBasic.StringGarbageCollection.asm` | Classic repeated-scan collector with independent descriptor-pointer and array-step choices. |
| `MsBasic.StringStorage.asm` | Shared literal scanning and temporary descriptors, with independent buffer-page and FAC-overflow choices. |
| `MsBasic.StringStorage.Classic.asm`, `MsBasic.StringStorage.Linked.asm` | Select the classic allocator or BASIC 4's linked-string allocator; the collectors remain platform-specific. |
| `MsBasic.For.asm` | Shared FOR frame setup falls through to the platform's next-statement entry. |
| `MsBasic.IntegerConversion.asm` | Shared subscript and signed-integer conversion independently selects the evaluator and type check. The boundary prefix must immediately precede the routine: its fifth comparison byte is the next instruction's opcode, except where `fifthByte` gives the constant a zero fifth byte of its own (the VIC-20). |
| `MsBasic.LineNumber.asm` | Shared decimal line-number parsing accepts values below 64000. |
| `MsBasic.LineSearch.asm` | Shared linked-program search returns the matching line or insertion point. |
| `MsBasic.MemoryAccess.asm` | `AddressConversion` selects negative-address rejection; `PeekFunction` independently selects address preservation, save order, ROM guarding and padding; `WaitStatement` takes the omitted-mask branch target. |
| `MsBasic.MemoryManagement.asm` | `MemoryManagement` takes the stack reserve: `$36` for Applesoft and BASIC 1 at its default of 19 levels, `$3E` for BASIC 2/4 and the VIC-20. BASIC 1 calculates it as `2*STACK_LEVELS+3*ADDITIONAL_PRECISION+13`; the macro asserts the required contiguous page-zero scratch layout. |
| `MsBasic.Next.asm` | Applesoft and BASIC 1 count through the FOR frame; BASIC 2/4 and the VIC-20 calculate its offsets. The caller also supplies the platform's next-statement entry. |
| `MsBasic.OperatorTable.asm` | Applesoft uses `OperatorEntries 1, 1, OROP1`; PET uses `OperatorEntries 0, 0, ANDOP`. Power/negation and NOT precedences are independent. |
| `MsBasic.ProgramTransfers.asm` | Shared RESTORE, STOP, CONT, RUN, GOSUB, GOTO and RETURN entries. The caller selects direct-mode detection, output suppression, the next-statement target, RETURN's FOR-pointer byte and optional POP handling independently. |
| `MsBasic.ProgramReset.asm` | Shared NEW, CLEAR, NULL, stack reset and text-pointer setup; independent choices preserve platform side effects and BASIC 1's original or revised stack reset. |
| `MsBasic.Relational.asm` | Shared numeric and string comparisons; Applesoft uses `$01` for true, PET uses `$FF`. |
| `MsBasic.SimpleFunctions.asm` | Shared FRE, POS and integer-to-floating-point entries; `SimpleFunctions 1` retains Applesoft's extra carry set, PET uses `0`. |
| `MsBasic.StatementFlow.asm` | Shared DATA/REM scanning and IF/ON dispatch; the scanner independently selects BASIC 1's quote-branch order and Applesoft's POP unwind entry. |
| `MsBasic.StringFunctions.asm` | Shared CHR$, slicing, LEN, ASC, byte conversion and VAL, with independent choices for slice errors, preamble return, LEN/ASC dispatch and VAL's terminator. |
| `MsBasic.UserFunctions.asm` | `UserFunctions 1` retains BASIC 1's low-byte undefined-function check; Applesoft, BASIC 2/4 and the VIC-20 use the corrected high-byte check (`0`). |

The memory-access macros use these settings (PEEK's arguments are address preservation, high-byte-first save,
ROM guard and padding):

| Variant | `AddressConversion` | `PeekFunction` | Omitted WAIT mask |
| --- | --- | --- | --- |
| Applesoft | `0` | `1, 0, 0, 0` | `STORDO` (Microsoft's ZSTORDO) |
| PET BASIC 1 | `1` | `0, 1, 1, 0` | `STORDO` |
| PET BASIC 2 | `1` | `1, 1, 0, 1` | `WaitHiddenMessage`, its hidden-message extension (Microsoft's ZSTORD) |
| PET BASIC 4 | `1` | `1, 1, 0, 0` | `STORDO` |
| VIC-20 | `1` | `1, 1, 0, 0` | `STORDO` |

`StringFunctions` takes the zero-slice check, indirect preamble return, shared LEN/ASC jump and VAL terminator
choices in that order. Applesoft uses `1, 0, 0, 0`; PET BASIC 1 uses `1, 1, 1, 0`, BASIC 2 uses `0, 0, 0, 0`,
and BASIC 4 and the VIC-20 use `0, 0, 0, 1`.

`StringStorage` takes the input-buffer page and whether to clear `FACOV`: Applesoft uses `2, 0`, PET BASIC 1
uses `0, 0`, and BASIC 2/4 and the VIC-20 use `2, 1`. Follow it with `StringAllocation 1` for BASIC 4's linked
allocator, or `0` for the other variants.

After the matching collector, `StringConcatenation 0` emits `CAT` through `FRETMS` for Applesoft and PET
BASIC 1/2; BASIC 4 uses `StringConcatenation 1` and supplies its `FindStringLink` (STRADJ) link helper. Follow either with
the variant's `StringFunctions` invocation. The linked-release switch is independent of allocator and
collector selection, but those choices must agree on the representation used by the running interpreter.
The macro requires the workspace (`MsBasic.Layouts.asm`'s `DESCRIPTOR_SIZE` and the vendor's equates) and the
error and evaluator entries the other shared modules define.

`PrintItems` takes the TAB handler and independent choices for clearing carry before SPC and comma, and for
printing a separate trailing space after numbers. Applesoft uses `PrintTabOrSpace`,
then `1, 1, 0`; PET BASIC 1 uses `PrintTabOrSpace, 0, 0, 1`, and BASIC 2/4 and the VIC-20 use
`PrintTabOrSpace, 1, 0, 1`.

The program-reset macros take the independent side effects documented in the source:

| Variant | `ProgramReset` | `ClearStorage` | `ExecutionReset` | `StopAndContinue` |
| --- | --- | --- | --- | --- |
| Applesoft | `1, 1, 0, 1` | `0, 0` | `0, 0, $F8` | `1, 0` |
| PET BASIC 1 original | `0, 0, 0, 0` | `1, 0` | `1, 0, $FC` | `0, 1` |
| PET BASIC 1 revised | `0, 0, 0, 0` | `1, 0` | `0, 1, $FE` | `0, 1` |
| PET BASIC 2 | `0, 0, 1, 1` | `1, 0` | `0, 0, $FA` | `1, 1` |
| PET BASIC 4 | `0, 0, 1, 1` | `1, 1` | `0, 0, $FA` | `1, 0` |
| VIC-20 | `0, 0, 1, 1` | `2, 0` | `0, 0, $FA` | `1, 0, KernalTestStopKey` |

PET BASIC 1 also retains `NullStatement 10` even though its reserved-word table has no NULL token. Its
increment-before-comparison accepts values 0 through 8 and, through byte wraparound, 255.

### The VIC-20's choices

The [VIC-20's root](../../../Retrocore.Machines.Commodore/Roms/Vic20/Basic.asm) passes these optional parameters,
which the PET and Applesoft builds leave out (or give their earlier values), so that their code is unchanged:

| Macro | Parameter | VIC-20 | Effect |
| --- | --- | --- | --- |
| `IntegerConversionBoundary` | `fifthByte` | 1 | Give the packed -32768 a zero fifth byte of its own, so exact -32768 compares equal. |
| `IntegerConversion` | `wordResult` | 1 | Begin with `FacToSignedWord`, the float-to-integer routine for machine code, after the five-byte boundary. |
| `ListTokens` | `vector` | `ListTokenVector` | The RAM vector `LIST`'s token check jumps through first. |
| `NextEntries` | `jumpToError` | 1 | Report NEXT WITHOUT FOR by a jump to `ReportError`, since its error number is not 0. |
| `OperandEvaluation` | `vector` | `OperandVector` | The RAM vector the operand evaluator jumps through first. |
| `OperandEvaluation` | `farVariable` | 1 | Reach `EvaluateVariable` with a JMP rather than a branch. |
| `IntegerVariableValue` | `keepX` | 1 | Test the integer flag with `BIT`, keeping X. |
| `DecimalOutput` | `keepY` | 1 | Format a line number from the caller's Y of 0, without the space for its sign. |
| `ClearStorage` | `closeFiles` | 2 | Close the files before resetting the strings, with an entry after the call. |
| `StopAndContinue` | `stopTest` | `KernalTestStopKey` | BASIC's own `CheckStop`, which calls the kernal's test and falls into `STOP`. |
| `RunStatement` | `setMessages` | `KernalSetMessages` | Turn the kernal's messages off while the program runs. |
| `GosubAndGoto` | `wholeLineCompare` | 1 | Compare whole line numbers to decide whether `GOTO` searches on from the current line. |
| `RandomRoutine` | `useTimers` | 2 | Seed `RND(0)` from the VIA the kernal's `KernalIoBase` names, with five-byte constants. |
| `SimpleFunctions` | `cursorRead` | `KernalPlot` | `POS` reads the cursor's column through the kernal's `KernalPlot`. |
| `VariableInput` | `space` | 1 | `READ`'s search finds a `DATA` after spaces. |

The [64's root](../../../Retrocore.Machines.Commodore/Roms/C64/Basic.asm) passes the VIC-20's, with `ListLines`'
`resume` (where `LIST` ends) as `ReadyThroughErrorVector`, which goes to READY through the error vector at `$0300`, and
two more:

| Macro | Parameter | 64 | Effect |
| --- | --- | --- | --- |
| `ExponentialRoutine` | `continuation` | `$E000` (through `CONTINUATION_ORIGIN`) | `EXP` jumps across the gap between the BASIC chip, which ends inside it, and the kernal chip, where its rest is. |
| `StopAndContinue` | `ready` | `ReadyThroughErrorVector` | The program's end goes to READY through the error vector at `$0300`. |

### BASIC 1's independent choices

The [BASIC 1 root](../../../Retrocore.Machines.Commodore/Roms/Basic/Basic1.asm) gives each choice below an
overridable `.ifndef` default. Supply symbols before including the root, or pass their values to the named
macro parameters when composing another variant. Values are 0 or 1 unless stated otherwise. The existing
workspace switches are documented in `Commodore.Equates.asm`; the root also uses `LOCAL_TERMINAL_POSITION` for output
and initialization and derives `CheckStack`'s reserve from `STACK_LEVELS`. `RESET_STACK_POINTER`, `RANDOM_SEED_TAIL`
and `PROBE_TEST_BYTE` are bytes; `NULL_INCREMENT_LIMIT` is 2 through 255.

| Choice | BASIC 1 default | Macro parameter or effect |
| --- | --- | --- |
| `GO_TOKEN` | 0 | `CommodoreDispatchTables` `goToken`: emit GO in the word table. |
| `BAD_DATA_ERROR` | 1 | `CommodoreDispatchTables` `badData`: say BAD DATA, not FILE DATA. |
| `COMMAND_TEST_CHARACTER` | 0 | `CommodoreCommandLoop` `testCharacter`: explicitly test the fetched character. |
| `COMMAND_RESET_BEFORE_INSERT` | 0 | `CommodoreCommandLoop` `resetBeforeInsert`: clear and relink before insertion. |
| `LINK_RETURNS` | 0 | `CommodoreCommandLoop` `linkReturns`: return from relinking instead of entering the prompt. |
| `EARLY_LINE_EDIT` | 1 | `CommodoreTerminalInput` `earlyDelete`: keep early editor entries and their newline. |
| `TOKENIZE_SKIP_SPACES` | 1 | `CommodoreTokenize` `skipKeywordSpaces`: allow spaces within reserved words. |
| `NEW_CLEAR_CARRY` | 0 | `ProgramReset` `clearCarry`: clear carry before adding two. |
| `RUN_SET_ZERO` | 0 | `ProgramReset` `runSetsZero`: load zero after positioning the text pointer. |
| `RESET_STACK_EARLY` | `1-REVISD` | `ExecutionReset` `earlyStack`: store the return address before moving the stack pointer. |
| `RESET_STACK_PADDING` | `REVISD` | `ExecutionReset` `paddedReturn`: retain the revised reset's extra RTS and unused byte. |
| `RESET_STACK_POINTER` | `<(STACK_END-$101-2*RESET_STACK_EARLY)` | `ExecutionReset` `stackTop`: byte loaded into the stack pointer. |
| `LIST_GUARD_OFFSET` | 0 | `ListLines` `guardOffset`: stop if a malformed line's index wraps. |
| `STATEMENT_FETCH_NOP` | 0 | `CommodoreStatementFetch` `spareByte`: insert the later NOP. |
| `EARLY_SEPARATOR_CHECK` | 1 | `CommodoreStatementFetch` `earlySeparators`: check separators before the link. |
| `SHORT_END_BRANCH` | 1 | `CommodoreStatementFetch` `shortEnd`: branch directly to end-of-program. |
| `EARLY_STATEMENT_DISPATCH` | 1 | `CommodoreStatementDispatch` `earlyDispatch`: use the early carry and error paths. |
| `STOP_BY_LINE_NUMBER` | 0 | `StopAndContinue` `lineNumberDirect`: detect direct mode by line number instead of text page. |
| `NULL_INCREMENT_LIMIT` | 10 | `NullStatement` `incrementedLimit`: first rejected incremented NULL count. |
| `RETURN_LOW_FOR_POINTER` | 1 | `ReturnStatement` `searchLow`: set the low instead of high FOR-pointer byte. |
| `QUOTE_BRANCH_FIRST` | 1 | `StatementScan` `quoteFirst`: branch on a quote before a non-quote. |
| `TIME_LONG_ERROR` | 1 | `TimeStringAssignment` `longLengthError`: use the long invalid-length jump. |
| `PRINT_CLEAR_SPC_CARRY` | 0 | `PrintItems` `clearSpaceCarry`: clear carry before SPC dispatch. |
| `PRINT_NULL_PADDING` | 1 | `CommodoreLineEnd` `nullPadding`: print the configured NULLs after a newline. |
| `PRINT_TOKEN_SPACING` | 1 | `CommodorePrintSpacing` `tokenDispatch`: select TAB/SPC by token and use the early space loop. |
| `ALWAYS_SKIP_CHARACTER` | 1 | `CommodoreCharacterOutput` `alwaysSkip`: send cursor-right on all channels. |
| `INPUT_ERROR_EDITOR_PATCH` | 1 | `CommodoreInputError` `editorPatch`: use the editor's error-line helper. |
| `INPUT_STOP_EDITOR_PATCH` | 1 | `CommodoreInputStatement` `editorPatch`: use the editor's blank-INPUT stop helper. |
| `GET_POINTER_Y_FIRST` | 1 | `VariableInput` `getPointerYFirst`: load GET's buffer-pointer high byte first. |
| `GET_STRING_EDITOR_PATCH` | 1 | `VariableInput` `patchedGetString`: use the editor's GET string helper. |
| `NEXT_COUNTED_STACK` | 1 | `NextEntries` `countedStack`: count through the FOR frame rather than compute offsets. |
| `CLOCK_EDITOR_PATCH` | 1 | `CommodoreVariableValue` `clockPatch`: use the editor's TI and TI$ checks. |
| `SUBSCRIPT_CHECKS_NUMERIC` | 1 | `IntegerConversion` `evaluateEntry`: use FRMNUM, or FRMEVL when 0. |
| `POSITIVE_INTEGER_CHECKS_TYPE` | 0 | `IntegerConversion` `checkType`: check the numeric type at POSINT. |
| `ARRAY_SAVE_OFFSET_HIGH` | 0 | `ArrayLookup` `saveOffsetHigh`: retain the corrected high offset byte. |
| `USER_FN_LOW_CHECK` | 1 | `UserFunctions` `earlyCheck`: check the argument pointer's low instead of high byte. |
| `STRING_CLEARS_FAC_EXTENSION` | 0 | `StringStorage` `clearFacOverflow`: clear FACOV when making a temporary. |
| `COLLECTOR_FULL_POINTER` | 0 | `StringGarbageCollection` `fullDescriptorPointer`: test both descriptor-pointer bytes. |
| `COLLECTOR_PATCH_ARRAY_STEP` | 1 | `StringGarbageCollection` `patchedArrayStep`: call the editor's array-step helper. |
| `COLLECTOR_SUBTRACT_OFFSET` | 1 | `StringGarbageCollection` `subtractDescriptorOffset`: subtract three instead of masking. |
| `REJECT_ZERO_SLICES` | 1 | `StringFunctions` `rejectZeroSlices`: reject zero LEFT$/RIGHT$ counts. |
| `STRING_PREAMBLE_INDIRECT_RETURN` | 1 | `StringFunctions` `indirectReturn`: return through the writable jump. |
| `ASC_SHARED_LEN_JUMP` | 1 | `StringFunctions` `sharedLenJump`: share LEN's conversion jump. |
| `PEEK_PRESERVE_ADDRESS` | 0 | `PeekFunction` `preserveAddress`: restore the prior POKE/WAIT address. |
| `PEEK_GUARD_ROM` | 1 | `PeekFunction` `guardRom`: return zero for protected ROM pages. |
| `PEEK_PAD_GUARD` | 0 | `PeekFunction` `padGuard`: emit eight padding bytes. |
| `SHORT_MULTIPLY_ZERO` | 1 | `FloatArithmetic` `shortZeroBranch`: use the short zero-result branch. |
| `EARLY_INPUT_EXPONENT_LIMIT` | 1 | `DecimalInput` `earlyExponentLimit`: use the earlier exponent limit. |
| `PRECISE_OUTPUT_LIMIT` | 1 | `OutputConstants`: use the 999,999,999.5 upper threshold. |
| `ZERO_IN_HALF_CONSTANT` | 0 | Define `ZeroValue` in `Float::Half` when 1, or emit ZERO at `SimpleVariableLookup` when 0. |
| `WAIT_EASTER_EGG` | 0 | Emit the hidden WAIT routine and signature, and route the omitted-mask branch to it. |
| `RANDOM_SEED_TAIL` | `$59` | `CharacterReader` `seedTail`: the random seed's last byte. |
| `INIT_MARK_DIRECT` | 1 | `CommodoreInitialize` `markDirect`: mark the current line direct. |
| `INIT_LINE_WIDTH` | 0 | `CommodoreInitialize` `setLineWidth`: initialize the width and comma-zone position. |
| `INIT_DELAY_SIZE` | 1 | `CommodoreInitialize` `delayedSize`: set descriptor size after clearing flags. |
| `INIT_EARLY_BUFFER_SETUP` | 1 | `CommodoreInitialize` `earlyBuffer`: restore the comma and print a newline. |
| `PROBE_LOAD_ZERO` | 1 | `CommodoreMemoryProbe` `explicitZero`: load zero before setting the RAM address. |
| `PROBE_ZERO_INDEX` | 1 | `CommodoreMemoryProbe` `explicitIndex`: load Y with zero rather than copy A. |
| `PROBE_SAVE_START` | 0 | `CommodoreMemoryProbe` `saveProgramStart`: save TXTTAB before probing. |
| `PROBE_STOP_AT_SCREEN` | 1 | `CommodoreMemoryProbe` `screenStop`: compare against the early screen boundary. |
| `PROBE_TEST_BYTE` | `$92` | `CommodoreMemoryProbe` `probeByte`: first value written when testing RAM. |
| `START_CARRY_PROGRAM_START` | 1 | `CommodoreStartProgram` `carryProgramStart`: carry the start increment into the high byte. |
| `START_BANNER_AFTER_FREE` | 1 | Select the early sign-on both in `CommodoreStartProgram` and `CommodoreStartMessages`. |

These are individual source choices, not a promise that every combination is a valid BASIC 1 ROM. The root
still asserts its exact editor-spill and patch addresses; a length-changing selection can fail those assertions,
and compensating lengths do not make an altered image stock. Relinking before insertion requires `LINK_RETURNS`.
The early separator and dispatch choices must agree in this composition, and the later dispatch also needs the
GO token. The fixed editor-patch block supplies helpers referenced by several choices: for example, disabling
`INPUT_ERROR_EDITOR_PATCH` duplicates its `GetDataLine` (GETDTL) definition, while disabling `CLOCK_EDITOR_PATCH` removes
entries the fixed patch needs. A new variant may instead compose the macros with its own matching helpers and
layout. Changing workspace or string-representation choices likewise requires compatible consumers.

The [Commodore floating-point module](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.FloatingPoint.asm)
composes these macros in PET ROM order, including BASIC 2's WAIT message and BASIC 4's checksum and padding. Its
caller supplies the external symbols. Tests compare the complete
`FADDH`-to-`INITAT` region, including its editor-ROM spill, against all five PET overlay builds.

The [Commodore platform definitions](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.Platform.asm) include
the workspace, dispatch, assignment and channel I/O macros without emitting bytes. The
[workspace](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.Equates.asm) defines PET and VIC-20 RAM and
system entry addresses and documents the independent switches for BASIC 1, 2 and 4 and the VIC-20; its default is BASIC
2. The shared math package also assembles against these equates for every PET revision and the VIC-20. Where a shared
module's comment names a build (Applesoft, PET BASIC 1, 2 or 4, or the VIC-20), it describes that build with its root's
default switches; the macro's parameters say what each switch changes, and some comments also say "by default". The
[dispatch tables](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.DispatchTables.asm) emit the statement and
function vectors, the shared operator table, reserved words and messages. Their independent choices select GO, disk
commands, the early file-data message and single-CR messages; the workspace's `ERROR_PADDING5` selects the early
error-table padding. Tests compare the tables and error offsets against every PET overlay. The [clock-string
assignment](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.TimeAssignment.asm) goes between
`AssignmentStart` and `StringAssignment`. BASIC 4's [string-assignment
hooks](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.StringAssignment.asm) handle the mutable disk-status
string and linked collector. Tests compose these with the shared assignment code and compare its complete
`LET`-to-`PRINTN` region against all five PET overlay builds. [Channel
output](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.ChannelPrint.asm) supplies PRINT#, CMD, input-line
completion, newlines, print spacing and character output. Its options preserve BASIC 1's NULL padding and SPC(0)
behavior and BASIC 4's channel-dependent line feed and unsuppressed output. [Channel
input](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.ChannelInput.asm) supplies malformed-input handling,
GET, INPUT, INPUT# and channel release, selecting the page-zero or page-two input buffer independently. [BASIC 4's
operand split](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.Basic4Patches.asm) preserves the checksum,
reserved patch space and revised-ROM fixes before variable-value handling. [BASIC 1's editor
patches](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.Basic1Patches.asm) retain its input, clock,
terminal-position and array-descriptor fixes in the editor ROM. [Variable
evaluation](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.VariableEvaluation.asm) handles the PET clock and
status variables, including BASIC 1's clock patches and BASIC 4's disk status.
[Initialization](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.Initialization.asm) sets the workspace,
probes RAM and prints the variant's sign-on before entering BASIC. [Statement
dispatch](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.StatementDispatch.asm) preserves the early
separator checks, GO handling, BASIC 4 disk-token gap and revised PI-token fix. [Linked string
collection](../../../Retrocore.Machines.Commodore/Roms/Basic/Commodore.StringGarbageCollection.asm) provides BASIC 4's
single-pass collector; Applesoft, BASIC 1/2 and the VIC-20 use the shared classic collector.

The [BASIC 1](../../../Retrocore.Machines.Commodore/Roms/Basic/Basic1.asm),
[BASIC 2](../../../Retrocore.Machines.Commodore/Roms/Basic/Basic2.asm) and
[BASIC 4](../../../Retrocore.Machines.Commodore/Roms/Basic/Basic4.asm) roots compose the shared interpreter and
Commodore modules into their ROMs, including BASIC 1 and 2's editor-ROM spill and BASIC 1's separate editor patch.
PET uses these native roots by default; `basicSource: "macro10"` selects the retained overlays.
