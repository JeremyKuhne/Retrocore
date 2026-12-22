; retrocore: style=strict
;; Memory outside the interpreter's own: the stack, the tables of the segments in memory, SOS and the hardware.

;; The first page of a switched bank, as SOS numbers pages. Through an X-byte the bank's pages start at 0 instead.
BANK_PAGE = $20

;; The interpreter's 6502 stack, which is also the p-machine's evaluation stack: a word is pushed high byte first.
Stack = $1B00

.if VERSION < 100

; Memory in the interpreter's bank, below its code.

;; A SOS device's name, its length first: <FindDevices> has SOS put it here, and <OpenDevice> opens it.
DeviceName = $2100

;; Where <Initialize> reads SYSTEM.MISCINFO, and then SYSTEM.PASCAL's segment dictionary: a block.
BootBuffer = $2200
.endif

; The tables of the segments, in the two pages <Initialize> takes from SOS.

;; How many active calls use each segment, a word a segment by number. A segment is read in when its count goes up
;; from 0.
SegmentUses = $1E00

;; The <ProgramStackTop> before each segment was read in, a word a segment by number, given back when its uses fall to
;; 0.
SegmentKp = $1E80

;; Where each segment is in memory, a word a segment by number: its last word, as <ProcedureDictionary> holds it, or the
;; word before a data segment's first.
SegmentAddresses = $1F00

;; The X-byte for each segment's address, by number.
SegmentXBytes = $1F80

;; The SOS segment that holds each segment, by number: <DataSegment> for one on the program stack.
SegmentSosNumbers = $1FC0

; SOS and the hardware.

;; SOS's `GRSIZE`: the pages the graphics area has.
SosGraphicsSize = $1907

.if VERSION >= 120

;; The environment register: which parts of memory are switched in, the clock's speed, the screen and the RESET key.
ENVIRONMENT_REGISTER = $FFDF

;; <ENVIRONMENT_REGISTER>'s bit that lets the RESET key interrupt.
RESET_KEY_ON = $10
.endif

;; The bank register: which bank is at $2000-$9FFF.
BANK_REGISTER = $FFEF

;; <BANK_REGISTER>'s bits that say which bank; the others are inputs.
BANK_MASK = $0F
