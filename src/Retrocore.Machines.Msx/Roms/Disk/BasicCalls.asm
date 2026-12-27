; retrocore: style=strict

; Places in BASIC that the disk ROMs call or go on at. All MSX computers have them at the same addresses, since this
; BASIC's ROM was the model for the rest. `Msx.asm` has the routines, some with other names.

; The places, all in the ROM in slot 0.
.scope Basic

;; Subtracts the <Argument> from the <Accumulator>, both with 14 digits.
;; Also: DECSUB (MSX2TH)
SubtractDouble = $268C

;; Adds the <Argument> to the <Accumulator>, both with 14 digits.
;; Also: DECADD (MSX2TH)
AddDouble = $269A

;; Divides the <Accumulator> by the <Argument>, both with 14 digits.
;; Also: DECDIV (MSX2TH)
DivideDouble = $289F

;; Copies a number of the type in <ValueType> from DE to HL.
;; Also: VMOVE (GWBAS, MSX2TH)
CopyNumber = $2EF3

;; Copies the number at HL to the <Accumulator>.
;; Also: VMOVFM (GWBAS, MSX2TH)
LoadNumber = $2F08

;; Copies the <Accumulator> to HL.
;; Also: VMOVMF (GWBAS, MSX2TH)
StoreNumberAtHl = $2F10

;; Puts the integer HL into the <Accumulator>.
;; Also: MAKINT (GWBAS)
StoreInteger = $2F99

;; Converts the <Accumulator> from 6 digits to 14.
SingleToDouble = $3042

;; Rounds a number down to a whole one, as `INT` does, with carry clear for one of 14 digits.
RoundDown = $30D1

;; Multiplies the <Accumulator> by the number of 6 digits in BC and DE.
MultiplySingle = $325C

;; A zero: also the descriptor of an empty string, of which only the length counts.
EmptyText = $3FD6

;; Reports the error whose code is in E.
ReportError = $406F

;; Goes to BASIC's prompt.
WarmStart = $409B

;; Takes the line of text in <LineBuffer> as typed at the prompt.
HaveLine = $4173

;; Sets the links between the program's lines.
;; Also: LINKER (GWBAS)
LinkProgram = $4253

;; Goes on with the statement at HL.
NextStatement = $4601

;; Reads the next character of BASIC's text, as <Bios::NextCharacter> does.
GetNextCharacter = $4666

;; Puts HL, without a sign, into the <Accumulator> as a number of 6 digits.
;; Also: FLTLIN (GWBAS)
FloatLine = $46FF

;; Works out an expression as an integer that isn't negative, in DE.
;; Also: INTID2 (GWBAS)
EvaluateIndex = $4756

;; Reports Illegal function call. The addresses for `USR` are this one at the start.
IllegalFunctionCall = $475A

;; Sends BASIC's output to the screen again.
EndPrint = $4AFF

;; Works out the expression after an equals sign.
EvaluateAfterEqual = $4C5F

;; Works out the expression at HL.
;; Also: FRMEVL (GWBAS)
EvaluateExpression = $4C64

;; Converts the <Accumulator> to the type in A.
;; Also: DOCNVF (GWBAS)
ConvertToType = $517A

;; Works out the expression at HL as an integer, in DE.
EvaluateInteger = $520F

;; Works out the expression after the next character as a byte, in A and E.
SkipAndEvaluateByte = $521B

;; Works out the expression at HL as a byte, in A and E.
;; Also: GETBYT (GWBAS)
EvaluateByte = $521C

;; Converts the <Accumulator> to a byte, in A and E.
;; Also: CONINT (GWBAS)
ConvertToByte = $521F

;; Converts the <Accumulator> to text, with HL as the text's address.
NumberToText = $537B

;; Works out the expression at HL as an address, in DE.
;; Also: FRMQNT (GWBAS)
EvaluateAddress = $542F

;; Converts the <Accumulator> to an address, in DE.
ConvertToAddress = $5432

;; Changes the addresses of lines in the program's text back to their numbers.
;; Also: SCCPTR (GWBAS)
ToNumbers = $54F7

;; Sets the flags for the type in <ValueType>, as <Bios::GetValueType> does.
TestValueType = $5597

;; Finds or makes the variable whose name is at HL, with its address in DE.
;; Also: PTRGET (GWBAS)
FindVariable = $5EA4

;; Makes room for a string of A characters, with its descriptor in <NewDescriptor>.
;; Also: STRINI (GWBAS)
ReserveString = $6627

;; Makes room for A characters, at DE.
;; Also: GETSPA (GWBAS)
ReserveSpace = $668E

;; Frees the string in the <Accumulator>, with its descriptor's address in HL.
;; Also: FRESTR (GWBAS)
FreeStringOperand = $67D0

;; Works out a file's name: the device goes to D, and the rest to <FileName>.
ParseFileName = $6A0E

;; Finds the block of file A, in HL.
FindFile = $6A6D

;; Opens file A in the mode E on the device D.
OpenFile = $6AFA

;; Closes file A.
CloseFile = $6B24

;; Closes all files.
CloseAllFiles = $6C1C

;; Where `INPUT #` goes on once it has put the character after an item back into the file.
;; Also: NOSKCR (GWBAS)
RestoreAfterPutBack = $6E41

;; Where `BSAVE` goes on once it has the file's name, for the cassette.
SaveBinary = $6E95

;; Where `BLOAD` goes on once it has the file's name, for the cassette.
LoadBinary = $6EC9

;; Where `BLOAD` ends, and runs the program if it was asked to.
FinishBload = $6EF4

;; Works out an address, for `BSAVE` and `BLOAD`.
EvaluateBinaryAddress = $6F0B

;; Where the routine that looks for a device's name goes on if there may be one.
NameWithoutDevice = $6F1D

;; Starts a new line unless the screen is at the start of one.
StartNewLine = $7323

;; Starts a new line.
PrintNewLine = $7328

;; Where BASIC goes on once a program is loaded, and runs it if it was asked to.
EndLoad = $739A

;; Where BASIC's start goes on once it has called the cartridges.
AfterCartridges = $7D17

;; The start's call that sets the screen for its first text.
ScreenCall = $7D2E

;; Where the start shows its first text.
Title = $7D31

;; Where the start looks for a BASIC program in a cartridge, and runs it.
FindRomProgram = $7DE9

;; Where the start runs a BASIC program in a cartridge.
RunRomProgram = $7E14

.endscope
