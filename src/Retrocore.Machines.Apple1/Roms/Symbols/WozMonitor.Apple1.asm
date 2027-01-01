; rom: $FF00-$FFFF sha256=e5af0d1c4057bd8e0ef5cb069c208ff7cc0984a7dff53b12c5cf119de8cb5c25
; data: $FFF8-$FFFF
;; The names of the Apple-1's Monitor, $FF00-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; Where IRQ and BRK go: RAM at $0000, for a program to fill.
IRQ_HANDLER = $00

;; The low byte of the address being examined, the last one opened.
;; See: <XAMH>
XAML = $24

;; The high byte of the address being examined.
;; See: <XAML>
XAMH = $25

;; The low byte of the address the next stored byte goes to.
;; See: <STH>
STL = $26

;; The high byte of the address the next stored byte goes to.
;; See: <STL>
STH = $27

;; The low byte of the hex number just parsed.
;; See: <H>
L = $28

;; The high byte of the hex number just parsed.
;; See: <L>
H = $29

;; Where in the line the hex number being parsed started, to tell whether it had any digits.
YSAV = $2A

;; What the line's hex numbers do: $00 to examine one address, $AE (bit 7 set, from ".") to examine up to one,
;; $74 (bit 6 set, from ":" shifted left) to store.
MODE = $2B

;; The input buffer, a line of up to 127 keys.
IN = $0200

;; Where NMI goes: RAM at $0F00, for a program or an expansion to fill.
NMI_HANDLER = $0F00

;; The PIA's port A: the key last typed, with bit 7 set. Reading it clears KBDCR's bit 7.
;; See: <KBDCR>
KBD = $D010

;; The PIA's port A control: bit 7 is set when a key is typed, until KBD is read.
;; See: <KBD>
KBDCR = $D011

;; The PIA's port B: writing a character sends it to the terminal; bit 7 reads 1 while the terminal is busy.
;; See: <DSPCR>
DSP = $D012

;; The PIA's port B control.
;; See: <DSP>
DSPCR = $D013

;; Resets the machine: sets up the PIA and starts the command line.
;;
;; Port B's bits 0-6 become outputs to the terminal and bit 7 an input from it. Both ports take their keys and
;; acknowledgements on the rising edge of CA1 and CB1, and CB2 strobes the terminal on each write.
RESET = $FF00

NOTCR = $FF0F

ESCAPE = $FF1A

;; Starts a new line: goes to the next screen line and takes keys into IN.
GETLINE = $FF1F

BACKSPACE = $FF26

NEXTCHAR = $FF29

SETSTOR = $FF40

SETMODE = $FF41

BLSKIP = $FF43

NEXTITEM = $FF44

NEXTHEX = $FF5F

DIG = $FF6E

HEXSHIFT = $FF74

NOTHEX = $FF7F

TONEXTITEM = $FF91

;; Runs the program at the last address examined.
RUN = $FF94

NOTSTOR = $FF97

SETADR = $FF9B

NXTPRNT = $FFA4

PRDATA = $FFBA

XAMNEXT = $FFC4

MOD8CHK = $FFD6

;; Shows a byte as two hex digits.
;;
;; In: A = the byte
;; Uses: A
;; Keeps: X, Y
PRBYTE = $FFDC

;; Shows the low four bits of a byte as a hex digit.
;;
;; In: A = the digit, in bits 0-3
;; Uses: A
;; Keeps: X, Y
PRHEX = $FFE5

;; Sends a character to the terminal, waiting until it is ready for one.
;;
;; In: A = the character, bit 7 set
;; Keeps: A, X, Y
ECHO = $FFEF

