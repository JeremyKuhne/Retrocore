; retrocore: style=strict

;; The work area at the top of RAM, $F380 to $FFFF: what the BIOS and BASIC keep, and the hooks, which they call for
;; cartridges to change what they do. One of the disk's names from below it, <FunctionsJump>, is here too.

; The disk's.

;; Calls the function of MSX-DOS whose number is C, from Disk BASIC.
FunctionsJump = $F37D

; Slots.

;; Reads a byte in the slots A selects, a routine the start copies here from <WorkAreaDefaults>, as it switches the
;; ROM out.
;; Also: RDPRIM (MSXTDB)
ReadPrimary = $F380

;; Writes E in the slots A selects, copied here as <ReadPrimary> is.
;; Also: WRPRIM (MSXTDB)
WritePrimary = $F385

;; Calls the routine at IX in the slots A selects, copied here as <ReadPrimary> is.
;; Also: CLPRIM (MSXTDB)
CallPrimary = $F38C

; BASIC's machine code functions.

;; The addresses of `USR0` to `USR9`, which start as an error's.
;; Also: USRTAB (MSXTDB)
UserFunctions = $F39A

; Screens.

;; The characters to a line in screen 0.
;; Also: LINL40 (MSXTDB)
LineLength40 = $F3AE

;; The characters to a line in screen 1.
;; Also: LINL32 (MSXTDB)
LineLength32 = $F3AF

;; The characters to a line on the screen now.
;; Also: LINLEN (MSXTDB)
LineLength = $F3B0

;; The lines on the screen, with the function keys' line.
;; Also: CRTCNT (MSXTDB)
ScreenLines = $F3B1

;; The column from which a comma in `PRINT` starts a new line.
;; Also: CLMLST (MSXTDB)
LastCommaColumn = $F3B2

;; Screen 0's tables' addresses in video RAM, five words: the name table's is first.
;; Also: TXTNAM (MSXTDB)
Screen0Names = $F3B3

;; Screen 0's color table, for blinking, which an MSX2 and after has with 80 characters to a line. The first MSX has
;; none.
;; Also: TXTCOL (MSXTDB)
Screen0Colors = $F3B5

;; Screen 0's pattern table.
;; Also: TXTCGP (MSXTDB)
Screen0Patterns = $F3B7

;; Unused: screen 0 has no sprites.
;; Also: TXTATR (MSXTDB)
Screen0Sprites = $F3B9

;; Unused: screen 0 has no sprites.
;; Also: TXTPAT (MSXTDB)
Screen0SpritePatterns = $F3BB

;; Screen 1's tables: its name table.
;; Also: T32NAM (MSXTDB)
Screen1Names = $F3BD

;; Screen 1's color table.
;; Also: T32COL (MSXTDB)
Screen1Colors = $F3BF

;; Screen 1's pattern table.
;; Also: T32CGP (MSXTDB)
Screen1Patterns = $F3C1

;; Screen 1's sprite table.
;; Also: T32ATR (MSXTDB)
Screen1Sprites = $F3C3

;; Screen 1's sprite patterns.
;; Also: T32PAT (MSXTDB)
Screen1SpritePatterns = $F3C5

;; Screen 2's tables: its name table.
;; Also: GRPNAM (MSXTDB)
Screen2Names = $F3C7

;; Screen 2's color table.
;; Also: GRPCOL (MSXTDB)
Screen2Colors = $F3C9

;; Screen 2's pattern table.
;; Also: GRPCGP (MSXTDB)
Screen2Patterns = $F3CB

;; Screen 2's sprite table.
;; Also: GRPATR (MSXTDB)
Screen2Sprites = $F3CD

;; Screen 2's sprite patterns.
;; Also: GRPPAT (MSXTDB)
Screen2SpritePatterns = $F3CF

;; Screen 3's tables: its name table.
;; Also: MLTNAM (MSXTDB)
Screen3Names = $F3D1

;; Unused: screen 3 has no color table.
;; Also: MLTCOL (MSXTDB)
Screen3Colors = $F3D3

;; Screen 3's pattern table, which holds its colors.
;; Also: MLTCGP (MSXTDB)
Screen3Patterns = $F3D5

;; Screen 3's sprite table.
;; Also: MLTATR (MSXTDB)
Screen3Sprites = $F3D7

;; Screen 3's sprite patterns.
;; Also: MLTPAT (MSXTDB)
Screen3SpritePatterns = $F3D9

;; Whether a key clicks, 0 for no.
;; Also: CLIKSW (MSXTDB)
KeyClickEnabled = $F3DB

;; The cursor's line, from 1.
;; Also: CSRY (MSXTDB)
CursorRow = $F3DC

;; The cursor's column, from 1.
;; Also: CSRX (MSXTDB)
CursorColumn = $F3DD

;; $FF while the bottom line shows the function keys, 0 while it does not.
;; Also: CNSDFG (MSXTDB)
FunctionKeysShown = $F3DE

;; What was last written to the video chip's register 0. Registers 1 to 7 follow.
;; Also: RG0SAV (MSXTDB)
VdpRegister0 = $F3DF

;; What was last written to register 1.
;; Also: RG1SAV (MSXTDB)
VdpRegister1 = $F3E0

;; What was last written to register 2.
;; Also: RG2SAV (MSXTDB)
VdpRegister2 = $F3E1

;; What was last written to register 3.
;; Also: RG3SAV (MSXTDB)
VdpRegister3 = $F3E2

;; What was last written to register 4.
;; Also: RG4SAV (MSXTDB)
VdpRegister4 = $F3E3

;; What was last written to register 5.
;; Also: RG5SAV (MSXTDB)
VdpRegister5 = $F3E4

;; What was last written to register 6.
;; Also: RG6SAV (MSXTDB)
VdpRegister6 = $F3E5

;; What was last written to register 7.
;; Also: RG7SAV (MSXTDB)
VdpRegister7 = $F3E6

;; The video chip's status, as the last interrupt read it.
;; Also: STATFL (MSXTDB)
VdpStatus = $F3E7

;; The space bar's and the joysticks' buttons as the last interrupts read them, a 0 bit for one that is down.
;; Also: TRGFLG (MSXTDB)
TriggerState = $F3E8

;; The foreground color.
;; Also: FORCLR (MSXTDB)
ForegroundColor = $F3E9

;; The background color.
;; Also: BAKCLR (MSXTDB)
BackgroundColor = $F3EA

;; The border's color.
;; Also: BDRCLR (MSXTDB)
BorderColor = $F3EB

;; A `JP` that <DrawLine> points at the step along the longer axis.
;; Also: MAXUPD (MSXTDB)
LineMajorStep = $F3EC

;; A `JP` that <DrawLine> points at the step along the shorter axis.
;; Also: MINUPD (MSXTDB)
LineMinorStep = $F3EF

;; The color graphics are drawn in.
;; Also: ATRBYT (MSXTDB)
DrawColor = $F3F2

;; The address of the queues' control blocks, <Queues>.
;; Also: QUEUES (MSXTDB)
QueueTables = $F3F3

;; 0 while `CLOAD` loads a program, $FF while `CLOAD?` checks one.
;; Also: FRCNEW (MSXTDB)
TapeVerify = $F3F5

; The keyboard.

;; The interrupts until the next look at the keyboard.
;; Also: SCNCNT (MSXTDB)
KeyScanCount = $F3F6

;; The looks at the keyboard until a held key repeats.
;; Also: REPCNT (MSXTDB)
KeyRepeatCount = $F3F7

;; Where the next key goes in <KeyBuffer>.
;; Also: PUTPNT (MSXTDB)
KeyBufferIn = $F3F8

;; Where the next key comes from in <KeyBuffer>.
;; Also: GETPNT (MSXTDB)
KeyBufferOut = $F3FA

; The cassette.

;; The lengths of a bit's halves for writing at 1200 baud, then the header's length: <CassetteZero>, <CassetteOne> and
;; <CassetteHeader> for that speed.
;; Also: CS120 (MSXTDB)
Baud1200 = $F3FC

;; The same for 2400 baud.
Baud2400 = $F401

;; The lengths of a 0's low and high halves at the speed in use.
;; Also: LOW (MSXTDB)
CassetteZero = $F406

;; The lengths of a 1's low and high halves at the speed in use.
;; Also: HIGH (MSXTDB)
CassetteOne = $F408

;; The length of a short header at the speed in use, in 256s of cycles.
;; Also: HEADER (MSXTDB)
CassetteHeader = $F40A

;; 256 divided by the screen's aspect ratio, for `CIRCLE`.
;; Also: ASPCT1 (MSXTDB)
AspectWide = $F40B

;; 256 times the screen's aspect ratio, for `CIRCLE`.
;; Also: ASPCT2 (MSXTDB)
AspectTall = $F40D

; BASIC.

;; The end of a line that is no program's, which `RESUME NEXT` runs into after an error in a direct statement.
;; Also: ENDPRG (MSXTDB)
DirectEnd = $F40F

;; The last error's number, `ERR`.
;; Also: ERRFLG (MSXTDB)
ErrorNumber = $F414

;; The printer's column.
;; Also: LPTPOS (MSXTDB)
PrinterColumn = $F415

;; Not 0 while <Msx:OutputCharacter> prints.
;; Also: PRTFLG (MSXTDB)
PrinterOutput = $F416

;; Not 0 for a printer that is not an MSX one, which lacks the graphic characters.
;; Also: NTMSXP (MSXTDB)
PlainPrinter = $F417

;; Not 0 to print every byte as it is.
;; Also: RAWPRT (MSXTDB)
RawPrinter = $F418

;; Where `VAL` put a 0 after its string.
;; Also: VLZADR (MSXTDB)
ValAddress = $F419

;; The character `VAL` replaced with a 0.
;; Also: VLZDAT (MSXTDB)
ValCharacter = $F41B

;; The number of the line running, or $FFFF for a direct statement.
;; Also: CURLIN (MSXTDB)
CurrentLine = $F41C

;; A colon before <CrunchBuffer>, for a direct statement's start.
CrunchBufferColon = $F41E

;; The line typed, with its words as tokens.
;; Also: KBUF (MSXTDB)
CrunchBuffer = $F41F

;; A comma before <LineBuffer>, for `INPUT`.
;; Also: BUFMIN (MSXTDB)
LineBufferComma = $F55D

;; The line typed, as text.
;; Also: BUF (MSXTDB)
LineBuffer = $F55E

;; A byte after <LineBuffer>.
;; Also: ENDBUF (MSXTDB)
LineBufferEnd = $F660

;; The column BASIC keeps for `PRINT` and `POS`.
;; Also: TTYPOS (MSXTDB)
ScreenColumn = $F661

;; Not 0 while `DIM` looks an array up.
;; Also: DIMFLG (MSXTDB)
DimFlag = $F662

;; The type of the value in <Accumulator>, as its size in bytes: 2 for an integer, 3 for a string, 4 for a single and
;; 8 for a double.
;; Also: VALTYP (MSXTDB)
ValueType = $F663

;; Not 0 while the tokenizer keeps words as text, as in DATA; also the operator's precedence and the listing's state.
;; Also: DORES (MSXTDB)
KeepText = $F664

;; How the tokenizer takes a number: 1 for a line number, 0 for a constant, $FF inside a name.
;; Also: DONUM (MSXTDB)
NumberKind = $F665

;; The text after a constant <NextCharacter> has read.
;; Also: CONTXT (MSXTDB)
ConstantText = $F666

;; The token of that constant.
;; Also: CONSAV (MSXTDB)
ConstantToken = $F668

;; The type of that constant.
;; Also: CONTYP (MSXTDB)
ConstantType = $F669

;; The value of that constant.
;; Also: CONLO (MSXTDB)
ConstantValue = $F66A

;; The top of BASIC's string space.
;; Also: MEMSIZ (MSXTDB)
MemoryTop = $F672

;; The top of BASIC's stack, the bottom of its string space.
;; Also: STKTOP (MSXTDB)
StackTop = $F674

;; The start of BASIC's program.
;; Also: TXTTAB (MSXTDB)
ProgramStart = $F676

;; The next free descriptor in <TemporaryDescriptors>.
;; Also: TEMPPT (MSXTDB)
TemporaryPointer = $F678

;; Ten descriptors of temporary strings.
;; Also: TEMPST (MSXTDB)
TemporaryDescriptors = $F67A

;; The descriptor of the string just made.
;; Also: DSCTMP (MSXTDB)
NewDescriptor = $F698

;; The next free byte of string space, which is used from the top down.
;; Also: FRETOP (MSXTDB)
StringsBottom = $F69B

;; A working word for expressions, arrays, and numbers' text and functions.
;; Also: TEMP3 (MSXTDB)
Scratch3 = $F69D

;; A working word for garbage collection.
;; Also: TEMP8 (MSXTDB)
Scratch8 = $F69F

;; The text after the FOR statement running.
;; Also: ENDFOR (MSXTDB)
ForEnd = $F6A1

;; The line of the DATA statement being read.
;; Also: DATLIN (MSXTDB)
DataLine = $F6A3

;; How the variable search takes a parenthesis.
;; Also: SUBFLG (MSXTDB)
SubscriptFlag = $F6A5

;; 0 while `INPUT` reads, or not 0 for READ.
;; Also: FLGINP (MSXTDB)
InputFlag = $F6A6

;; A working word.
;; Also: TEMP (MSXTDB)
Scratch = $F6A7

;; Not 0 while the program's line numbers are addresses.
;; Also: PTRFLG (MSXTDB)
LinesArePointers = $F6A9

;; Not 0 while AUTO numbers lines.
;; Also: AUTFLG (MSXTDB)
AutoFlag = $F6AA

;; The line AUTO gives next.
;; Also: AUTLIN (MSXTDB)
AutoLine = $F6AB

;; The step between AUTO's lines.
;; Also: AUTINC (MSXTDB)
AutoStep = $F6AD

;; The text of the statement running.
;; Also: SAVTXT (MSXTDB)
SavedText = $F6AF

;; The stack at the start of the statement running.
;; Also: SAVSTK (MSXTDB)
SavedStack = $F6B1

;; The line of the last error.
;; Also: ERRLIN (MSXTDB)
ErrorLine = $F6B3

;; The line a period stands for.
;; Also: DOT (MSXTDB)
DotLine = $F6B5

;; The text of the statement with the last error.
;; Also: ERRTXT (MSXTDB)
ErrorText = $F6B7

;; The address of ON ERROR GOTO's line, or 0.
;; Also: ONELIN (MSXTDB)
OnErrorLine = $F6B9

;; Not 0 while ON ERROR GOTO's lines run.
;; Also: ONEFLG (MSXTDB)
InErrorHandler = $F6BB

;; A working word for the formula evaluator.
;; Also: TEMP2 (MSXTDB)
Scratch2 = $F6BC

;; The line where the program stopped.
;; Also: OLDLIN (MSXTDB)
OldLine = $F6BE

;; The text where the program stopped, or 0 if it cannot go on.
;; Also: OLDTXT (MSXTDB)
OldText = $F6C0

;; The start of the simple variables, the end of the program.
;; Also: VARTAB (MSXTDB)
VariablesStart = $F6C2

;; The start of the arrays.
;; Also: ARYTAB (MSXTDB)
ArraysStart = $F6C4

;; The end of the arrays, and of the memory in use.
;; Also: STREND (MSXTDB)
ArraysEnd = $F6C6

;; The text READ takes next.
;; Also: DATPTR (MSXTDB)
DataText = $F6C8

;; The type of variables without a suffix, by their first letter.
;; Also: DEFTBL (MSXTDB)
DefaultTypes = $F6CA

;; The last block of a function's parameters saved on the stack.
;; Also: PRMSTK (MSXTDB)
ParameterChain = $F6E4

;; The length of the function's parameters in <Parameters>.
;; Also: PRMLEN (MSXTDB)
ParametersLength = $F6E6

;; The parameters of the function being evaluated.
;; Also: PARM1 (MSXTDB)
Parameters = $F6E8

;; The block before <Parameters>, for garbage collection.
;; Also: PRMPRV (MSXTDB)
ParameterPrevious = $F74C

;; The length of the parameters in <NewParameters>.
;; Also: PRMLN2 (MSXTDB)
NewParametersLength = $F74E

;; The parameters of the function about to be evaluated.
;; Also: PARM2 (MSXTDB)
NewParameters = $F750

;; Not 0 while <Parameters> is searched for a variable, before the program's.
;; Also: PRMFLG (MSXTDB)
SearchingParameters = $F7B4

;; Where the variable search ends.
;; Also: ARYTA2 (MSXTDB)
SearchEnd = $F7B5

;; Not 0 while a function is evaluated.
;; Also: NOFUNS (MSXTDB)
InFunction = $F7B7

;; A working word for garbage collection.
;; Also: TEMP9 (MSXTDB)
Scratch9 = $F7B8

;; How many functions are being evaluated.
;; Also: FUNACT (MSXTDB)
FunctionDepth = $F7BA

;; The first variable's value in SWAP.
;; Also: SWPTMP (MSXTDB)
SwapValue = $F7BC

;; Not 0 after TRON.
;; Also: TRCFLG (MSXTDB)
TraceFlag = $F7C4

; The math package.

;; A number as text.
;; Also: FBUFFR (MSXTDB)
NumberBuffer = $F7C5

;; A working word for conversions.
;; Also: DECTMP (MSXTDB)
DecimalWork = $F7F0

;; A working word for division.
;; Also: DECTM2 (MSXTDB)
DecimalWork2 = $F7F2

;; A count for division.
;; Also: DECCNT (MSXTDB)
DecimalCount = $F7F4

;; The decimal accumulator: the value an operation takes and leaves. An integer or a string's descriptor address is at
;; its third byte.
;; Also: DAC (MSXTDB)
Accumulator = $F7F6

;; The multiplicand times 80, 40, 20, 10, 8, 4, 2 and 1.
;; Also: HOLD8 (MSXTDB)
Multiples = $F806

;; A working number.
;; Also: HOLD2 (MSXTDB)
Hold2 = $F836

;; A working number, the last of <Multiples>.
;; Also: HOLD (MSXTDB)
Hold = $F83E

;; The second operand.
;; Also: ARG (MSXTDB)
Argument = $F847

;; The last random number.
;; Also: RNDX (MSXTDB)
RandomNumber = $F857

; Files.

;; The highest file number, from `MAXFILES`.
;; Also: MAXFIL (MSXTDB)
LastFile = $F85F

;; The table of the file control blocks' addresses.
;; Also: FILTAB (MSXTDB)
FileTable = $F860

;; The buffer of file 0, which SAVE and LOAD use.
;; Also: NULBUF (MSXTDB)
File0Buffer = $F862

;; The control block of the file output goes to, or 0 for the screen.
;; Also: PTRFIL (MSXTDB)
CurrentFile = $F864

;; A file's name. Its first bytes are also working bytes of the graphics and of the touch pad.
;; Also: FILNAM (MSXTDB)
FileName = $F866

;; A second file's name.
;; Also: FILNM2 (MSXTDB)
FileName2 = $F871

;; Bit 0 while a program loads; bit 7 keeps the files open.
;; Also: NLONLY (MSXTDB)
LoadFlags = $F87C

;; The end of the memory `BSAVE` saves.
;; Also: SAVEND (MSXTDB)
SaveEnd = $F87D

; More of the keyboard and the screen.

;; The text of the ten function keys, 16 bytes each.
;; Also: FNKSTR (MSXTDB)
FunctionKeys = $F87F

;; The slot of the character font.
;; Also: CGPNT (MSXTDB)
FontSlot = $F91F

;; The address of the character font.
FontAddress = $F920

;; The name table of the screen now.
;; Also: NAMBAS (MSXTDB)
NameTable = $F922

;; The pattern table of the screen now.
;; Also: CGPBAS (MSXTDB)
PatternTable = $F924

;; The sprite patterns of the screen now.
;; Also: PATBAS (MSXTDB)
SpritePatterns = $F926

;; The sprite table of the screen now.
;; Also: ATRBAS (MSXTDB)
SpriteTable = $F928

; Graphics.

;; The video RAM address of the current pixel, or on the screens from 5 up its X.
;; Also: CLOC (MSXTDB)
PixelAddress = $F92A

;; The current pixel's bits in its byte, or on the screens from 5 up its Y.
;; Also: CMASK (MSXTDB)
PixelMask = $F92C

;; The shorter of a line's two lengths.
;; Also: MINDEL (MSXTDB)
MinorDelta = $F92D

;; The longer of a line's two lengths, negated.
;; Also: MAXDEL (MSXTDB)
MajorDelta = $F92F

;; A circle's aspect ratio, times 256.
;; Also: ASPECT (MSXTDB)
CircleAspect = $F931

;; The point count of a circle's end angle.
;; Also: CENCNT (MSXTDB)
CircleEndCount = $F933

;; Whether lines join a circle's ends to its center: bit 0 the start's, bit 7 the end's.
;; Also: CLINEF (MSXTDB)
CircleLines = $F935

;; The points in an eighth of a circle.
;; Also: CNPNTS (MSXTDB)
CirclePoints = $F936

;; Whether a circle's arc goes past the 0 angle.
;; Also: CPLOTF (MSXTDB)
CirclePlotOutside = $F938

;; The point of the eighth being drawn.
;; Also: CPCNT (MSXTDB)
CircleCount = $F939

;; The points of the eighths before.
;; Also: CPCNT8 (MSXTDB)
CircleCount8 = $F93B

;; The circle's error term.
;; Also: CRCSUM (MSXTDB)
CircleSum = $F93D

;; The point count of a circle's start angle.
;; Also: CSTCNT (MSXTDB)
CircleStartCount = $F93F

;; Whether the aspect ratio scales a circle's X or its Y.
;; Also: CSCLXY (MSXTDB)
CircleScaleX = $F941

;; A pixel's address, saved.
;; Also: CSAVEA (MSXTDB)
SavedPixelAddress = $F942

;; A pixel's mask, saved.
;; Also: CSAVEM (MSXTDB)
SavedPixelMask = $F944

;; A circle's point's X from the center.
;; Also: CXOFF (MSXTDB)
CircleX = $F945

;; A circle's point's Y from the center.
;; Also: CYOFF (MSXTDB)
CircleY = $F947

;; The mask of the leftmost pixel of a paint's line to come back to.
;; Also: LOHMSK (MSXTDB)
PaintHeldMask = $F949

;; The direction of the paint's line to come back to.
;; Also: LOHDIR (MSXTDB)
PaintHeldDirection = $F94A

;; The address of that pixel.
;; Also: LOHADR (MSXTDB)
PaintHeldAddress = $F94B

;; The pixels of the line to come back to.
;; Also: LOHCNT (MSXTDB)
PaintHeldCount = $F94D

;; One more than the pixels a scan to the right could still have passed over, or 0 if it painted none.
;; Also: SKPCNT (MSXTDB)
PaintSkip = $F94F

;; The pixels a scan to the right painted.
;; Also: MOVCNT (MSXTDB)
PaintMoved = $F951

;; The direction the paint goes: $40 down, $C0 up, 0 at its end.
;; Also: PDIREC (MSXTDB)
PaintDirection = $F953

;; Whether a scan to the left painted.
;; Also: LFPROG (MSXTDB)
PaintedLeft = $F954

;; Whether a scan to the right painted.
;; Also: RTPROG (MSXTDB)
PaintedRight = $F955

; Macro language and queues.

;; The table of the commands of `PLAY` or `DRAW`.
;; Also: MCLTAB (MSXTDB)
MacroCommands = $F956

;; Not 0 for `PLAY`, 0 for `DRAW`.
;; Also: MCLFLG (MSXTDB)
MacroIsPlay = $F958

;; The control blocks of the queues, 6 bytes each: the place last put, the place last got, a returned byte's flag, the
;; size less one, and the address.
;; Also: QUETAB (MSXTDB)
Queues = $F959

;; The byte returned to each queue.
;; Also: QUEBAK (MSXTDB)
QueueReturned = $F971

;; Voice A's queue of sounds.
;; Also: VOICAQ (MSXTDB)
VoiceQueueA = $F975

;; Voice B's queue of sounds.
;; Also: VOICBQ (MSXTDB)
VoiceQueueB = $F9F5

;; Voice C's queue of sounds.
;; Also: VOICCQ (MSXTDB)
VoiceQueueC = $FA75

;; Room for a serial interface's queue.
;; Also: RS2IQ (MSXTDB)
SerialQueue = $FAF5

; The MSX2's own variables, in the same place.

;; The page of video RAM on the screen.
;; Also: DPPAGE (MSX2TH)
DisplayPage = $FAF5

;; The page of video RAM that BASIC draws on.
;; Also: ACPAGE (MSX2TH)
ActivePage = $FAF6

;; What the picture's control port holds.
;; Also: AVCSAV (MSX2TH)
PictureControl = $FAF7

;; The slot of the extension ROM, as <Bios::ReadSlot> takes it, or 0 on a computer without one.
;; Also: EXBRSA (MSX2TH)
ExtensionSlot = $FAF8

;; The letters typed so far of a kana written in Roman letters, 0 to 2, in the Japanese ROMs.
;; Also: CHRCNT (MSX2TH)
RomanCount = $FAF9

;; The letters.
;; Also: ROMA (MSX2TH)
RomanLetters = $FAFA

;; Bits 1 and 2 are the size of video RAM: 0 for 16K, 1 for 64K and 2 for 128K. While bit 3 is clear, <Msx:CopyFromVram>
;; and <Msx:CopyToVram> keep to its first 16K on screens 0 to 3; the turbo R's handbook has that the other way around.
;; In an MSX2+ and after, bit 0 is set while letters typed become kana, bit 4 for a screen of 256 lines, bit 5 for
;; screen 11, clear for 10, bit 6 when the rarer kanji are there, and bit 7 for katakana, not hiragana.
;; Also: MODE (MSX2TH)
ScreenFlags = $FAFC

;; Unused in an MSX2.
;; Also: NORUSE (MSX2TH)
Unused2 = $FAFD

;; Where the light pen is across, in the low byte. The high byte has the offset to subtract, and in bit 7 whether the
;; pen asked for the interrupt.
;; Also: XSAVE (MSX2TH)
LightPenX = $FAFE

;; Where the light pen is down, in the low byte. The high byte has the offset to subtract.
;; Also: YSAVE (MSX2TH)
LightPenY = $FB00

;; How the video chip combines the color it draws with what is there.
;; Also: LOGOPR (MSX2TH)
LogicalOperation = $FB02

;; What the extended BIOS has set up: bit 0 is set once its hook, <HookExtended>, can be called.
;; Also: HOKVLD (MSXDP)
HooksReady = $FB20

;; How many of PLAY's strings have ended, and bit 7 after the first pass.
;; Also: PRSCNT (MSXTDB)
PlayStringCount = $FB35

;; `PLAY`'s stack.
;; Also: SAVSP (MSXTDB)
PlaySavedStack = $FB36

;; The voice `PLAY` works on.
;; Also: VOICEN (MSXTDB)
PlayVoice = $FB38

;; A voice's volume during a rest.
;; Also: SAVVOL (MSX2TH)
PlaySavedVolume = $FB39

;; The characters left in a macro string.
;; Also: MCLLEN (MSXTDB)
MacroLength = $FB3B

;; The next character of a macro string.
;; Also: MCLPTR (MSXTDB)
MacroText = $FB3C

;; The queue whose voice the interrupt works on.
;; Also: QUEUEN (MSXTDB)
MusicQueue = $FB3E

;; A bit for each voice the interrupt is playing.
;; Also: MUSICF (MSXTDB)
MusicPlaying = $FB3F

;; How many `PLAY` statements wait in the queues.
;; Also: PLYCNT (MSXTDB)
PlaysWaiting = $FB40

;; Voice A's control block.
;; Also: VCBA (MSXTDB)
VoiceA = $FB41

;; Voice B's control block.
;; Also: VCBB (MSXTDB)
VoiceB = $FB66

;; Voice C's control block.
;; Also: VCBC (MSXTDB)
VoiceC = $FB8B

; The console.

;; Not 0 to let SHIFT, CTRL, GRAPH and CODE together stop a program.
;; Also: ENSTOP (MSXTDB)
WarmStartEnabled = $FBB0

;; Not 0 while the BASIC program is a cartridge's, which CTRL+STOP must not stop.
;; Also: BASROM (MSXTDB)
ProgramInRom = $FBB1

;; For each screen line, 0 if it goes on in the next one.
;; Also: LINTTB (MSXTDB)
LineEnds = $FBB2

;; Where the line being typed started: its line, then its column.
;; Also: FSTPOS (MSXTDB)
InputStart = $FBCA

;; The character under the cursor.
;; Also: CODSAV (MSXTDB)
CursorCharacter = $FBCC

;; 1 while the bottom line shows keys 1 to 5, 0 for keys 6 to 10.
;; Also: FNKSWI (MSXTDB)
FunctionKeysHalf = $FBCD

;; For each function key, not 0 if ON KEY GOSUB traps it.
;; Also: FNKFLG (MSXTDB)
FunctionKeyTraps = $FBCE

;; How many of <KeyTraps> have an event to handle.
;; Also: ONGSBF (MSXTDB)
EventsWaiting = $FBD8

;; Not 0 once a key has clicked in this interrupt.
;; Also: CLIKFL (MSXTDB)
KeyClicked = $FBD9

;; The keyboard's rows as last acted on, a 0 bit for a key that is down.
;; Also: OLDKEY (MSXTDB)
OldKeys = $FBDA

;; The keyboard's rows as last read.
;; Also: NEWKEY (MSXTDB)
NewKeys = $FBE5

;; The keys typed and not yet read.
;; Also: KEYBUF (MSXTDB)
KeyBuffer = $FBF0

;; A line of the screen on its way.
;; Also: LINWRK (MSXTDB)
LineWork = $FC18

;; A character's pattern.
;; Also: PATWRK (MSXTDB)
PatternWork = $FC40

;; The lowest address of the RAM BASIC uses.
;; Also: BOTTOM (MSXTDB)
RamStart = $FC48

;; The first address above the memory BASIC may use, from CLEAR.
;; Also: HIMEM (MSXTDB)
HighMemory = $FC4A

;; The traps of events, a <Trap> each: the function keys' first, `ON KEY GOSUB`'s.
;; Also: TRPTBL (MSXTDB)
KeyTraps = $FC4C

;; The trap of CTRL+STOP, `ON STOP GOSUB`'s.
StopTrap = $FC6A

;; The trap of sprites that touch, `ON SPRITE GOSUB`'s.
SpriteTrap = $FC6D

;; The traps of the space bar and the joysticks' four buttons, `ON STRIG GOSUB`'s.
TriggerTraps = $FC70

;; The trap of the interval, `ON INTERVAL GOSUB`'s.
IntervalTrap = $FC7F

;; Room for eight more traps, for a cartridge's.
UnusedTraps = $FC82

;; Unused by this ROM.
;; Also: RTYCNT (MSXTDB)
RetryCount = $FC9A

;; 3 after CTRL+STOP, 4 after STOP, else 0.
;; Also: INTFLG (MSXTDB)
BreakFlag = $FC9B

;; The touch pad's Y.
;; Also: PADY (MSXTDB)
PadY = $FC9C

;; The touch pad's X.
;; Also: PADX (MSXTDB)
PadX = $FC9D

;; The count of interrupts, `TIME`.
;; Also: JIFFY (MSXTDB)
TickCount = $FC9E

;; ON INTERVAL's interrupts.
;; Also: INTVAL (MSXTDB)
IntervalLength = $FCA0

;; The interrupts left of ON INTERVAL's.
;; Also: INTCNT (MSXTDB)
IntervalCount = $FCA2

;; The time over which a wave read from tape is a 0's.
;; Also: LOWLIM (MSX2TH)
CassetteThreshold = $FCA4

;; The time in which a bit's half cycles are counted.
;; Also: WINWID (MSXTDB)
CassetteWindow = $FCA5

;; 1 after the byte that starts a graphic character.
;; Also: GRPHED (MSXTDB)
GraphicHeader = $FCA6

;; Where in an escape sequence the screen output is.
;; Also: ESCCNT (MSXTDB)
EscapeState = $FCA7

;; Not 0 while the editor inserts.
;; Also: INSFLG (MSXTDB)
InsertMode = $FCA8

;; Not 0 to show the cursor all the time.
;; Also: CSRSW (MSXTDB)
CursorShown = $FCA9

;; 0 for a block cursor, else an underline.
;; Also: CSTYLE (MSXTDB)
CursorStyle = $FCAA

;; Not 0 while CAPS LOCK is on.
;; Also: CAPST (MSXTDB)
CapsLock = $FCAB

;; The accent typed before a letter, 1 to 4, or 0.
;; Also: KANAST (MSXTDB)
DeadKey = $FCAC

;; Which layout a Japanese keyboard has.
;; Also: KANAMD (MSXTDB)
KeyboardLayout = $FCAD

;; Set to 0 when a file's error ends the loading of a program; this ROM never reads it.
;; Also: FLBMEM (MSXTDB)
ProgramLoadFlag = $FCAE

;; The screen's mode: 0 to 3 in the first MSXs, and 0 to 8 in an MSX2 and after. Screens 10 to 12 of an MSX2+ are 8 here
;; too.
;; Also: SCRMOD (MSXTDB)
ScreenMode = $FCAF

;; The last text mode, 0 or 1.
;; Also: OLDSCR (MSXTDB)
TextMode = $FCB0

;; A character returned to the cassette's file, or 0.
;; Also: CASPRV (MSXTDB)
CassetteReturned = $FCB1

;; What the turbo R keeps of <PauseControl>, in the place of <CassetteReturned>, which a machine without a cassette
;; doesn't need: bit 7 for the R800's light.
PauseSettings = $FCB1

;; The color of the border `PAINT` stops at.
;; Also: BRDATR (MSXTDB)
PaintBorder = $FCB2

;; A position's X.
;; Also: GXPOS (MSXTDB)
GraphicX = $FCB3

;; A position's Y.
;; Also: GYPOS (MSXTDB)
GraphicY = $FCB5

;; The last point's X.
;; Also: GRPACX (MSXTDB)
GraphicCursorX = $FCB7

;; The last point's Y.
;; Also: GRPACY (MSXTDB)
GraphicCursorY = $FCB9

;; DRAW's N in bit 6 and B in bit 7.
;; Also: DRWFLG (MSXTDB)
DrawFlags = $FCBB

;; DRAW's scale, in quarters, or 0 for none.
;; Also: DRWSCL (MSXTDB)
DrawScale = $FCBC

;; DRAW's angle, 0 to 3.
;; Also: DRWANG (MSXTDB)
DrawAngle = $FCBD

;; Whether `BLOAD` runs what it loads.
;; Also: RUNBNF (MSXTDB)
BinaryRun = $FCBE

;; The entry address of `BLOAD` and `BSAVE`.
;; Also: SAVENT (MSXTDB)
SaveEntry = $FCBF

; Slots.

;; For each primary slot, $80 if it is expanded.
;; Also: EXPTBL (MSXTDB)
ExpandedSlots = $FCC1

;; For each expanded slot, what its secondary slot register holds.
;; Also: SLTTBL (MSXTDB)
SecondarySlots = $FCC5

;; For each page of each slot, what a cartridge there has: bit 5 statements, bit 6 a device, bit 7 a BASIC program.
;; Also: SLTATR (MSXTDB)
SlotAttributes = $FCC9

;; Two bytes for each page of each slot, for its cartridge.
;; Also: SLTWRK (MSXTDB)
SlotWork = $FD09

;; The name of a cartridge's statement or device.
;; Also: PROCNM (MSXTDB)
StatementName = $FD89

;; Which of a cartridge's devices is meant.
;; Also: DEVICE (MSXTDB)
DeviceId = $FD99

;; An expanded slot's secondary slot register, which reads back inverted.
SecondarySlotRegister = $FFFF

; Hooks.

;; Called at the start of every interrupt.
;; Also: H_KEYI (MSXTDB)
HookInterrupt = $FD9A

;; Called in every interrupt of the video chip.
;; Also: H_TIMI (MSXTDB)
HookTimer = $FD9F

;; Called before a character goes to the screen.
;; Also: H_CHPU (MSXTDB)
HookCharacterOut = $FDA4

;; Called before the cursor is shown.
;; Also: H_DSPC (MSXTDB)
HookShowCursor = $FDA9

;; Called before the cursor is taken away.
;; Also: H_ERAC (MSXTDB)
HookHideCursor = $FDAE

;; Called before the function keys are shown.
;; Also: H_DSPF (MSXTDB)
HookShowFunctionKeys = $FDB3

;; Called before the function keys are taken away.
;; Also: H_ERAF (MSXTDB)
HookHideFunctionKeys = $FDB8

;; Called before the screen goes back to text.
;; Also: H_TOTE (MSXTDB)
HookTextScreen = $FDBD

;; Called before a key is waited for.
;; Also: H_CHGE (MSXTDB)
HookCharacterIn = $FDC2

;; Called before the font goes to video RAM.
;; Also: H_INIP (MSXTDB)
HookLoadFont = $FDC7

;; Called for each key that goes down, with its number in A.
;; Also: H_KEYC (MSXTDB)
HookKeyDown = $FDCC

;; Called for a key that <PlainKey> takes.
;; Also: H_KYEA (MSXTDB)
HookKeyEasy = $FDD1

;; Called by the non-maskable interrupt.
;; Also: H_NMI (MSX2TH)
HookNmi = $FDD6

;; Called before a program line is typed.
;; Also: H_PINL (MSXTDB)
HookProgramLine = $FDDB

;; Called before a line is typed after a question mark.
;; Also: H_QINL (MSXTDB)
HookQuestionLine = $FDE0

;; Called before a line is typed.
;; Also: H_INLI (MSXTDB)
HookInputLine = $FDE5

;; Called for `ON` without ERROR, before the word after it is looked at.
;; Also: H_ONGO (MSXTDB)
HookOnEvent = $FDEA

;; Called by `DSKO$`.
;; Also: H_DSKO (MSXTDB)
HookDskoStatement = $FDEF

;; Called by SET.
;; Also: H_SETS (MSXTDB)
HookSetStatement = $FDF4

;; Called by NAME.
;; Also: H_NAME (MSXTDB)
HookNameStatement = $FDF9

;; Called by KILL.
;; Also: H_KILL (MSXTDB)
HookKillStatement = $FDFE

;; Called by IPL.
;; Also: H_IPL (MSXTDB)
HookIplStatement = $FE03

;; Called by COPY.
;; Also: H_COPY (MSXTDB)
HookCopyStatement = $FE08

;; Called by CMD.
;; Also: H_CMD (MSXTDB)
HookCmdStatement = $FE0D

;; Called by DSKF.
;; Also: H_DSKF (MSXTDB)
HookDskfFunction = $FE12

;; Called by `DSKI$`.
;; Also: H_DSKI (MSXTDB)
HookDskiFunction = $FE17

;; Called by `ATTR$`.
;; Also: H_ATTR (MSXTDB)
HookAttrFunction = $FE1C

;; Called by LSET.
;; Also: H_LSET (MSXTDB)
HookLsetStatement = $FE21

;; Called by RSET.
;; Also: H_RSET (MSXTDB)
HookRsetStatement = $FE26

;; Called by FIELD.
;; Also: H_FIEL (MSXTDB)
HookFieldStatement = $FE2B

;; Called by `MKI$`.
;; Also: H_MKI (MSXTDB)
HookMkiFunction = $FE30

;; Called by `MKS$`.
;; Also: H_MKS (MSXTDB)
HookMksFunction = $FE35

;; Called by `MKD$`.
;; Also: H_MKD (MSXTDB)
HookMkdFunction = $FE3A

;; Called by CVI.
;; Also: H_CVI (MSXTDB)
HookCviFunction = $FE3F

;; Called by CVS.
;; Also: H_CVS (MSXTDB)
HookCvsFunction = $FE44

;; Called by CVD.
;; Also: H_CVD (MSXTDB)
HookCvdFunction = $FE49

;; Called when a disk's file is taken for use.
;; Also: H_GETP (MSXTDB)
HookFileBlock = $FE4E

;; Called when output is sent to a file.
;; Also: H_SETF (MSXTDB)
HookSelectFile = $FE53

;; Called when OPEN has read its file's number.
;; Also: H_NOFO (MSXTDB)
HookOpenNumber = $FE58

;; Called when a file is opened.
;; Also: H_NULO (MSXTDB)
HookOpenFile = $FE5D

;; Called when a disk's file is closed.
;; Also: H_NTFL (MSXTDB)
HookCloseFile = $FE62

;; Called by MERGE and LOAD.
;; Also: H_MERG (MSXTDB)
HookMergeStatement = $FE67

;; Called by SAVE.
;; Also: H_SAVE (MSXTDB)
HookSaveStatement = $FE6C

;; Called when a program is saved as tokens.
;; Also: H_BINS (MSXTDB)
HookSaveTokens = $FE71

;; Called when a program is loaded as tokens.
;; Also: H_BINL (MSXTDB)
HookLoadTokens = $FE76

;; Called by FILES.
;; Also: H_FILE (MSXTDB)
HookFilesStatement = $FE7B

;; Called by GET and PUT for a disk's file.
;; Also: H_DGET (MSXTDB)
HookGetStatement = $FE80

;; Called when a byte goes to a disk's file.
;; Also: H_FILO (MSXTDB)
HookFileOut = $FE85

;; Called when a byte comes from a disk's file.
;; Also: H_INDS (MSXTDB)
HookFileIn = $FE8A

;; Called to go back to the drive in use before.
;; Also: H_RSLF (MSXTDB)
HookSelectOldDrive = $FE8F

;; Called to remember the drive in use, before LOC, LOF, EOF and FPOS.
;; Also: H_SAVD (MSXTDB)
HookSaveDrive = $FE94

;; Called by LOC.
;; Also: H_LOC (MSXTDB)
HookLocFunction = $FE99

;; Called by LOF.
;; Also: H_LOF (MSXTDB)
HookLofFunction = $FE9E

;; Called by EOF.
;; Also: H_EOF (MSXTDB)
HookEofFunction = $FEA3

;; Called by FPOS.
;; Also: H_FPOS (MSXTDB)
HookFposFunction = $FEA8

;; Called when a byte read from a disk's file is given back.
;; Also: H_BAKU (MSXTDB)
HookReturnFileByte = $FEAD

;; Called when a file name is read for its device.
;; Also: H_PARD (MSXTDB)
HookDeviceName = $FEB2

;; Called when a file name has no device.
;; Also: H_NODE (MSXTDB)
HookNoDevice = $FEB7

;; Called when a device's name may be a disk's.
;; Also: H_POSD (MSXTDB)
HookPossibleDisk = $FEBC

;; For a device's name that is not one of the ROM's; nothing in this ROM calls it.
;; Also: H_DEVN (MSXTDB)
HookUnknownDevice = $FEC1

;; Called when a device's routine is called.
;; Also: H_GEND (MSXTDB)
HookDeviceCall = $FEC6

;; Called when RUN and NEW clear the variables.
;; Also: H_RUNC (MSXTDB)
HookClearForRun = $FECB

;; Called when the variables are cleared.
;; Also: H_CLEA (MSXTDB)
HookClearVariables = $FED0

;; Called when the variables' types are set to double.
;; Also: H_LOPD (MSXTDB)
HookDefaultTypes = $FED5

;; Called when the stack is reset.
;; Also: H_STKE (MSXTDB)
HookResetStack = $FEDA

;; Called when output's destination is asked for.
;; Also: H_ISFL (MSXTDB)
HookIsFileOutput = $FEDF

;; Called before a character is output.
;; Also: H_OUTD (MSXTDB)
HookOutputCharacter = $FEE4

;; Called before a new line is output.
;; Also: H_CRDO (MSXTDB)
HookNewLine = $FEE9

;; Called before a program's line is read from a file.
;; Also: H_DSKC (MSXTDB)
HookReadFileLine = $FEEE

;; Called before a line is drawn.
;; Also: H_DOGR (MSXTDB)
HookDrawLine = $FEF3

;; Called when a program ends.
;; Also: H_PRGE (MSXTDB)
HookProgramEnd = $FEF8

;; Called before an error's message.
;; Also: H_ERRP (MSXTDB)
HookShowError = $FEFD

;; Called before an error's message.
;; Also: H_ERRF (MSXTDB)
HookErrorMessage = $FF02

;; Called before the prompt.
;; Also: H_READ (MSXTDB)
HookReady = $FF07

;; Called when a line is about to be typed.
;; Also: H_MAIN (MSXTDB)
HookMainLoop = $FF0C

;; Called for a typed or loaded line made into tokens, before it is stored or runs.
;; Also: H_DIRD (MSXTDB)
HookLineEntered = $FF11

;; Called after a program line changes.
;; Also: H_FINI (MSXTDB)
HookAfterLineChange = $FF16

;; Called after the program is linked again.
;; Also: H_FINE (MSXTDB)
HookLineChanged = $FF1B

;; Called before a line is made tokens.
;; Also: H_CRUN (MSXTDB)
HookCrunch = $FF20

;; Called when the tokenizer looks a word up.
;; Also: H_CRUS (MSXTDB)
HookCrunchWord = $FF25

;; Called when the tokenizer has found a word.
;; Also: H_ISRE (MSXTDB)
HookCrunchToken = $FF2A

;; Called for a word's token, before it is looked up among those that a line number may follow.
;; Also: H_NTFN (MSXTDB)
HookCrunchLineToken = $FF2F

;; Called when no word fits.
;; Also: H_NOTR (MSXTDB)
HookCrunchName = $FF34

;; Called by FOR.
;; Also: H_SNGF (MSXTDB)
HookForStatement = $FF39

;; Called before each statement.
;; Also: H_NEWS (MSXTDB)
HookNewStatement = $FF3E

;; Called when a statement is run.
;; Also: H_GONE (MSXTDB)
HookExecute = $FF43

;; Called when the next character is read.
;; Also: H_CHRG (MSXTDB)
HookNextCharacter = $FF48

;; Called by RETURN.
;; Also: H_RETU (MSXTDB)
HookReturnStatement = $FF4D

;; Called by PRINT.
;; Also: H_PRTF (MSXTDB)
HookPrintStatement = $FF52

;; Called at a comma in `PRINT`.
;; Also: H_COMP (MSXTDB)
HookPrintComma = $FF57

;; Called when PRINT ends.
;; Also: H_FINP (MSXTDB)
HookPrintEnd = $FF5C

;; Called when INPUT's reply is wrong.
;; Also: H_TRMN (MSXTDB)
HookInputError = $FF61

;; Called before each operand of an expression.
;; Also: H_FRME (MSXTDB)
HookFormula = $FF66

;; Called after an operand.
;; Also: H_NTPL (MSXTDB)
HookFormulaOperator = $FF6B

;; Called before an operand.
;; Also: H_EVAL (MSXTDB)
HookFormulaOperand = $FF70

;; Called before a function of one value other than SGN, INT and ABS.
;; Also: H_OKNO (MSXTDB)
HookMathFunction = $FF75

;; Called before a function's routine is found in BASIC's table of them.
;; Also: H_FING (MSXTDB)
HookFunctionCall = $FF7A

;; Called when a statement starts with a function's word other than `MID$`, STRIG and INTERVAL.
;; Also: H_ISMI (MSXTDB)
HookFunctionStatement = $FF7F

;; Called by WIDTH.
;; Also: H_WIDT (MSXTDB)
HookWidthStatement = $FF84

;; Called by LIST.
;; Also: H_LIST (MSXTDB)
HookListStatement = $FF89

;; Called before a word is listed.
;; Also: H_BUFL (MSXTDB)
HookListWord = $FF8E

;; Called before a value becomes an integer.
;; Also: H_FRQI (MSXTDB)
HookToInteger = $FF93

;; Called before line numbers become addresses.
;; Also: H_SCNE (MSXTDB)
HookLinesToPointers = $FF98

;; Called before a temporary string is freed.
;; Also: H_FRET (MSXTDB)
HookFreeTemporary = $FF9D

;; Called before a variable is looked up.
;; Also: H_PTRG (MSXTDB)
HookFindVariable = $FFA2

;; Called by the entry for reading and writing disk sectors.
;; Also: H_PHYD (MSXTDB)
HookDiskSectors = $FFA7

;; Called by the entry for formatting a disk.
;; Also: H_FORM (MSXTDB)
HookFormatDisk = $FFAC

;; Called by every error.
;; Also: H_ERRO (MSXTDB)
HookError = $FFB1

;; Called before a character goes to the printer.
;; Also: H_LPTO (MSXTDB)
HookPrinterOut = $FFB6

;; Called before the printer is asked if it is ready.
;; Also: H_LPTS (MSXTDB)
HookPrinterStatus = $FFBB

;; Called by SCREEN.
;; Also: H_SCRE (MSXTDB)
HookScreenStatement = $FFC0

;; Called by PLAY.
;; Also: H_PLAY (MSXTDB)
HookPlayStatement = $FFC5

;; The entry of the extended BIOS, by which programs reach a cartridge's services, with a device in D and a function in
;; E: five bytes, as for the hooks after it.
;; Also: FCALL (MSX2TH), EXTBIO (MSXDP)
HookExtended = $FFCA

;; What the V9938's registers 8 to 23 hold.
;; Also: RG8SAV (MSX2TH)
VdpRegister8 = $FFE7

;; What the V9958's register 25 holds.
;; Also: RG25SA (MSXTRH)
VdpRegister25 = $FFFA

;; Where the turbo R's change of the processor keeps the stack pointer.
SavedProcessorStack = $FFFD
