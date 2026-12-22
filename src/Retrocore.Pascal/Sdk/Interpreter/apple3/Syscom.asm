; retrocore: style=strict
;; SYSCOM, the record the interpreter and SYSTEM.PASCAL share, just above the program stack.

;; How many segments a program can have: <SyscomRecord::SEGMENT_TABLE>'s entries.
MAX_SEGMENTS = 64

;; SYSCOM's layout: the system communication area, which <SyscomPointer> points to. It is UCSD's SYSCOMREC (UCSD20) up
;; to the segment table, which Apple makes 64 entries long where UCSD's has 16; the interpreter keeps what it knows of
;; an execution error and of the floating point's exceptions in fields that UCSD uses for something else or not at all.
.struct SyscomRecord
    ;; The last I/O call's result.
    ;; Also: IORSLT (A3PTRM, UCSD20)
    IO_RESULT .word

    ;; The last execution error.
    ;; Also: XEQERR (A3PTRM, UCSD20)
    ERROR_NUMBER .word

    ;; The unit the system booted from: <Initialize> sets 4.
    ;; Also: SYSUNIT (A3PTRM, UCSD20)
    BOOT_UNIT .word

    ;; For a debugger: the interpreter does not use it.
    ;; Also: BUGSTATE (UCSD20)
    DEBUG_STATE .word

    ;; A directory SYSTEM.PASCAL has read onto the heap, or 0 for none. <FreeDirectory> gives the heap back down to it
    ;; when the stack runs out of room.
    ;; Also: GDIRP (A3PTRM, UCSD20)
    DIRECTORY .word

    ;; <LocalFrame> when an execution error happened.
    ;; Also: BOMBP (A3PTRM, UCSD20)
    ERROR_FRAME .word

    ;; Two words UCSD's interpreter keeps registers in: this one does not use them.
    UNUSED_REGISTERS .res 4

    ;; The number of the procedure an execution error happened in.
    ;; Also: BOMBPROC (A3PTRM)
    ERROR_PROCEDURE .word

    ;; The number of the segment it happened in.
    ;; Also: BOMBSEG (A3PTRM)
    ERROR_SEGMENT .word

    ;; Where the program stack starts: <Initialize> sets it.
    ;; Also: MEMTOP (UCSD20)
    MEMORY_TOP .word

    ;; Where in the procedure's code an execution error happened, in bytes from its start.
    ;; Also: BOMBIPC (A3PTRM, UCSD20)
    ERROR_INSTRUCTION .word

    ;; For a debugger: unused.
    ;; Also: HLTLINE (UCSD20)
    HALT_LINE .word

    ;; For a debugger, four words: unused.
    ;; Also: BRKPTS (UCSD20)
    BREAKPOINTS .res 8

    ;; Where UCSD's drivers count retries. SOS keeps its own counts.
    ;; Also: RETRIES (UCSD20)
    RETRIES .word

    ;; Six spare words, of UCSD's nine.
    ;; Also: EXPANSION (UCSD20)
    EXPANSION .res 12

    ;; The floating point exceptions that have happened, a bit for each: see <EXCEPTION_INVALID>. The interpreter uses
    ;; this field and the next three from 1.0.
    REAL_EXCEPTIONS .word

    ;; The exceptions that are execution errors, a bit for each. The rest give their IEEE result.
    REAL_TRAPS .word

    ;; How results are rounded: $80 to the nearest, $40 up, $20 down, or 0 toward 0.
    REAL_ROUNDING .byte

    ;; Bits: $80 for the warning mode, which uses denormalized numbers as they are, and $40 for the affine mode, where
    ;; plus and minus infinity are different.
    REAL_MODE .byte

    ;; The clock's low word: the interpreter does not read it.
    ;; Also: LOWTIME (UCSD20)
    LOW_TIME .word

    ;; The clock's high word.
    ;; Also: HIGHTIME (UCSD20)
    HIGH_TIME .word

    ;; The terminal's and machine's flags, from SYSTEM.MISCINFO; the interpreter reads none of these.
    ;; Also: MISCINFO (UCSD20)
    MISCELLANEOUS .word

    ;; The terminal's type.
    ;; Also: CRTTYPE (UCSD20)
    TERMINAL_TYPE .word

    ;; The terminal's control characters, from SYSTEM.MISCINFO, which SYSTEM.PASCAL uses.
    ;; Also: CRTCTRL (UCSD20)
    TERMINAL_CONTROL .res 12

    ;; The screen's height, in rows: the first word of the terminal's information, UCSD's CRTINFO (UCSD20).
    ;; Also: CRTINFO_HEIGHT (UCSD20)
    SCREEN_HEIGHT .word

    ;; The screen's width, in columns.
    ;; Also: CRTINFO_WIDTH (UCSD20)
    SCREEN_WIDTH .word

    ;; The key that moves the cursor up.
    ;; Also: CRTINFO_UP (UCSD20)
    UP_KEY .byte

    ;; The key that moves the cursor down.
    ;; Also: CRTINFO_DOWN (UCSD20)
    DOWN_KEY .byte

    ;; The key that moves the cursor left.
    ;; Also: CRTINFO_LEFT (UCSD20)
    LEFT_KEY .byte

    ;; The key that moves the cursor right.
    ;; Also: CRTINFO_RIGHT (UCSD20)
    RIGHT_KEY .byte

    ;; The character that ends input from a character unit. Reading the console,
    ;; <UREAD at StandardProcedures::UnitRead> fills the rest of its buffer with zeros when it comes; reading another
    ;; unit, it stops there and keeps it.
    ;; Also: CRTINFO_EOF (UCSD20)
    EOF_CHARACTER .byte

    ;; The key that drops the console's output, on or off.
    ;; Also: CRTINFO_FLUSH (UCSD20)
    FLUSH_KEY .byte

    ;; The key that interrupts the program: see <SetBreakEvent>.
    ;; Also: CRTINFO_BREAK (UCSD20)
    BREAK_KEY .byte

    ;; The key that stops the console's output, and starts it again.
    ;; Also: CRTINFO_STOP (UCSD20)
    STOP_KEY .byte

    ;; The key that deletes a character.
    ;; Also: CRTINFO_CHARDEL (UCSD20)
    CHARACTER_DELETE_KEY .byte

    ;; The character shown for a bad one.
    ;; Also: CRTINFO_BADCH (UCSD20)
    BAD_CHARACTER .byte

    ;; The key that deletes a line.
    ;; Also: CRTINFO_LINEDEL (UCSD20)
    LINE_DELETE_KEY .byte

    ;; The escape key.
    ;; Also: CRTINFO_ALTMODE (UCSD20)
    ESCAPE_KEY .byte

    ;; The character that prefixes a key the terminal sends as two.
    ;; Also: CRTINFO_PREFIX (UCSD20)
    PREFIX .byte

    ;; The end of text key.
    ;; Also: CRTINFO_ETX (UCSD20)
    END_KEY .byte

    ;; The backspace key.
    ;; Also: CRTINFO_BACKSPACE (UCSD20)
    BACKSPACE_KEY .byte

    UNUSED .byte                    ;; Unused, aligning the next word.

    ;; A bit for each key above: whether the terminal sends it after <SyscomRecord::PREFIX>.
    ;; Also: CRTINFO_PREFIXED (UCSD20)
    PREFIXED .word

    ;; Where each segment is on disk, a <SegmentEntry> a segment by number. <Initialize> fills it from SYSTEM.PASCAL's
    ;; segment dictionary.
    ;; Also: SEGTABLE (UCSD20)
    SEGMENT_TABLE .res MAX_SEGMENTS * .sizeof(SegmentEntry)

    .if VERSION >= 120
    ;; Two more words, which <Initialize> clears and nothing else in the interpreter uses.
    MORE .res 4
    .endif
.endstruct

    .assert SyscomRecord::EOF_CHARACTER = $52 && SyscomRecord::SEGMENT_TABLE = $60, "SYSCOM's fields are UCSD's."
