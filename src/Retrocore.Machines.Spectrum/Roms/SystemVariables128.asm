; retrocore: style=strict

;; The routines and variables of 128 BASIC and +3 BASIC from $5B00 to $5BFF, where 48 BASIC has the printer's buffer.
;;
;; The routines go from one ROM to another, so they have to be in RAM. The editor's ROM copies them there at the start.

;; Exchanges the ROM with 48 BASIC in it and the editor's: ROM 1 and ROM 0 of the 128 and +2, and ROM 3 and ROM 0 of the
;; +2A and +3. It returns in the new one.
;; Keeps: AF, BC, DE, HL
;; Also: SWAP (SPECP2, SPECP3)
SwapRom = $5B00

.if MODEL != MODEL_PLUS3

;; Comes back to the editor's ROM from a routine of the ROM with 48 BASIC, to <ReturnAddress>.
;; Keeps: AF, BC, DE, HL
;; Also: YOUNGER (SPECP2)
ReturnFromBasicRom = $5B14
;; Puts the editor's ROM in place after an error, and goes to <ErrorRoutine>.
;; Also: ONERR (SPECP2)
HandleError = $5B1D
;; Reads a byte from the RS232 port, for the printer's channel, with any ROM in place.
;; Out: carry = set if there is a character in A
;; Also: PIN (SPECP2)
SerialInput = $5B2F
;; Sends a character through the RS232 port, or a token's word, for the printer's channel, with any ROM in place.
;; In: A = the character
;; Also: POUT (SPECP2)
SerialOutput = $5B34
;; Comes back from the editor's ROM to the ROM that called <SerialInput> or <SerialOutput>, with its bank register on
;; the stack.
;; Keeps: DE, HL
;; Also: POUT2 (SPECP2)
SerialDone = $5B4A

.else

;; Exchanges ROM 3 and ROM 1, as the second half of <SwapRom>, with interrupts off, and AF and BC on the stack. It
;; returns in the new one, with interrupts on.
;; Keeps: DE, HL
;; Also: STOO (SPECP3)
SwapSyntaxRom = $5B10
;; Comes back to ROM 0 from a routine of ROM 3, to <ReturnAddress>.
;; Keeps: AF, BC, DE, HL
;; Also: YOUNGER (SPECP3)
ReturnFromBasicRom = $5B21
;; Comes back to ROM 1 from a routine of ROM 3, to <ReturnAddress>.
;; Keeps: AF, BC, DE, HL
;; Also: REGNUOY (SPECP3)
ReturnToSyntaxRom = $5B2A
;; Puts ROM 1 in place after an error, and goes to its error routine.
;; Also: ONERR (SPECP3)
HandleError = $5B3A
;; HL while the ROMs are exchanged.
;; Also: OLDHL (SPECP3)
SavedHL = $5B52
;; BC while the ROMs are exchanged.
;; Also: OLDBC (SPECP3)
SavedBC = $5B54
;; AF while the ROMs are exchanged.
;; Also: OLDAF (SPECP3)
SavedAF = $5B56

.endif

;; The address of the routine in the ROM with 48 BASIC that another ROM calls.
;; Also: TARGET (SPECP2, SPECP3)
CallTarget = $5B58

;; Where the call goes back to.
;; Also: RETADDR (SPECP2, SPECP3)
ReturnAddress = $5B5A

;; What was last written to <BankPort>.
;; Also: BANKM (SPECP2, SPECP3)
BankSwitch = $5B5C

;; An `RST $08`, with <PassedError> after it. The other ROMs make an error of 48 BASIC's by
;; calling it.
;; Also: RAMRST (SPECP2, SPECP3)
ErrorRestart = $5B5D

;; The error's code.
;; Also: RAMERR (SPECP2, SPECP3)
PassedError = $5B5E

;; How long a bit takes on the RS232 port, in 26 T-states.
;; Also: BAUD (SPECP2, SPECP3)
BitTime = $5B5F

;; Whether a second byte came through the RS232 port while the first one was read, and then the byte.
;; Also: SERFL (SPECP2, SPECP3)
SecondByte = $5B61

;; The column that the printer is in.
;; Also: COL (SPECP2, SPECP3)
PrintPosition = $5B63

;; The printer's columns, 80 to start with.
;; Also: WIDTH (SPECP2, SPECP3)
PrintWidth = $5B64

;; How many operands of a control character the printer's channel still waits for.
;; Also: TVPARS (SPECP2, SPECP3)
OperandsLeft = $5B65

;; More flags of 128 BASIC.
;; Also: FLAGS3 (SPECP2, SPECP3)
MachineFlags = $5B66

.if MODEL != MODEL_PLUS3

;; Bit 0 of <MachineFlags>. The keypad gives digits and signs, not the editor's keys.
KEYPAD_DIGITS = 0
;; Bit 1 of <MachineFlags>. A program was loaded that starts by itself.
STARTS_ITSELF = 1
;; Bit 2 of <MachineFlags>. A file is being written on the RAM disk.
WRITING_FILE = 2
;; Bit 3 of <MachineFlags>. The statement is for the RAM disk, as it has a `!`.
ON_RAM_DISK = 3
;; Bit 4 of <MachineFlags>. The statement is LOAD.
IS_LOAD = 4
;; Bit 5 of <MachineFlags>. The statement is SAVE.
IS_SAVE = 5
;; Bit 6 of <MachineFlags>. The statement is MERGE.
IS_MERGE = 6
;; Bit 7 of <MachineFlags>. The statement is VERIFY.
IS_VERIFY = 7

;; A file's name on the RAM disk, with spaces after it.
;; Also: N_STR1 (SPECP2)
FileName = $5B67

;; A `FileHeader`, for a statement with the RAM disk.
;;
;; `PrintScreen` has its counts here, and other routines their numbers.
;; Also: HD_00 (SPECP2)
FileType = $5B71
;; The header's `FileHeader::LENGTH`.
;; Also: HD_0B (SPECP2)
FileLength = $5B72
;; The header's `FileHeader::START`.
;; Also: HD_0D (SPECP2)
FileStart = $5B74
;; The header's `FileHeader::PROGRAM_LENGTH`.
;; Also: HD_0F (SPECP2)
FileProgramLength = $5B76
;; The header's `FileHeader::LINE`.
;; Also: HD_11 (SPECP2)
FileLine = $5B78

;; A second `FileHeader`, for what the statement gave, while the file's own is in <FileType>.
;; Also: SC_00 (SPECP2)
WantedType = $5B7A
;; That header's `FileHeader::LENGTH`.
;; Also: SC_0B (SPECP2)
WantedLength = $5B7B
;; That header's `FileHeader::START`.
;; Also: SC_0D (SPECP2)
WantedStart = $5B7D
;; That header's `FileHeader::PROGRAM_LENGTH`.
;; Also: SC_0F (SPECP2)
WantedProgramLength = $5B7F

;; BASIC's stack pointer while <EditorStack> is in use, or the editor's while it isn't.
;; Also: OLDSP (SPECP2)
OtherStack = $5B81

;; The RAM disk's first free `DiskEntry`, in page 7.
;; Also: SFNEXT (SPECP2)
NextDiskEntry = $5B83

;; The RAM disk's free bytes, in three bytes.
;; Also: SFSPACE (SPECP2)
DiskSpace = $5B85

;; The keypad's 24 bits, a bit for each key; in the first byte, while it is started, 0 or 1 for whether it has begun,
;; and then <KEYPAD_READY>. The second byte counts the scans until it is ready.
;; Also: ROW01 (SPECP2), ROW23 (SPECP2), ROW45 (SPECP2)
KeypadState = $5B88

;; Where <HandleError> goes in the editor's ROM.
;; Also: SYNRET (SPECP2)
ErrorRoutine = $5B8B

;; The last value that an expression typed on its own has given, in five bytes.
;; Also: LASTV (SPECP2)
LastValue = $5B8D

;; The line that is being renumbered.
;; Also: RNLINE (SPECP2)
RenumberedLine = $5B92

;; The number that the first line gets.
;; Also: RNFIRST (SPECP2)
FirstNewNumber = $5B94

;; The distance between the new numbers.
;; Also: RNSTEP (SPECP2)
NewNumberStep = $5B96

;; A part of a file on its way to or from the RAM disk, in `PART_BUFFER_SIZE` bytes, or the two characters for the
;; colored stripes.
;; Also: STRIP1 (SPECP2)
PartBuffer = $5B98

;; The stack of the editor and the RAM disk, which grows down from here.
;; Also: TSTACK (SPECP2)
EditorStack = $5BFF

; <Renumber> has its variables where those of files are.

;; Where the line after the one that is being renumbered is.
RenumberNext = $5B6B
;; The characters of a line's number before, and then what the line grows by.
RenumberGrowth = $5B71
;; The digits of the line's new number.
RenumberDigits = $5B73
;; The line that `CountLines` counts to.
RenumberTarget = $5B77
;; Where the line's number is in the statement.
RenumberPlace = $5B79

.else

;; What was last written to <PlusPort>.
;; Also: BANK678 (SPECP3)
PlusSwitch = $5B67

;; Bit 0 of <MachineFlags>. The keypad gives digits and signs, not the editor's keys: these machines have no keypad.
KEYPAD_DIGITS = 0
;; Bit 1 of <MachineFlags>. On the 128, a program was loaded that starts by itself. Nothing uses it here.
STARTS_ITSELF = 1
;; Bit 2 of <MachineFlags>. The printer gets the words of tokens, not their bytes.
PRINT_WORDS = 2
;; Bit 3 of <MachineFlags>. The printer is on the RS232 port, not on the parallel one.
PRINT_SERIAL = 3
;; Bit 4 of <MachineFlags>. There is a disk drive: the machine is a +3.
HAS_DISK = 4
;; Bit 5 of <MachineFlags>. There is a drive B.
HAS_DRIVE_B = 5
;; Bit 6 of <MachineFlags>. CAT shows the files' attributes, and the files with `S` too.
CAT_EXPANDED = 6
;; Bit 7 of <MachineFlags>. +3DOS is set up.
DOS_STARTED = 7

;; While COPY prints the screen: the column.
;; Also: XLOC (SPECP3)
PrintedColumn = $5B68
;; While COPY prints the screen: the line.
;; Also: YLOC (SPECP3)
PrintedLine = $5B69

;; BASIC's stack pointer while <EditorStack> is in use, or the editor's while it isn't.
;; Also: OLDSP (SPECP3)
OtherStack = $5B6A

;; The address in ROM 1 that an error goes to, or a routine's return.
;; Also: SYNRET (SPECP3)
ErrorRoutine = $5B6C

;; The value that an expression typed without a statement gave last, in five bytes.
;; Also: LASTV (SPECP3)
LastValue = $5B6E

;; Where the length of the line that is being renumbered is.
;; Also: RCLINE (SPECP3)
RenumberedLine = $5B73
;; The first of the new numbers.
;; Also: RCSTART (SPECP3)
FirstNewNumber = $5B75
;; The distance between the new numbers.
;; Also: RCSTEP (SPECP3)
NewNumberStep = $5B77

;; The drive for LOAD, VERIFY and MERGE without one: `A`, `B`, `M`, or `T` for the tape.
;; Also: LODDRV (SPECP3)
LoadDrive = $5B79
;; The drive for SAVE without one.
;; Also: SAVDRV (SPECP3)
SaveDrive = $5B7A

;; How far the printer's paper goes for each line that COPY EXP prints, which is two columns of the screen's dots, in
;; 216ths of an inch.
;; Also: DUMPLF (SPECP3)
CopyLineFeed = $5B7B

;; The two characters for the colored stripes. The stack below <EditorStack> can grow over them.
;; Also: STRIP1 (SPECP3), STRIP2 (SPECP3)
PartBuffer = $5B7C

;; The stack of the editor and the disk routines, which grows down from here.
;; Also: TSTACK (SPECP3)
EditorStack = $5BFF

; <Renumber>'s other variables.

;; The characters of a line's number before, and then what the line grows by.
RenumberGrowth = $5B8B
;; The digits of the line's new number.
RenumberDigits = $5B8D
;; The line that `CountLines` counts to.
RenumberTarget = $5B91
;; Where the line's number is in the statement.
RenumberPlace = $5B93
;; Where the line after the one that is being renumbered is.
RenumberNext = $5B95

;; The time until the disk drives' motor stops, in two interrupts, or 0 while it is off or on for longer. It is in page
;; 7.
MotorTimer = $E600

.endif
