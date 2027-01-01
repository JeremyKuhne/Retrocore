; rom: $C100-$C1FF sha256=1b9fcf6f3e9e77b8956181f399dfb7905eb7cc947b658a6c202f6b123518a0b7
;; The names of the Apple Cassette Interface's PROM, $C100-$C1FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; The low byte of the hex number being parsed: the end of the range once a "." has been read.
;; See: <HEXH>
HEXL = $24

;; The high byte of the hex number being parsed.
;; See: <HEXL>
HEXH = $25

;; The low byte of the next address to write to tape or read into.
;; See: <ADRH>
ADRL = $26

;; The high byte of the next address to write to tape or read into.
;; See: <ADRL>
ADRH = $27

;; Where in the line the command being carried out ends, kept while the tape runs.
SAVEX = $28

;; The tape input's level last read, as <TAPEIN> gives it.
LASTSTATE = $29

;; The Monitor's input buffer.
IN = $0200

;; The flip-flop driving the tape output: any access to $C000-$C0FF flips it.
TAPEOUT = $C000

;; The tape input: a read gives $D0 or $FA, the PROM's bytes at $C180 and $C181, as the input is low or high
;; (and flips the output).
TAPEIN = $C081

;; Starts the cassette command line: shows "*" and takes a line of commands into IN.
RESET = $C100

NEXTCHAR = $C10C

KBDWAIT = $C10D

NEXTCMD = $C125

NEXTCHR = $C12F

DIG = $C153

HEXSHIFT = $C159

GOESC = $C163

SEP = $C166

;; Writes ADRL/ADRH through HEXL/HEXH to tape: a leader of $40 x 256 long half cycles, the short half cycle that
;; ends it, then the bytes.
WRITE = $C170

WRNEXT = $C175

WRBIT = $C17C

RESTORE = $C189

;; Reads a recording into ADRL/ADRH through HEXL/HEXH: lets the leader settle, finds the short half cycle that
;; ends it, then reads the bytes.
READ = $C18D

NOTSTART = $C198

RDBYTE = $C1A4

RDBIT = $C1A6

;; Times a full cycle of the tape input: two half cycles.
;;
;; In: Y = the count to start from, lower for a shorter allowance
;; Out: carry = set for a long cycle, Y = the count left
;; Uses: A, Y
;; Keeps: X
FULLCYCLE = $C1BC

;; Times a half cycle of the tape input: counts Y down until the input changes.
;;
;; In: Y = the count to start from
;; Out: carry = set when Y counted below 0 (a long half cycle), A = the new level
;; Uses: A, Y
;; Keeps: X
CMPLEVEL = $C1BF

;; Writes a leader of A x 256 long half cycles, then the short half cycle that ends it.
;;
;; In: A = the leader's length, in 256 half cycles
;; Uses: A, X, Y
WHEADER = $C1CC

HCOUNT = $C1CE

;; Writes one half cycle of a bit, then the next half's delay: long for a 1, short for a 0.
;;
;; In: carry = the bit, X = the half cycles left
;; Out: X = one fewer, zero = set when none are left
;; Uses: Y
WRITEBIT = $C1DB

;; Waits out a half cycle and flips the tape output.
;;
;; In: Y = the delay, carry = set for the longer wait of a 1
;; Out: X = one fewer, zero = set when X reaches 0
;; Uses: Y
WDELAY = $C1E0

WDELAY1 = $C1E7

WRITE1 = $C1EA

;; Steps ADRL/ADRH to the next address.
;;
;; Out: carry = set when the address was HEXL/HEXH, the end of the range
;; Uses: A
;; Keeps: X, Y
INCADDR = $C1F1

INCADDR_1 = $C1FF

;; The PIA's port A: the key last typed, with bit 7 set.
KBD = $D010

;; The PIA's port A control: bit 7 is set when a key is typed, until KBD is read.
KBDCR = $D011

;; The Monitor's escape: shows a backslash and takes a new Monitor line.
ESCAPE = $FF1A

;; The Monitor's character output.
ECHO = $FFEF

