; retrocore: style=strict
;; Constants: numbers with a meaning in the p-machine and its system.

.include <ascii.inc>

; The file.

;; Where the interpreter loads: for each build, far enough below SOS for it to fit. SOS starts at $B800, but for
;; the build before 1.0 at $C000: it runs under SOS 1.0.
.if SYSTEM_UTILITIES
LOAD_ADDRESS = $830E
.elseif VERSION >= 120
LOAD_ADDRESS = $720E
.elseif VERSION >= 110
LOAD_ADDRESS = $730E
.elseif VERSION >= 100
LOAD_ADDRESS = $760E
.else
LOAD_ADDRESS = $84FD
.endif

;; The size of the file's header: SOS's label for an interpreter, then three words.
FILE_HEADER_SIZE = 14

; The opcodes.

;; The first opcode <OpcodeTable> has a routine for. The ones below it are <SLDC> 0-127, which <Fetch> pushes itself.
FIRST_TABLE_OPCODE = $80

; Mark stack frames.

;; A mark stack frame: what a call keeps of its caller, at the bottom of the procedure's activation record, with the
;; procedure's locals after it. A call places it, and the procedure's data, below <ProgramStackTop>. UCSD calls it the
;; MSCW (UCSD20), the mark stack control word; Apple's adds <MarkStack::STACK_POINTER> and
;; <MarkStack::INSTRUCTION_X_BYTE>, where UCSD's II.0 has the locals. The call keeps two more words just below it: see
;; <FRAME_BELOW>.
.struct MarkStack
    ;; The frame of the procedure one lexical level out.
    ;; Also: MSSTAT (A3PTRM), STATLINK (UCSD20)
    STATIC_LINK .word

    ;; The caller's <LocalFrame>.
    ;; Also: DYNLINK (UCSD20), MSDYN (A3PTRM)
    DYNAMIC_LINK .word

    ;; The caller's <JumpTable>.
    ;; Also: MSJTAB (A3PTRM, UCSD20)
    JUMP_TABLE .word

    ;; The caller's <ProcedureDictionary>.
    ;; Also: MSSEG (A3PTRM, UCSD20)
    PROCEDURE_DICTIONARY .word

    ;; The caller's <InstructionPointer>, the p-code after the call: where <RNP at Pcodes::ReturnFromProcedure> returns
    ;; to.
    ;; Also: MSIPC (A3PTRM, UCSD20)
    INSTRUCTION_POINTER .word

    ;; The 6502 stack pointer once the call has pulled the parameters, and in a base procedure's pushed the old
    ;; <GlobalFrame>, for the return to put back.
    ;; Also: MSSP (A3PTRM)
    STACK_POINTER .byte

    ;; The X-byte of the caller's <InstructionPointer>, whose code can be in another bank.
    ;; Also: MSXIPC (A3PTRM)
    INSTRUCTION_X_BYTE .byte
.endstruct

;; The bytes a call keeps just below the frame: the caller's <StringList>, then its <ProgramStackTop>.
;; Also: MSKP (A3PTRM), MSSTRP (A3PTRM)
FRAME_BELOW = 4

; Execution errors, numbered as SYSTEM.PASCAL numbers its messages.

;; Execution error 1, which SYSTEM.PASCAL prints as "Value range error".
ERROR_VALUE_RANGE = 1

;; Execution error 2, "No proc in seg-table".
ERROR_NO_PROC_IN_SEG_TABLE = 2

;; Execution error 3, "Exit from uncalled proc".
ERROR_EXIT_FROM_UNCALLED_PROC = 3

;; Execution error 4, `Stack overflow`.
ERROR_STACK_OVERFLOW = 4

;; Execution error 5, `Integer overflow`.
ERROR_INTEGER_OVERFLOW = 5

;; Execution error 6, `Divide by zero`.
ERROR_DIVIDE_BY_ZERO = 6

;; Execution error 8, "Program interrupted by user".
ERROR_INTERRUPTED = 8

;; Execution error 9, "System IO error".
ERROR_SYSTEM_IO = 9

;; Execution error 10, a user I/O error, which SYSTEM.PASCAL prints with the I/O result's own message.
ERROR_USER_IO = 10

;; Execution error 11, `Unimplemented instruction`.
ERROR_UNIMPLEMENTED = 11

;; Execution error 12, "Floating point error".
ERROR_FLOATING_POINT = 12

;; Execution error 13, "String overflow".
ERROR_STRING_OVERFLOW = 13

; Unpacked reals. The floating-point routines unpack a real into 6 bytes of zero page, RealMath's Right and Left or
; Result, and reach its parts with X = the real's address and these as offsets.

;; An unpacked real's sign, in bit 7.
REAL_SIGN = 0

;; An unpacked real's exponent.
REAL_EXPONENT = 1

;; An unpacked real's mantissa: 3 bytes, high first, with the hidden 1 bit restored.
REAL_MANTISSA = 2

;; An unpacked real's guard byte, for rounding.
REAL_GUARD = 5

; I/O results, which the BIOS and the unit routines leave in X and in SYSCOM, as SYSTEM.PASCAL numbers its messages.
; Before 1.0 the BIOS leaves SOS's own error numbers instead, but for IO_OK, IO_BAD_UNIT and
; what DeviceTable leaves.

;; No error.
IO_OK = 0

;; No such unit.
IO_BAD_UNIT = 2

;; The unit cannot do that: it cannot read, or cannot write, or does not take the control word.
IO_BAD_REQUEST = 3

;; A bad file name.
IO_BAD_NAME = 7

;; No room on the disk.
IO_NO_ROOM = 8

;; No such volume: the unit has no device.
IO_NO_DEVICE = 9

;; No such file.
IO_NO_FILE = 10

;; There is a file of that name already.
IO_DUPLICATE_FILE = 11

;; The disk is write-protected.
IO_WRITE_PROTECTED = 16

;; No room in memory for a read's last partial block.
IO_NO_MEMORY = $28

;; The device failed.
IO_DEVICE_ERROR = $40

;; SOS refused the call itself: this, and the four results after it.
IO_BAD_SOS_CALL = $7B

; Characters.

;; Line feed.
ASCII_LF = Ascii::LF

;; Carriage return.
;; Also: EOL (UCSD20)
ASCII_CR = Ascii::CR

;; DLE, which with the count byte after it stands for a run of blanks.
;; Also: DLE (UCSD20, UCSD20IO)
ASCII_DLE = Ascii::DLE

;; Blank.
ASCII_SPACE = Ascii::SP

; Units, and the requests and results of unit calls.

;; The console, which echoes what it reads: CONSOLE:.
;; Also: CONSOLE (UCSD20IO)
UNIT_CONSOLE = 1

;; The console without echo: SYSTERM:.
;; Also: SYSTERM (UCSD20IO)
UNIT_SYSTERM = 2

;; The graphics screen.
UNIT_GRAPHICS = 3

;; The boot disk, `.D1`.
;; Also: DISK0 (UCSD20IO)
UNIT_BOOT_DISK = 4

;; The second disk, `.D2`.
;; Also: DISK1 (UCSD20IO)
UNIT_SECOND_DISK = 5

;; The printer.
;; Also: PRINTER (UCSD20IO)
UNIT_PRINTER = 6

;; The remote line's input.
UNIT_REMOTE_IN = 7

;; The remote line's output. <UNITCLEAR at StandardProcedures::UnitClear> and
;; <UNITSTATUS at StandardProcedures::UnitStatus> take unit 7 as this one.
;; Also: REMOTE (UCSD20IO)
UNIT_REMOTE_OUT = 8

;; The highest unit number of the interpreter's own: units 9 to 12 are further disks.
;; Also: MAXUNIT (UCSD20)
LAST_UNIT = 12

;; The units the interpreter has itself, 0-12.
UNIT_COUNT = 13

;; Bit 7 of a unit number: an attached unit, its place in <AttachedDevices> in bits 0-6.
ATTACHED_UNIT = $80

;; The block devices the units have room for: units 4, 5 and 9 to 12.
MAX_DISKS = 6

;; The attached units there is room for: 128 to 147.
MAX_ATTACHED = 20

;; The size of a block, in bytes.
BLOCK_SIZE = 512

; A unit call's control word.

;; Leaves a DLE and the count after it as they are, rather than writing blanks, and has a read go on past the
;; end-of-file character.
;; Also: NOSPEC (UCSD20IO)
CONTROL_KEEP_DLE = $04

;; Writes no line feed after a carriage return.
CONTROL_NO_LINE_FEED = $08

.if VERSION < 100
;; In a UNITSTATUS's control word, asks for the unit's input rather than its output.
CONTROL_STATUS_INPUT = $01
.endif

; Mark stack frames, procedure attributes and segments.

;; Where a procedure's attributes keep its number, a byte: 0 for an assembled procedure.
;; Also: PROCEDURENUMBER (A3PTRM)
ATTR_PROCEDURE_NUMBER = 0

;; Where a procedure's attributes keep its lexical level, a byte, negative for the system's outer block. An assembled
;; procedure keeps the number of its data segment here instead (see <LoadSegment>).
;; Also: LEXLEVEL (A3PTRM)
ATTR_LEXICAL_LEVEL = 1

;; Where a procedure's attributes keep a self-relative pointer to the code it starts at: the first p-code, or an
;; assembled procedure's first instruction.
;; Also: ENTERIC (A3PTRM)
ATTR_ENTER = -2

;; Where a procedure's attributes keep a self-relative pointer to its exit code, which
;; <EXIT at StandardProcedures::ExitProcedure> runs.
;; Also: EXITIC (A3PTRM)
ATTR_EXIT = -4

;; Where a procedure's attributes keep the size of its parameters, in bytes.
;; Also: PARAMETERSIZE (A3PTRM)
ATTR_PARAMETER_SIZE = -6

;; Where a procedure's attributes keep the size of its local data, in bytes, not counting the parameters.
;; Also: DATASIZE (A3PTRM)
ATTR_DATA_SIZE = -8

;; A <SyscomRecord::SEGMENT_TABLE> entry: where a segment is on disk. Its block and size are UCSD's CODEDESC (UCSD20),
;; the segment's description.
.struct SegmentEntry
    ;; What the segment is read from: a unit's number when <SegmentEntry::IS_FILE> is 0, or the number SOS gave the open
    ;; file. Before 1.0 it is a file's number in `SegmentFileNames` instead.
    ;; Also: CODEUNIT (UCSD20)
    UNIT .byte

    ;; Bit 0 set for a segment in a SOS file, which <SegmentEntry::BLOCK> counts blocks of.
    IS_FILE .byte

    ;; The segment's first block: 0 for a data segment, which is not on disk.
    ;; Also: DISKADDR (UCSD20)
    BLOCK .word

    ;; The segment's size in bytes.
    ;; Also: CODELENG (UCSD20)
    SIZE .word
.endstruct

; Comparisons, as the comparison handlers pass them to CompareSets in Comparison. A kind is the outcomes that make it
; true, a bit for each.

;; The outcome equal, and the kind <EQU at Pcodes::Equal> tests for.
COMPARISON_EQUAL = 1

;; The outcome less: the lower operand is less than the top one. The kind <LES at Pcodes::Less> tests for.
COMPARISON_LESS = 2

;; The outcome greater: the lower operand is greater than the top one. The kind <GRT at Pcodes::Greater> tests for.
COMPARISON_GREATER = 4

;; The outcome unordered: one of the reals is not a number (from 1.1), or in the projective mode one is an infinity and
;; the other a number. Reals before 1.0 have neither. No kind has it, so every comparison pushes false for it, <NEQ at
;; Pcodes::NotEqual> too.
COMPARISON_UNORDERED = 8

;; The kind <LEQ at Pcodes::LessOrEqual> tests for: less or equal.
COMPARISON_LESS_OR_EQUAL = COMPARISON_LESS | COMPARISON_EQUAL

;; The kind <GEQ at Pcodes::GreaterOrEqual> tests for: greater or equal.
COMPARISON_GREATER_OR_EQUAL = COMPARISON_GREATER | COMPARISON_EQUAL

;; The kind <NEQ at Pcodes::NotEqual> tests for: less or greater.
COMPARISON_NOT_EQUAL = COMPARISON_LESS | COMPARISON_GREATER

; Packed reals.

;; A real's size on the stack, in bytes.
REAL_SIZE = 4

;; The sign bit: an unpacked real's <REAL_SIGN> byte for a negative real, and bit 7 of a packed real's high byte.
REAL_NEGATIVE = $80

; Words.

;; The bits in a word: the rounds of a 16-bit multiplication or division.
WORD_BITS = 16

.if VERSION < 100
;; Has Apple Pascal 1.1's RealMath.asm negate 0.0 too.
NEGATE_ZERO = 1
.endif

; Floating point exceptions, from 1.0: the bits of SyscomRecord::REAL_EXCEPTIONS and SyscomRecord::REAL_TRAPS. They are
; those of the IEEE standard that was then a draft (P754), and one for conversions to integers.

;; An operation with no answer, such as 0 divided by 0, or one on a signaling NaN.
EXCEPTION_INVALID = $01

;; A result too small for a normalized real.
EXCEPTION_UNDERFLOW = $02

;; A result too large for a real.
EXCEPTION_OVERFLOW = $04

;; A number divided by 0.
EXCEPTION_DIVIDE_BY_ZERO = $08

;; A result that had to be rounded.
EXCEPTION_INEXACT = $10

;; A real too large for an integer, from TNC or RND.
EXCEPTION_INTEGER_OVERFLOW = $20
