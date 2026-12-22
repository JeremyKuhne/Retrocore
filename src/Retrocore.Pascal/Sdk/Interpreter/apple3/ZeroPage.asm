; retrocore: style=strict
;; Zero page: the p-machine's registers, the handlers' working storage, and where the data and the segments are.
;;
;; SOS gives the interpreter a zero page of its own, at <ZeroPage>. A pointer's X-byte, the byte <XBytes> above its
;; high byte, says which banks an indirect instruction reaches through it: with bit 7 set, the bank in bits 0-3 at
;; $0000-$7FFF and the next above it. The pages under $1600 to $16FF keep the X-bytes, so the X-byte of a pointer P is
;; at `XBytes+P+1`.

;; The interpreter's zero page, in the memory that is always switched in.
ZeroPage = $1A00

;; The X-bytes of the interpreter's zero page.
XBytes = $1600

; The p-machine's registers, with UCSD's names.

;; GlobalFrame: the outer block's mark stack frame, whose globals <LDO at Pcodes::LoadGlobal>,
;; <SRO at Pcodes::StoreGlobal> and <LAO at Pcodes::LoadGlobalAddress> reach.
;; Also: BASE (A3PTRM)
GlobalFrame = $50

;; LocalFrame: the current procedure's mark stack frame, whose locals <LDL at Pcodes::LoadLocal>,
;; <STL at Pcodes::StoreLocal> and <LLA at Pcodes::LoadLocalAddress> reach.
;; Also: MP (A3PTRM)
LocalFrame = $52

;; JumpTable: the current procedure's attributes, at the end of its code.
;; Also: JTAB (A3PTRM)
JumpTable = $54

;; ProcedureDictionary: the current segment's procedure dictionary, its last word.
;; Also: SEG (A3PTRM)
ProcedureDictionary = $56

;; InstructionPointer: the next p-code.
;; Also: IPC (A3PTRM)
InstructionPointer = $58

;; HeapTop: the heap's top. <NEW at StandardProcedures::New> allocates up from it.
;; Also: NP (A3PTRM)
HeapTop = $5A

;; ProgramStackTop: the program stack's bottom. Each call takes its frame below it, and the stack overflows when
;; ProgramStackTop comes down to <HeapTop>.
;; Also: KP (A3PTRM)
ProgramStackTop = $5C

;; The constant strings the program has pushed the addresses of with <LSA at Pcodes::LoadStringAddress>: the last one's
;; entry on the program stack, or 0.
;; Also: STRP (A3PTRM)
StringList = $5E

; Working storage the handlers share. Routines that use a byte for something of their own give it a name in their
; scope, as Divisor = Work1 in division.

;; A big operand times 2, as <GetBig> leaves it: the byte offset of the word it numbers.
Offset = $60

;; The mark stack frame <FindFrame> finds.
Frame = $64

;; A variable's address, as the load and store handlers work it out; and working storage for <Multiply> and <Divide>.
Address = $66

;; A byte of working storage.
Scratch = $68

;; The high byte of a pointer to the byte of the stack that <Scratch> gives the place of, which <Initialize> sets.
StackPointerPage = Scratch + 1

;; Where a move copies from.
Source = $6A

;; Where a move copies to.
Target = $6C

;; Which comparison the comparison handlers make, for the routines they share.
Comparison = $6E

;; Not 0 once the break key has been pressed: <Fetch> looks at it before each p-code, and goes to
;; <ExecutionError::Interrupted>.
BreakFlag = $70

;; A pointer the handlers share.
Pointer = $76

;; A second pointer the handlers share.
Pointer2 = $78

;; The number of the procedure a call is calling.
ProcedureNumber = $7A

;; The buffer a unit call reads into or writes from.
;; Also: DATAAREA (UCSD20IO)
Buffer = $7C

;; The attributes of the procedure a call is calling.
Procedure = $7E

;; The mark stack frame a call builds.
Mark = $80

;; The floating-point routines' result, an unpacked real of 6 bytes (see <REAL_SIGN>).
Result = $82

;; A word of working storage.
Work1 = $88

;; A second word of working storage.
Work2 = $8A

;; A third word of working storage.
Work3 = $8C

;; A fourth word of working storage.
Work4 = $8E

;; A caller's return address, kept while a routine pulls its arguments from under it.
ReturnAddress = $90

;; A segment's procedure dictionary, while it is being read in and relocated.
Dictionary = $92

; The data, and the devices.

;; Where the data starts: the bottom of the heap, in the lowest page of the banks its X-byte gives. Every pointer to
;; data takes its X-byte from here.
DataBase = $98

;; Where the data ends: the top of the program stack, just below SYSCOM.
DataTop = $9A

;; SYSCOM's address: see <SyscomRecord>.
SyscomPointer = $9C

;; The number SOS gave SYSTEM.PASCAL when <Initialize> opened it.
SystemFile = $9E

;; The memory <Initialize> takes for SOS's buffer for SYSTEM.PASCAL, 4 pages.
SystemFileBuffer = $9F

;; Not 0 for <ShowMessage> to wait for Return after its message.
WaitsForReturn = $A1

;; The data's memory, as SOS found it: the bank and page it starts at.
DataFirst = $A3

;; The bank and page it ends at.
DataLast = $A5

;; The number of its SOS segment.
DataSegment = $A7

;; The bank the interpreter runs in.
InterpreterBank = $A8

;; Each character unit's DLE state, a byte for each unit from unit 0: DleFlags+1 is the console's and DleFlags+6
;; the printer's.
DleFlags = $C7
