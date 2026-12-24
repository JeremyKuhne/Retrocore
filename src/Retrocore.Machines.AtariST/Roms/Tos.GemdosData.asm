; retrocore: style=strict
;; TOS 1.04: GEMDOS'S DATA
;;
;; The tables and texts of GEMDOS.

;; The keys that <EditLine> has a routine for: eight longs, the last 0.
LineKeys:
    Long BACKSPACE
    Long LINE_FEED
    Long RETURN
    Long $12 ; Control with R
    Long $15 ; Control with U
    Long $18 ; Control with X
    Long DELETE
    Long 0

;; The addresses of the routines, the last for all other keys.
LineKeyRoutines:
    Long EditLine::RemoveOne
    Long EditLine::EndLine
    Long EditLine::EndLine
    Long EditLine::ShowAgain
    Long EditLine::StartAgain
    Long EditLine::RemoveAll
    Long EditLine::RemoveOne
    Long EditLine::AddCharacter

;; For each number of bits from 0 to 15, a word with so many low bits set.
BitMasks:
    .dbyt 0, $0001, $0003, $0007, $000F, $001F, $003F, $007F
    .dbyt $00FF, $01FF, $03FF, $07FF, $0FFF, $1FFF, $3FFF, $7FFF

;; The long -1, for <FindEntry>.
FromTheStart:
    Long $FFFFFFFF

;; The start of a directory's entry for itself, up to the time: the name, and 0 for the rest.
DotEntry:
    .byte ".          "
    .res 11, 0

;; The start of its entry for the directory that it is in, in the same way.
DotDotEntry:
    .byte "..         "
    .res 11, 0

;; The pattern `*.*`.
AllNames:
    .byte "*.*", 0

;; What <HaltOutOfMemory> says.
OutOfMemoryText:
    .byte ESCAPE, "H*** OUT OF INTERNAL MEMORY:", ESCAPE, "K", RETURN, LINE_FEED, "*** USE FOLDR100.PRG TO GET MORE."
    .byte ESCAPE, "K", RETURN, LINE_FEED, ESCAPE, "K", LINE_FEED, ESCAPE, "K", LINE_FEED, "*** SYSTEM HALTED ***"
    .byte ESCAPE, "K", 0

.if TOS_VERSION >= $162
;; The two lists of <Memory> for <MoveBlockRecord>: the free blocks' and the used ones'.
BlockLists:
    Long Memory + MemoryPool::FREE
    Long Memory + MemoryPool::USED
.endif

;; The address <GemdosStackEnd>, a long.
GemdosStack:
    Long GemdosStackEnd

;; The days of each month from January's word on, with one before it. February has 28.
MonthDays:
    .dbyt 0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31

;; GEMDOS's calls (<GemdosCall>), by their numbers.
GemdosCalls:
    Long TerminateWithout ; $00
    .dbyt 0
    Long ReadInput ; $01
    .dbyt USES_HANDLE | 0
    Long WriteOutput ; $02
    .dbyt USES_HANDLE | 1
    Long ReadSerial ; $03
    .dbyt USES_HANDLE | 2
    Long WriteSerial ; $04
    .dbyt USES_HANDLE | 2
    Long WritePrinter ; $05
    .dbyt USES_HANDLE | 3
    Long ReadOrWriteRaw ; $06
    .dbyt USES_HANDLE | 0
    Long ReadRaw ; $07
    .dbyt USES_HANDLE | 0
    Long ReadUnseen ; $08
    .dbyt USES_HANDLE | 0
    Long WriteLine ; $09
    .dbyt USES_HANDLE | 1
    Long ReadLine ; $0A
    .dbyt USES_HANDLE | 0
    Long HasStandardInput ; $0B
    .dbyt USES_HANDLE | 0
    Long RefuseCall ; $0C
    .dbyt 0
    Long RefuseCall ; $0D
    .dbyt 0
    Long SetDrive ; $0E
    .dbyt 0
    Long RefuseCall ; $0F
    .dbyt 0
    Long CanWriteOutput ; $10
    .dbyt USES_HANDLE | 1
    Long CanPrint ; $11
    .dbyt USES_HANDLE | 3
    Long HasSerialInput ; $12
    .dbyt USES_HANDLE | 2
    Long CanWriteSerial ; $13
    .dbyt USES_HANDLE | 2
    Long RefuseCall ; $14
    .dbyt 0
    Long RefuseCall ; $15
    .dbyt 0
    Long RefuseCall ; $16
    .dbyt 0
    Long RefuseCall ; $17
    .dbyt 0
    Long RefuseCall ; $18
    .dbyt 0
    Long GetDrive ; $19
    .dbyt 0
    Long SetMatchAddress ; $1A
    .dbyt 1
    Long RefuseCall ; $1B
    .dbyt 0
    Long RefuseCall ; $1C
    .dbyt 0
    Long RefuseCall ; $1D
    .dbyt 0
    Long RefuseCall ; $1E
    .dbyt 0
    Long RefuseCall ; $1F
    .dbyt 0
    Long RefuseCall ; $20
    .dbyt 0
    Long RefuseCall ; $21
    .dbyt 0
    Long RefuseCall ; $22
    .dbyt 0
    Long RefuseCall ; $23
    .dbyt 0
    Long RefuseCall ; $24
    .dbyt 0
    Long RefuseCall ; $25
    .dbyt 0
    Long RefuseCall ; $26
    .dbyt 0
    Long RefuseCall ; $27
    .dbyt 0
    Long RefuseCall ; $28
    .dbyt 0
    Long RefuseCall ; $29
    .dbyt 0
    Long GetSystemDate ; $2A
    .dbyt 0
    Long SetSystemDate ; $2B
    .dbyt 0
    Long GetSystemTime ; $2C
    .dbyt 0
    Long SetSystemTime ; $2D
    .dbyt 0
    Long RefuseCall ; $2E
    .dbyt 0
    Long GetMatchAddress ; $2F
    .dbyt 0
    Long GetVersion ; $30
    .dbyt 0
    Long TerminateAndStay ; $31
    .dbyt 1
    Long RefuseCall ; $32
    .dbyt 0
    Long RefuseCall ; $33
    .dbyt 0
    Long RefuseCall ; $34
    .dbyt 0
    Long RefuseCall ; $35
    .dbyt 0
    Long GetFreeSpace ; $36
    .dbyt 1
    Long RefuseCall ; $37
    .dbyt 0
    Long RefuseCall ; $38
    .dbyt 0
    Long MakeDirectory ; $39
    .dbyt 1
    Long DeleteDirectory ; $3A
    .dbyt 1
    Long SetDirectory ; $3B
    .dbyt 1
    Long CreateAndOpen ; $3C
    .dbyt 1
    Long Open ; $3D
    .dbyt 1
    Long CloseHandle ; $3E
    .dbyt 0
    Long Read ; $3F
    .dbyt USES_HANDLE | 2
    Long Write ; $40
    .dbyt USES_HANDLE | 2
    Long DeleteFile ; $41
    .dbyt 1
    Long Seek ; $42
    .dbyt USES_HANDLE | 1
    Long GetOrSetAttributes ; $43
    .dbyt 1
    Long RefuseCall ; $44
    .dbyt 0
    Long CopyHandle ; $45
    .dbyt 0
    Long RedirectHandle ; $46
    .dbyt 0
    Long GetDirectory ; $47
    .dbyt 1
    Long Allocate ; $48
    .dbyt 1
    Long Free ; $49
    .dbyt 1
    Long ShrinkBlock ; $4A
    .dbyt 2
    Long Execute ; $4B
    .dbyt 3
    Long Terminate ; $4C
    .dbyt 0
    Long RefuseCall ; $4D
    .dbyt 0
    Long FindFirstFile ; $4E
    .dbyt 1
    Long FindNextFile ; $4F
    .dbyt 0
    Long RefuseCall ; $50
    .dbyt 0
    Long RefuseCall ; $51
    .dbyt 0
    Long RefuseCall ; $52
    .dbyt 0
    Long RefuseCall ; $53
    .dbyt 0
    Long RefuseCall ; $54
    .dbyt 0
    Long RefuseCall ; $55
    .dbyt 0
    Long RenameFile ; $56
    .dbyt 2
    Long GetOrSetTime ; $57
    .dbyt 1

;; What the six standard handles stand for in the first base page, and again once a program has closed one. A program
;; that another starts has its caller's.
StandardHandles:
    .byte -1 & $FF, -1 & $FF, -2 & $FF, -3 & $FF, -1 & $FF, -1 & $FF

;; The parts of <RunGemdosCall> for the calls 1 to 19 when a standard handle stands for a file: longs.
HandleCalls:
    Long RunGemdosCall::DoRead ; 1
    Long RunGemdosCall::DoWrite ; 2
    Long RunGemdosCall::DoRead ; 3
    Long RunGemdosCall::DoWrite ; 4
    Long RunGemdosCall::DoWrite ; 5
    Long RunGemdosCall::DoRawIo ; 6
    Long RunGemdosCall::DoRead ; 7
    Long RunGemdosCall::DoRead ; 8
    Long RunGemdosCall::DoWriteLine ; 9
    Long RunGemdosCall::DoReadLine ; 10
    Long RunGemdosCall::DoInputStatus ; 11
    Long RunGemdosCall::IsDevice ; 12
    Long RunGemdosCall::IsDevice ; 13
    Long RunGemdosCall::IsDevice ; 14
    Long RunGemdosCall::IsDevice ; 15
    Long RunGemdosCall::DoOutputStatus ; 16
    Long RunGemdosCall::DoOutputStatus ; 17
    Long RunGemdosCall::DoInputStatus ; 18
    Long RunGemdosCall::DoOutputStatus ; 19

;; `CON:`.
ConsoleName:
    .byte "CON:", 0

;; `con:`.
LowerConsoleName:
    .byte "con:", 0

;; `AUX:`.
SerialName:
    .byte "AUX:", 0

;; `aux:`.
LowerSerialName:
    .byte "aux:", 0

;; `PRN:`.
PrinterName:
    .byte "PRN:", 0

;; `prn:`.
LowerPrinterName:
    .byte "prn:", 0
