; retrocore: style=strict
;; The Monitor's entries that only the later IIc ROMs' firmware calls, for its mini-assembler, its step command and its
;; ways between the ROM banks.

;; `BASIC`'s cold start.
BasicColdStart = $E000

;; The Monitor's disassembler.
.scope Disassembler

;; Decoding an opcode.
.scope Decode

;; Inherit: <Monitor:Disassembler::Decode::Opcode>
Opcode = $F88E

.endscope

;; Inherit: <Monitor:Disassembler::PrintInstruction>
PrintInstruction = $F8D0

;; Inherit: <Monitor:Disassembler::OPERAND_DOLLAR>
OPERAND_DOLLAR = $80

;; Inherit: <Monitor:Disassembler::OPERAND_IMMEDIATE>
OPERAND_IMMEDIATE = $20

;; Inherit: <Monitor:Disassembler::RELATIVE_FORMAT>
RELATIVE_FORMAT = $9D

;; Inherit: <Monitor:Disassembler::FORMAT_POSITIONS>
FORMAT_POSITIONS = 6

.endscope

;; Inherit: <Monitor:PrintThreeBlanks>
PrintThreeBlanks = $F948

;; Inherit: <Monitor:PrintBlanks>
PrintBlanks = $F94A

;; The address of the instruction after the one at <ProgramCounter>/<ProgramCounterHigh>.
.scope NextInstruction

;; Inherit: <Monitor:NextInstruction>
Next = $F953

;; Inherit: <Monitor:NextInstruction::AddLength>
AddLength = $F954

;; Inherit: <Monitor:NextInstruction::AddA>
AddA = $F956

.endscope

;; Inherit: <Monitor:FormatCharacter2>
FormatCharacter2 = $F9B4

;; Inherit: <Monitor:FormatCharacter1>
FormatCharacter1 = $F9BA

;; Inherit: <Monitor:MnemonicsLeft>
MnemonicsLeft = $F9C0

;; Inherit: <Monitor:MnemonicsRight>
MnemonicsRight = $FA00

;; The Monitor's reset, at the processor's reset vector.
ResetEntry = $FA62

;; Showing the program's registers.
.scope ShowRegisters

;; Prints the registers saved by <SaveRegisters> on the same line, without a Return first.
NoReturn = $FADA

.endscope

;; Inherit: <Monitor:InitDisplay>
InitDisplay = $FB2F
.if ROM_VERSION = 5

;; Has the second ROM bank count A down as <Monitor:Delay> does on the other models: the Monitor's `Delay::RomBank`.
DelayInSecondBank = $FCAC
.endif

;; The start at power-up.
.scope Startup

;; Spoils any program in memory for a power-up: the Monitor's `Startup::ClearMemory`.
ClearMemory = $FCCA

.endscope

;; Inherit: <Monitor:GetLineAfterReturn>
GetLineAfterReturn = $FD67

;; Setting <ProgramCounter>/<ProgramCounterHigh> from <Address1>.
.scope SetPcFromA1

;; Sets it when X is 1.
;; In: X = 1 when the command gave an address, 0 when not
IfGiven = $FE75

;; Inherit: <Monitor:SetPcFromA1::Loop>
Loop = $FE78

.endscope

;; Inherit: <Monitor:Beep>
Beep = $FF3A

;; Inherit: <Monitor:RestoreRegisters>
RestoreRegisters = $FF3F

;; Inherit: <Monitor:SaveRegisters>
SaveAllRegisters = $FF4A

;; The digits of a hexadecimal number.
.scope Commands

;; Shifting a digit into the number.
.scope ShiftDigit

;; Inherit: <Monitor:Commands::ShiftDigit>
Digit = $FF8A

;; Inherit: <Monitor:Commands::ShiftDigit::NextBit>
NextBit = $FF90

.endscope

.endscope

;; Inherit: <Monitor:ReadHexNumber>
ReadHexNumber = $FFA7

;; Inherit: <Monitor:ClearMode>
ClearMode = $FFC7
