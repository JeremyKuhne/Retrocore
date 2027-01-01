; rom: $E000-$FFFF sha256=c360f85832d56b377f51533c2b2e00179e8d61361bf2cb53bc0b546425d6f766
; data: $E000-$E40B
; data: $E40F-$E41B
; data: $E41F-$E42B
; data: $E42F-$E43B
; data: $E43F-$E44B
; data: $E44F-$E44F
; data: $E480-$E4A5
; data: $E6C9-$E6D4
; data: $E6F6-$E705
; data: $E90B-$E911
; data: $E915-$E943
; data: $EC84-$EC89
; data: $EDD0-$EDE9
; data: $EE7D-$EE80
; data: $F0E3-$F11A
; data: $FA2C-$FA2F
; data: $FE45-$FFBD
; data: $FFF2-$FFFF
; equate: SETVBV_REV_A
; location: ADDCOR, ADRESS, APPMHI, ATACHR
; location: ATRACT, AUDC1, AUDC2, AUDC3
; location: AUDCTL, AUDF1, AUDF2, AUDF3
; location: AUDF4, BFENHI, BFENLO, BITMSK
; location: BLIM, BOOTAD, BOOTQ, BOTSCR
; location: BPTR, BRKKEY, BRKKY, BUFADR
; location: BUFCNT, BUFRFL, BUFRHI, BUFRLO
; location: BUFSTR, CART, CARTAD, CARTADB
; location: CARTB, CARTCS, CARTCSB, CARTFG
; location: CARTFGB, CASBUF, CASFLG, CASINI
; location: CASSBT, CAUX1, CAUX2, CBAUDH
; location: CBAUDL, CCOMND, CDEVIC, CDTMA1
; location: CDTMA2, CDTMF3, CDTMV1, CDTMV3
; location: CH, CH1, CHACT, CHACTL
; location: CHAR, CHBAS, CHBASE, CHKSNT
; location: CHKSUM, CIOCHR, CKEY, COLAC
; location: COLCRS, COLDST, COLINC, COLOR0
; location: COLOR4, COLPM0, COLRSH, CONSOL
; location: COUNTR, CRETRY, CRITIC, CRSINH
; location: DAUX1, DAUX2, DBSECT, DBUFHI
; location: DBUFLO, DBYTHI, DBYTLO, DCOMND
; location: DDEVIC, DELTAC, DELTAR, DFLAGS
; location: DINDEX, DLISTH, DLISTL, DMACTL
; location: DMASK, DOSINI, DOSVEC, DRETRY
; location: DRKMSK, DSKTIM, DSPFLG, DSTAT
; location: DSTATS, DTIMLO, DUNIT, DVSTAT
; location: ENDPT, ERRFLG, ESCFLG, FEOF
; location: FILDAT, FILFLG, FREQ, FTYPE
; location: GPRIOR, HATABS, HOLD1, HOLD2
; location: HOLD3, HOLD4, HOLDCH, HPOSP0
; location: ICAX1, ICAX1Z, ICAX2Z, ICBAH
; location: ICBAHZ, ICBAL, ICBALZ, ICBLH
; location: ICBLHZ, ICBLL, ICBLLZ, ICCOM
; location: ICCOMT, ICCOMZ, ICDNOZ, ICHID
; location: ICHIDZ, ICIDNO, ICPTH, ICPTHZ
; location: ICPTL, ICPTLZ, ICSPRZ, ICSTAZ
; location: INSDAT, INTEMP, INVFLG, IRQEN
; location: IRQST, KBCODE, KEYDEL, LINZBS
; location: LMARGN, LOGCOL, LOGMAP, LPENH
; location: LPENV, MEMLO, MEMTOP, NEWCOL
; location: NEWROW, NMIEN, NMIRES, NMIST
; location: NOCKSM, OLDADR, OLDCHR, OLDCOL
; location: OLDROW, PACTL, PADDL0, PADDL4
; location: PBCTL, PBPNT, PBUFSZ, PCOLR0
; location: PENH, PENV, POKMSK, PORTA
; location: PORTB, POT0, POT4, POTGO
; location: PRIOR, PRNBUF, PTEMP, PTIMOT
; location: PTRIG0, PTRIG1, RAMLO, RAMSIZ
; location: RAMTOP, RECVDN, RMARGN, ROWAC
; location: ROWCRS, ROWINC, RTCLOK, SAVADR
; location: SAVIO, SAVMSC, SCRFLG, SDLSTH
; location: SDLSTL, SDMCTL, SERIN, SEROUT
; location: SHFAMT, SHFLOK, SKCTL, SKREST
; location: SKSTAT, SOUNDR, SRTIMR, SSFLAG
; location: SSKCTL, STACKP, STATUS, STICK0
; location: STRIG0, SUBTMP, SWPFLG, TABMAP
; location: TEMP, TEMP1, TEMP3, TIMER1
; location: TIMER2, TIMFLG, TINDEX, TMPCHR
; location: TMPLBT, TMPROW, TOADR, TRAMSZ
; location: TRIG0, TSTAT, TSTDAT, TXTCOL
; location: TXTMSC, TXTROW, VBREAK, VCOUNT
; location: VDSLST, VIMIRQ, VINTER, VPRCED
; location: VSERIN, VVBLKD, VVBLKI, WARMST
; location: WMODE, WSYNC, XMTDON
;; The names of the Atari 400's and 800's OS, $E000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../OsEquates.asm"

;; none: rev. B's pads are 0
CHECKSUM_E000 = 0

;; the offset of a handler's OPEN routine's address, less 1, in its vector table
HANDLER_OPEN = 0

;; DRETRY's start: the whole command is tried twice
SIO_DEVICE_RETRIES = 1

;; the bit set in the byte commands' codes ($06-$07, $0A-$0B), clear in records'
CIO_BINARY = 2

;; what POKEY adds to a 1.79 MHz channel's divider
SIO_POKEY_OFFSET = 7

;; the input's changes timed for the baud rate: ten bits
SIO_BAUD_EDGES = 10

;; the divider's change for each line pair the ten bits take
SIO_DIVIDER_STEP = 11

;; CRETRY's start: the command frame is sent up to 14 times
SIO_COMMAND_RETRIES = 13

;; the first device-specific command: every command from here up calls SPECIAL
CIO_FIRST_SPECIAL = 14

;; the VCOUNT at which the vertical blank counts RTCLOK up
SIO_VBLANK_LINE = 124

;; no character: the key, or its combination with SHIFT or CTRL, is ignored
KEYDEF_NONE = 128

;; the line pairs in a frame, as VCOUNT counts them (NTSC)
SIO_LINE_PAIRS = 131

;; CTRL+3, which ends the input with an end-of-file status
KEYDEF_END_OF_FILE = 133

;; with X = S after the NMI handler's pushes, the interrupted code's P is here,X
VBLANK_STACKED_P = $0104

;; rev. B's IRQ jump vector, and its place for A while it tests for BRK
IRQ_JUMP = $028C

;; the record's control byte
CASSETTE_CONTROL = $03FF

;; $0400, where each boot sector or cassette record's data is read
BOOT_BUFFER = $0400

;; the record's data bytes
CASSETTE_DATA = $0400

;; where the first block holds the booted program's DOSINI
BOOT_DOSINI = $0404

;; a partial record's last byte, its count of data bytes
CASSETTE_COUNT = $047F

;; MEMLO's start-up value, the bottom of free memory before a boot moves it
RESET_MEMLO = $0700

;; The character set, whose page the editor's open stores in CHBAS. Each GLYPH's comment gives its ATASCII code.
DISPLAY_CHARACTER_SET = $E000

;; The screen editor's (E:) vector table, which HATABS lists for E:.
;;
;; Its GET BYTE reads a logical line from the keyboard, echoing it; its PUT BYTE writes through the display; and its
;; SPECIAL does nothing, so CIO returns FNCNOT for it. STATUS and CLOSE share one routine. The start-up code calls
;; the initialization through EDITRV+HANDLER_INIT, as it does every handler's.
;; See: <HATABS>, <EDITOR_INIT>
EDITRV = $E400

;; The display handler's (S:) vector table, which HATABS lists for S:.
;;
;; OPEN sets up a graphics mode from ICAX1 and ICAX2, GET BYTE and PUT BYTE read and plot at the cursor, and SPECIAL
;; runs DRAWTO ($11) and FILL ($12). It shares the screen editor's initialization.
;; See: <HATABS>, <SCREEN_SPECIAL>
SCRENV = $E410

;; The keyboard handler's (K:) vector table, which HATABS lists for K:.
;;
;; Only GET BYTE does anything: OPEN, CLOSE and STATUS share the screen editor's routine, which returns the display
;; handler's status, and PUT BYTE and SPECIAL return at once, so CIO reports FNCNOT for them.
;; See: <HATABS>, <KEYBOARD_GET>
KEYBDV = $E420

;; The printer handler's (P:) vector table, which HATABS lists for P:.
;;
;; GET BYTE and SPECIAL return at once, so CIO reports FNCNOT for them.
;; See: <HATABS>, <PRINTER_INIT>
PRINTV = $E430

;; The cassette handler's (C:) vector table, which HATABS lists for C:.
;;
;; SPECIAL returns at once, so CIO reports FNCNOT for it.
;; See: <HATABS>, <CASSETTE_INIT>
CASETV = $E440

;; Initializes the disk handler (an OS-internal vector).
;; See: <DISK_INIT>
DISKIV = $E450

;; Reads or writes a disk sector, or gets a drive's status, as the device control block says.
;; See: <DISK_HANDLER>, <DDEVIC>
DSKINV = $E453

;; CIO's entry: carries out the command in the IOCB that X selects.
;; See: <CIO_MAIN>
CIOV = $E456

;; SIO's entry: carries out the serial bus operation the device control block describes.
;; See: <SIO_MAIN>, <DDEVIC>
SIOV = $E459

;; Sets a system timer, or the vertical blank vectors, so that no vertical blank sees half of the value.
;; See: <SET_VBLANK_VECTOR>
SETVBV = $E45C

;; The vertical blank's first stage, which VVBLKI points to by default; a program's own VVBLKI routine jumps here when
;; it is done.
;; See: <SYSTEM_VBLANK>, <VVBLKI>
SYSVBV = $E45F

;; The vertical blank's exit, which VVBLKD points to by default; a program's own VVBLKD routine jumps here when it is
;; done.
;; See: <EXIT_VBLANK>, <VVBLKD>
XITVBV = $E462

;; Initializes SIO (an OS-internal vector).
;; See: <SIO_INIT>
SIOINV = $E465

;; Enables POKEY's serial output interrupts to send (an OS-internal vector).
;; See: <SIO_SEND_ENABLE>
SENDEV = $E468

;; Initializes the interrupt handlers' hardware: the PIA and the NMIs (an OS-internal vector).
;; See: <INIT_INTERRUPTS>
INTINV = $E46B

;; Initializes CIO, marking every IOCB closed (an OS-internal vector).
;; See: <CIO_INIT>
CIOINV = $E46E

;; The blackboard (memo pad) mode, which reads and echoes lines from the screen editor for ever.
;;
;; The start-up code reads this JMP's operand, at BLKBDV+1, to point DOSVEC at the memo pad when nothing else
;; booted.
;; See: <MEMO_PAD>, <DOSVEC>
BLKBDV = $E471

;; The warm start, as SYSTEM RESET does.
;; See: <WARM_START>
WARMSV = $E474

;; The cold start, as power-up does; rev. A's and PAL's reset vector points here, rev. B's at COLD_START.
;; See: <COLD_START>
COLDSV = $E477

;; Reads a block from the cassette (an OS-internal vector).
;; See: <CASSETTE_READ_BLOCK>
RBLOKV = $E47A

;; Opens the cassette for reading (an OS-internal vector), as the cassette boot does.
;; See: <CASSETTE_OPEN_READ>
CSOPIV = $E47D

;; The defaults of page two's interrupt vectors and system timers, VDSLST-VVBLKD, which the start-up code copies there.
;;
;; The handlers that do nothing return at once: the display list interrupt's with an RTI, the IRQ sources' with a PLA
;; and an RTI, since the IRQ handler pushed A before dispatching. The timers start stopped, at zero.
;; See: <VDSLST>, <VVBLKD>
DEFAULT_INTERRUPT_VECTORS = $E480

;; Initializes CIO: marks all eight IOCBs closed, with their put-byte vectors at <CIO_PUT_NOT_OPEN>.
;; Uses: A, X
;; See: <CIOINV>
CIO_INIT = $E4A6

CIO_INIT_LOOP = $E4A8

;; A closed IOCB's put-byte routine, which ICPTL/ICPTH point to (less 1): it fails with NOTOPN.
;; Out: Y = NOTOPN
CIO_PUT_NOT_OPEN = $E4C1

;; Carries out the command in an IOCB: CIOV's routine.
;;
;; It copies the IOCB to the zero-page IOCB, dispatches on the command through <CIO_COMMAND_OFFSETS>, and copies the
;; zero-page IOCB back, with the buffer address as it was and the buffer length set to the number of bytes moved.
;; Commands below COPN fail with NVALID, and those from <CIO_FIRST_SPECIAL> up go to the handler's SPECIAL routine.
;; GET and PUT with a buffer length of 0 move the single byte in A.
;; In: A = the byte for a single-byte PUT, X = the IOCB's number times 16, ICCOM,X.. = the IOCB
;; Out: A = the byte from a single-byte GET, Y = the status, negative = set on error
;; Uses: ICHIDZ..ICAX2Z, ICCOMT, ICSPRZ, ICIDNO, CIOCHR
;; Keeps: X
;; Errors: Y = BADIOC for an invalid IOCB number, NVALID, PRVOPN, NONDEV, NOTOPN, WRONLY, RDONLY, TRNRCD, or the
;;   handler's status
;; See: <CIOV>, <ICHID>, <HATABS>
CIO_MAIN = $E4C4

CIO_BAD_IOCB = $E4D1

CIO_MAIN_COPY = $E4D6

CIO_MAIN_COPY_LOOP = $E4D8

CIO_MAIN_DISPATCH = $E4F3

;; Opens the IOCB: finds the device named in the buffer, calls its handler's OPEN, and sets the put-byte vector.
;;
;; The IOCB counts as open even when the handler's OPEN fails, so it must still be closed.
;; In: ICBALZ/ICBAHZ = the device's name, such as "D1:FILE", ICAX1Z/ICAX2Z = the handler's open options
;; Errors: Y = PRVOPN when the IOCB is already open, NONDEV when HATABS has no such device, or the handler's status
;; Entry: CIO_OPEN_FAIL = returns the status in Y, for the other commands' checks too
CIO_OPEN = $E509

CIO_OPEN_FAIL = $E511

CIO_OPEN_DEVICE = $E514

;; Closes the IOCB, calling its handler's CLOSE when it is open, and points its put-byte vector at
;; <CIO_PUT_NOT_OPEN>.
;;
;; Closing a closed IOCB succeeds.
;; Errors: Y = the handler's status
CIO_CLOSE = $E533

CIO_CLOSE_MARK = $E53F

;; Carries out STATUS or a device-specific command through the handler's STATUS or SPECIAL routine.
;;
;; On a closed IOCB it finds the device from the name in the buffer, as OPEN does, and leaves the IOCB closed.
;; Errors: Y = NONDEV when a closed IOCB names no device in HATABS, or the handler's status
CIO_STATUS = $E54E

CIO_STATUS_CALL = $E559

;; Gets a record or bytes into the buffer, or a single byte into A when the buffer length is 0.
;;
;; A record (a get command with <CIO_BINARY> clear, $04-$05) ends with its <EOL>, which is stored. When the
;; buffer fills first, the rest of the record is read and dropped, and the status is TRNRCD.
;; In: ICBALZ/ICBAHZ = the buffer, ICBLLZ/ICBLHZ = its length
;; Out: CIOCHR = the last byte read
;; Errors: Y = WRONLY when the IOCB isn't open for reading, NOTOPN, TRNRCD, or the handler's status
CIO_GET = $E569

CIO_GET_FAIL = $E571

CIO_GET_OPEN = $E574

CIO_GET_LOOP = $E587

CIO_GET_NEXT = $E5A7

CIO_GET_DISCARD = $E5B2

CIO_GET_DONE = $E5C3

;; Puts a record or bytes from the buffer, or the single byte in CIOCHR when the buffer length is 0.
;;
;; A record ends at its first <EOL>; when the buffer holds none, an EOL is put after it. So a single-byte put
;; record of anything but an EOL puts the byte and then an EOL.
;; In: ICBALZ/ICBAHZ = the buffer, ICBLLZ/ICBLHZ = its length, CIOCHR = the single byte
;; Errors: Y = RDONLY when the IOCB isn't open for writing, NOTOPN, or the handler's status
CIO_PUT = $E5C9

CIO_PUT_FAIL = $E5D1

CIO_PUT_OPEN = $E5D4

CIO_PUT_LOOP = $E5E5

CIO_PUT_BYTE = $E5EB

CIO_PUT_NEXT = $E605

CIO_PUT_DONE = $E615

;; Returns from CIOV with the status in Y, copying the zero-page IOCB back to the IOCB.
;;
;; The IOCB keeps its own buffer address, which CIO advanced only in the zero-page copy.
;; In: Y = the status, ICIDNO = the IOCB
;; Out: A = CIOCHR, X = ICIDNO, Y = the status, negative = set on error
;; Entry: CIO_RETURN = returns the status already in ICSTAZ
CIO_RETURN_STATUS = $E61B

CIO_RETURN = $E61D

CIO_RETURN_LOOP = $E62B

;; Finds the address, less 1, of the handler's routine for the command in ICCOMT.
;; In: ICHIDZ = the handler's offset in HATABS, ICCOMT = the command, $03-$0E
;; Out: ICSPRZ = the routine's address, less 1, carry = set when the IOCB isn't open
;; Uses: A, X, Y
;; Errors: Y = NOTOPN
CIO_FIND_ROUTINE = $E63D

CIO_FIND_ROUTINE_1 = $E647

CIO_FIND_ROUTINE_DONE = $E662

;; Counts one byte off the zero-page IOCB's buffer length.
;; Out: A = the length's two bytes ORed, zero = set when the length is now 0
CIO_COUNT_DOWN = $E663

CIO_COUNT_DOWN_1 = $E66D

;; Advances the zero-page IOCB's buffer address by one.
;; Keeps: A, X, Y
CIO_NEXT_ADDRESS = $E670

CIO_NEXT_ADDRESS_DONE = $E676

;; Sets the zero-page IOCB's buffer length to the number of bytes moved: the IOCB's length less what is left.
;; Out: X = ICIDNO
;; Uses: A
CIO_SET_COUNT = $E677

;; Calls the handler's routine that ICSPRZ points to (less 1), and keeps the status it returns.
;;
;; The routine starts with Y = FNCNOT, so one that only returns reports the function as not implemented.
;; In: A = the byte for the handler, ICSPRZ = the routine's address, less 1
;; Out: A = the handler's byte, X = ICIDNO (on the handler's entry), Y = the status, negative = set on error
;; See: <HANDLER_OPEN>
CIO_CALL_HANDLER = $E689

;; Jumps to the routine ICSPRZ points to (less 1), by pushing it and returning, with X = ICIDNO.
;; In: A = the byte for the handler, ICSPRZ = the routine's address, less 1
;; Keeps: A, Y
CIO_JUMP_TO_ROUTINE = $E693

;; Finds the device named at the buffer in HATABS, and its device number.
;;
;; The name is a letter and an optional digit: "D2:" is unit 2, and a name without a digit, such as "D:", is unit
;; 1. The table is searched from its last entry down, so a handler added later wins.
;; In: ICBALZ/ICBAHZ = the name
;; Out: ICHIDZ = the device's offset in HATABS, ICDNOZ = the device number, carry = set when not found
;; Uses: A, Y
;; Errors: Y = NONDEV
CIO_FIND_DEVICE = $E69E

CIO_FIND_DEVICE_LOOP = $E6A6

CIO_FIND_DEVICE_NONE = $E6B0

CIO_FIND_DEVICE_FOUND = $E6B5

CIO_FIND_DEVICE_UNIT = $E6C5

CIO_FIND_DEVICE_DONE = $E6C8

;; The offset in a handler's vector table of the routine for each command, from COPN to <CIO_FIRST_SPECIAL>.
;;
;; The commands' codes are indexed from COPN, so the code reads it at CIO_COMMAND_OFFSETS - COPN. The undocumented
;; codes $04, $06, $08 and $0A act as $05, $07, $09 and $0B.
;; See: <HANDLER_OPEN>, <CIO_MAIN>, <CIO_FIND_ROUTINE>
CIO_COMMAND_OFFSETS = $E6C9

;; Sets up the interrupt hardware: enables the vertical blank NMI (and no display list interrupts) and makes both of
;; the PIA's ports inputs, with the cassette motor off, the serial bus's command line high and the PIA's interrupts
;; disabled.
;;
;; INTINV jumps here, at power-up and SYSTEM RESET.
;; Uses: A
;; Keeps: X, Y
;; See: <INTINV>
INIT_INTERRUPTS = $E6D5

;; Where the 6502's IRQ vector points: every IRQ, and BRK, goes on through VIMIRQ, normally to <IRQ_HANDLER>.
IRQ_ENTRY = $E6F3

;; The POKEY interrupts the IRQ handler scans, by IRQST bit, from the last entry down; <IRQ_SOURCE_VECTORS> holds
;; each one's vector.
;;
;; The scan starts at entry 6, since <IRQ_HANDLER> tests serial input ready first, so entry 7 is never read. Rev. B
;; only: rev. A tests each source in turn.
;; See: <IRQ_HANDLER>, <IRQ_SOURCE_VECTORS>
IRQ_SOURCE_BITS = $E6F6

;; The page-two vector of each interrupt in <IRQ_SOURCE_BITS>, as an offset from VDSLST.
;;
;; BREAK goes through BRKKY, rev. B's vector for it, which points at <BREAK_KEY_HANDLER>.
;; See: <IRQ_HANDLER>, <IRQ_SOURCE_BITS>
IRQ_SOURCE_VECTORS = $E6FE

;; The OS's IRQ handler, VIMIRQ's default: finds one pending interrupt, clears it, and jumps through its vector.
;;
;; Serial input ready comes first, as the most urgent. Then the other POKEY interrupts in <IRQ_SOURCE_BITS> from
;; serial output needed down to BREAK, where serial output finished counts only while POKMSK enables it; a POKEY
;; interrupt is cleared by writing IRQEN with its bit clear, then POKMSK again. Then the PIA's CA1 (the serial bus's
;; proceed line, to VPRCED) and CB1 (its interrupt line, to VINTER), each cleared by reading its port. Last, a BRK
;; goes to VBREAK. Each vector is entered with the interrupted A on the stack, so its handler ends PLA, RTI; with
;; nothing found, the handler returns at once. One interrupt is handled each time, so several pending ones each
;; raise the IRQ again.
;; Calls: VSERIN, VSEROR, VSEROC, VTIMR1, VTIMR2, VTIMR4, VKEYBD, BRKKY, VPRCED, VINTER, VBREAK
;; See: <IRQ_ENTRY>, <IRQ_SOURCE_BITS>, <IRQ_SOURCE_VECTORS>
IRQ_HANDLER = $E706

IRQ_HANDLER_SCAN = $E71B

IRQ_HANDLER_LOOP = $E71F

IRQ_HANDLER_TEST = $E72A

IRQ_HANDLER_NEXT = $E72F

IRQ_HANDLER_FOUND = $E735

;; The BREAK key's handler: notes the key in BRKKEY and clears the start/stop flag, the cursor's inhibit flag and
;; attract mode.
;;
;; In rev. B it is BRKKY's default, which <IRQ_HANDLER> jumps through; rev. A has no BRKKY, and its IRQ handler goes
;; straight on into it. The IRQ handler leaves the interrupted A on the stack, which this pulls.
;; Out: BRKKEY = 0
;; Uses: SSFLAG, CRSINH, ATRACT
;; See: <IRQ_HANDLER>
BREAK_KEY_HANDLER = $E754

IRQ_HANDLER_PIA = $E762

IRQ_HANDLER_PORT_B = $E76F

IRQ_HANDLER_BRK = $E77A

IRQ_HANDLER_RETURN = $E78B

;; Returns from an IRQ, pulling the A that the IRQ handler pushed: the default of VPRCED, VINTER, VBREAK, VTIMR1,
;; VTIMR2 and VTIMR4.
IGNORE_IRQ = $E78F

;; Returns from an NMI at once: VDSLST's default.
IGNORE_NMI = $E790

;; The 6502's NMI handler: jumps through VDSLST for a display list interrupt, to WARMSV for SYSTEM RESET, and
;; otherwise, for the vertical blank, pushes A, X and Y and jumps through VVBLKI.
;; Calls: VDSLST, VVBLKI
;; See: <SYSTEM_VBLANK>, <WARMSV>
NMI_HANDLER = $E791

NMI_HANDLER_NOT_DLI = $E799

NMI_HANDLER_VBLANK = $E7A4

;; The OS's vertical blank, VVBLKI's default, which SYSVBV jumps to: counts the clock, runs attract mode and the
;; timers, copies the shadow registers to the hardware and back, repeats keys, and reads the controllers.
;;
;; Stage 1 always runs: RTCLOK counts up, ATRACT counts up each 256 frames, DRKMSK and COLRSH follow attract mode,
;; and system timer 1 counts down, calling through CDTMA1 at zero. Stage 2 is skipped, straight to <EXIT_VBLANK>,
;; during a critical section (CRITIC nonzero) or when the interrupted code had IRQs masked. It reads the light pen,
;; writes the display list, DMA, priority, colour (with attract mode), character set and character control shadows
;; to the hardware, counts system timer 2 (calling through CDTMA2) and timers 3-5 (clearing their
;; flags), counts down the keyboard's debounce, auto-repeats a held key into CH, and reads the joysticks, the paddles
;; and their triggers into their shadows. It ends through VVBLKD, whose default is <EXIT_VBLANK>.
;;
;; Rev. A enables IRQs as soon as stage 2 starts; rev. B waits until the colours, so the light pen, display list, DMA
;; and priority are copied with IRQs still masked. <NMI_HANDLER> enters with A, X and Y pushed, which <EXIT_VBLANK>
;; pulls.
;; Calls: CDTMA1, CDTMA2, VVBLKD
;; See: <SYSVBV>, <XITVBV>, <SET_VBLANK_VECTOR>
SYSTEM_VBLANK = $E7AE

SYSTEM_VBLANK_ATTRACT = $E7BA

SYSTEM_VBLANK_DIM = $E7C8

SYSTEM_VBLANK_CRITICAL = $E7D6

SYSTEM_VBLANK_SKIP = $E7E2

SYSTEM_VBLANK_STAGE_2 = $E7E5

SYSTEM_VBLANK_COLOURS = $E80E

SYSTEM_VBLANK_TIMERS = $E832

SYSTEM_VBLANK_TIMER_LOOP = $E834

SYSTEM_VBLANK_TIMER_NEXT = $E844

SYSTEM_VBLANK_REPEAT = $E857

SYSTEM_VBLANK_STICKS = $E873

SYSTEM_VBLANK_STICK_LOOP = $E877

SYSTEM_VBLANK_TRIGGER_LOOP = $E890

SYSTEM_VBLANK_PADDLE_LOOP = $E8AC

SYSTEM_VBLANK_STOP_REPEAT = $E8C3

;; Calls system timer 1's routine, through CDTMA1, when the timer reaches zero.
;; See: <SYSTEM_VBLANK>
CALL_TIMER_1 = $E8CA

;; Calls system timer 2's routine, through CDTMA2, when the timer reaches zero.
;; See: <SYSTEM_VBLANK>
CALL_TIMER_2 = $E8CD

;; Counts a system timer down by one, unless it is already zero.
;; In: X = the timer's offset from CDTMV1 (0, 2, 4, 6 or 8)
;; Out: A = 0 when the timer reached zero on this call, $FF otherwise, zero = set when it reached zero
;; Uses: Y
;; Keeps: X
;; See: <SYSTEM_VBLANK>
COUNT_DOWN_TIMER = $E8D0

COUNT_DOWN_TIMER_LOW = $E8DD

COUNT_DOWN_TIMER_RUNNING = $E8EA

;; Sets a system timer or a vertical blank vector, which SETVBV jumps to, so that no vertical blank sees half of it.
;;
;; It waits for the end of a scan line with WSYNC, then a few cycles more, past the point in the next line where ANTIC
;; raises the vertical blank's NMI, before storing both bytes. Item n's word is at VIMIRQ + 2n. Rev. A turned the
;; NMIs off instead, and had to run a vertical blank it had missed itself; rev. B's wait never stops the NMIs, so no
;; vertical blank or display list interrupt is lost, and it is shorter.
;; In: A = the item: 1-5 for CDTMV1-CDTMV5, 6 for VVBLKI, 7 for VVBLKD, X = the value's high byte, Y = its low byte
;; Out: X = A times two
;; Uses: A, INTEMP
;; Keeps: Y
;; See: <SETVBV>, <SYSTEM_VBLANK>
SET_VBLANK_VECTOR = $E8ED

SET_VBLANK_VECTOR_DELAY = $E8F7

;; Ends the vertical blank, which XITVBV jumps to and VVBLKD's default: pulls the Y, X and A that the NMI handler
;; pushed and returns from the interrupt.
;; See: <XITVBV>, <SYSTEM_VBLANK>
EXIT_VBLANK = $E905

;; rev. A's SET_VBLANK_VECTOR, where rev. B keeps a JMP to its own
SETVBV_REV_A = $E912

;; SIOINV: initializes SIO, at power-up and SYSTEM RESET: stops the cassette motor, releases the command line, sets
;; POKEY's serial port idle with the keyboard scanning, and makes serial I/O noisy.
;; Out: SOUNDR = 3, SSKCTL = 3
;; Uses: A
;; Keeps: X, Y
;; See: <SIOINV>, <SIO_MAIN>
SIO_INIT = $E944

;; SIOV: runs the command in the device control block (DDEVIC-DAUX2) on its serial bus device, or on the cassette.
;;
;; The command frame goes out with the command line asserted, and is sent again, up to <SIO_COMMAND_RETRIES> more
;; times, until the device acknowledges it. For a write (DSTATS bit 7) the data frame from DBUFLO/DBUFHI, DBYTLO/DBYTHI
;; long, follows, and must be acknowledged too. Then the device has DTIMLO seconds to answer COMPLETE or ERROR, and
;; for a read (DSTATS bit 6) to send the data frame. A failure tries the whole command once more
;; (<SIO_DEVICE_RETRIES>). The cassette goes to <SIO_CASSETTE> instead. Interrupts run throughout, with CRITIC set
;; to keep the vertical blank short; BREAK ends the command at once through <SIO_BREAK>.
;; In: DDEVIC..DAUX2 = the command, DSTATS = $80 to send data, $40 to receive it, 0 for neither
;; Out: Y = the status, DSTATS = the status, negative = set on an error
;; Uses: A, X, CDEVIC..TEMP, CRETRY, DRETRY, ERRFLG, TSTAT, STATUS, CASFLG
;; Errors: DSTATS = TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; Entry:
;;   SIO_MAIN_DONE = stops the serial interrupts and the noise and returns STATUS, for the cassette and BREAK
;; See: <SIOV>, <SIO_CASSETTE>, <SIO_SEND_AND_WAIT>, <SIO_RECEIVE_FRAME>
SIO_MAIN = $E959

SIO_MAIN_BUS = $E96B

SIO_MAIN_RETRY_COMMAND = $E974

SIO_MAIN_SEND_COMMAND = $E978

SIO_MAIN_COMMAND_FAILED = $E9BF

SIO_MAIN_ACKNOWLEDGED = $E9C6

SIO_MAIN_AWAIT_COMPLETE = $E9D7

SIO_MAIN_RECEIVE_DATA = $E9F0

SIO_MAIN_CHECK_ERROR = $E9F6

SIO_MAIN_CHECK_STATUS = $EA00

SIO_MAIN_RETRY = $EA06

SIO_MAIN_DONE = $EA0D

;; Receives the device's one-byte answer to a frame or a command into TEMP, and judges it.
;;
;; ACK and COMPLETE are success. ERROR sets STATUS to DERROR and anything else to DNACK; those, and a bad byte, set
;; ERRFLG. A timeout leaves ERRFLG clear.
;; In: CDTMV1 = the time allowed, running
;; Out: Y = $FF when a byte came, 0 when it timed out, STATUS = the status, TSTAT = the status
;; Uses: A, X, ERRFLG, TEMP
;; See: <SIO_AWAIT_RESPONSE>, <SIO_RECEIVE_FRAME>
SIO_GET_RESPONSE = $EA1A

SIO_GET_RESPONSE_NAK = $EA52

SIO_GET_RESPONSE_FAILED = $EA56

SIO_GET_RESPONSE_TIMED_OUT = $EA63

SIO_GET_RESPONSE_DONE = $EA65

;; Sends the frame from BUFRLO/BUFRHI to BFENLO/BFENHI, then its checksum, and waits until the last bit is out.
;;
;; It sends the first byte; <SIO_OUTPUT_NEEDED> and <SIO_OUTPUT_FINISHED> send the rest and set XMTDON. There is no
;; timeout, but BREAK ends the command through <SIO_BREAK>.
;; In: BUFRLO/BUFRHI = the frame, BFENLO/BFENHI = its end
;; Out: STATUS = SUCCES
;; Uses: A, X, Y, CHKSUM, CHKSNT, XMTDON
;; See: <SIO_SEND_ENABLE>, <SIO_OUTPUT_NEEDED>, <SIO_OUTPUT_FINISHED>
SIO_SEND_FRAME = $EA6B

SIO_SEND_FRAME_WAIT = $EA81

SIO_SEND_FRAME_CHECK = $EA88

;; The serial output needed interrupt's handler (VSEROR): sends the frame's next byte, adding it to the checksum, then
;; the checksum, then enables the output finished interrupt.
;;
;; The IRQ handler has pushed A, which the routine pulls before its RTI.
;; Keeps: X, Y
;; See: <VSEROR>, <SIO_SEND_FRAME>, <SIO_OUTPUT_FINISHED>
SIO_OUTPUT_NEEDED = $EA90

SIO_OUTPUT_NEEDED_CHECK_END = $EA98

SIO_OUTPUT_NEEDED_FINISH = $EAB1

SIO_OUTPUT_NEEDED_RETURN = $EABA

SIO_OUTPUT_NEEDED_NEXT_BYTE = $EABE

;; The serial output finished interrupt's handler (VSEROC): once the checksum has gone, sets XMTDON and disables the
;; interrupt.
;;
;; The IRQ handler has pushed A, which the routine pulls before its RTI.
;; Keeps: X, Y
;; See: <VSEROC>, <SIO_SEND_FRAME>
SIO_OUTPUT_FINISHED = $EACF

SIO_OUTPUT_FINISHED_RETURN = $EADE

;; Receives a frame into BUFRLO/BUFRHI to BFENLO/BFENHI, and its checksum unless NOCKSM is set, and releases the
;; command line.
;;
;; <SIO_INPUT_READY> takes the bytes and sets RECVDN. For the cassette, the checksum goes on from the speed bytes
;; <SIO_MEASURE_BAUD> stored.
;; In: BUFRLO/BUFRHI = the buffer, BFENLO/BFENHI = its end, CDTMV1 = the time allowed, running
;; Out: STATUS = the status
;; Uses: A, X, Y, CHKSUM, BUFRFL, RECVDN
;; Errors: STATUS = TIMOUT, FRMERR, OVRRUN or CHKERR
;; See: <SIO_RECEIVE_ENABLE>, <SIO_INPUT_READY>, <SIO_TIMED_OUT>
SIO_RECEIVE_FRAME = $EAE0

SIO_RECEIVE_FRAME_START = $EAE9

SIO_RECEIVE_FRAME_WAIT = $EAF9

SIO_RECEIVE_FRAME_CHECK = $EB00

;; Reports a timeout.
;; Out: STATUS = TIMOUT
;; Uses: A
;; Keeps: X, Y
SIO_TIMED_OUT = $EB0A

;; The serial input ready interrupt's handler (VSERIN): stores the byte received and adds it to the checksum, or, when
;; the frame is in, compares it with the checksum; records frame errors and overruns.
;;
;; Once the last byte is in it sets RECVDN; without a checksum (NOCKSM) at once, clearing NOCKSM, and otherwise when
;; the checksum byte arrives, setting BUFRFL until then.
;;
;; The IRQ handler has pushed A, which the routine pulls before its RTI.
;; Keeps: X, Y
;; Errors: STATUS = FRMERR, OVRRUN or CHKERR
;; See: <VSERIN>, <SIO_RECEIVE_FRAME>
SIO_INPUT_READY = $EB0F

SIO_INPUT_READY_OVERRUN = $EB1D

SIO_INPUT_READY_CHECK_FULL = $EB25

SIO_INPUT_READY_RECEIVED = $EB34

SIO_INPUT_READY_RETURN = $EB38

SIO_INPUT_READY_STORE = $EB3C

SIO_INPUT_READY_CHECK_END = $EB50

SIO_INPUT_READY_FULL = $EB64

;; Points SIO's buffer at the device control block's: BUFRLO/BUFRHI at DBUFLO/DBUFHI, BFENLO/BFENHI DBYTLO/DBYTHI
;; bytes on.
;; Out: BUFRLO/BUFRHI, BFENLO/BFENHI
;; Uses: A
;; Keeps: X, Y
SIO_SET_BUFFER = $EB6A

;; Reads or writes one cassette record, for <SIO_MAIN>.
;;
;; A write starts the motor with the mark tone playing, waits out the leader, and sends the record at 600 baud. A read
;; starts the motor, skips the leader's time, measures the record's baud rate and receives it, within DTIMLO seconds.
;; DAUX2 bit 7 asks for short gaps: shorter leaders, and the motor left running afterward.
;; In: DSTATS = bit 7 set to write, DAUX2 = bit 7 set for short gaps, DBUFLO..DBYTHI = the record
;; Out: Y = the status, DSTATS = the status, negative = set on an error
;; See: <SIO_MAIN>, <SIO_MEASURE_BAUD>
SIO_CASSETTE = $EB80

SIO_CASSETTE_WRITE_LEADER = $EB9B

SIO_CASSETTE_WRITE_WAIT = $EBA5

SIO_CASSETTE_READ = $EBB3

SIO_CASSETTE_READ_LEADER = $EBC1

SIO_CASSETTE_READ_WAIT = $EBCB

SIO_CASSETTE_DONE = $EBDF

SIO_CASSETTE_EXIT = $EBE9

;; System timer 1's routine while SIO waits (CDTMA1): clears TIMFLG, which ends the wait as a timeout.
;; Out: TIMFLG = 0
;; Uses: A
;; Keeps: X, Y
;; See: <SIO_START_TIMER>
SIO_TIMEOUT = $EBEC

;; SENDEV: sets POKEY up to send: the serial mode, the cassette's two tones when DDEVIC is the cassette, the serial
;; output needed interrupt, and the noise.
;; Uses: A, X, Y, SSKCTL, POKMSK
;; See: <SENDEV>, <SIO_ENABLE_INTERRUPTS>, <SIO_SEND_FRAME>
SIO_SEND_ENABLE = $EBF2

SIO_SEND_ENABLE_SET = $EC0C

;; Sets POKEY up to receive: the serial mode, its error bits cleared, the serial input ready interrupt, and the noise.
;; Uses: A, X, Y, SSKCTL, POKMSK
;; See: <SIO_ENABLE_INTERRUPTS>, <SIO_RECEIVE_FRAME>
SIO_RECEIVE_ENABLE = $EC1B

;; Enables the serial interrupts given, and sets the sound channels to play the traffic while SOUNDR is nonzero:
;; channel 4 always, and channels 1 and 2 (the tones) for the cassette; channel 3 stays silent.
;; In: A = POKMSK's new value
;; Uses: A, X, Y, POKMSK
SIO_ENABLE_INTERRUPTS = $EC31

SIO_ENABLE_INTERRUPTS_LOOP = $EC45

SIO_ENABLE_INTERRUPTS_DONE = $EC5E

;; Disables the serial interrupts and silences the four sound channels.
;; Uses: A, X, POKMSK
;; Keeps: Y
SIO_STOP = $EC5F

SIO_STOP_LOOP = $EC6D

;; Converts the device's timeout, DTIMLO in seconds, to vertical blanks for <SIO_START_TIMER>: DTIMLO times 64.
;; Out: X = the high byte, Y = the low byte
;; Uses: A
SIO_DEVICE_TIMEOUT = $EC75

;; Sends a frame after a short pause and waits for the device's answer.
;; In: BUFRLO/BUFRHI = the frame, BFENLO/BFENHI = its end
;; Out: Y = $FF when a byte came, 0 when it timed out, A = Y, zero = set when it timed out, TEMP = the answer
;; Uses: X, STATUS, TSTAT, ERRFLG
;; See: <SIO_SEND_FRAME>, <SIO_GET_RESPONSE>
SIO_SEND_AND_WAIT = $EC8A

SIO_SEND_AND_WAIT_DELAY = $EC8C

SIO_SEND_AND_WAIT_DELAY_INNER = $EC8E

;; Waits for the device's one-byte answer, with a timeout.
;; In: X = the time allowed in vertical blanks, high byte, Y = its low byte
;; Out: Y = $FF when a byte came, 0 when it timed out, A = Y, zero = set when it timed out, TEMP = the answer
;; Uses: X, STATUS, TSTAT, ERRFLG
;; See: <SIO_GET_RESPONSE>
SIO_AWAIT_RESPONSE = $EC9B

;; Turns the speed bytes' timing into POKEY's divider for the tape's baud rate.
;;
;; TIMER1 and TIMER2 hold VCOUNT and RTCLOK's low byte at the start and the end of <SIO_BAUD_EDGES> changes of the
;; input. Their difference in line pairs, from 88 up, indexes <SIO_BAUD_TABLE> in steps of eight, and the remainder
;; interpolates, adding <SIO_DIVIDER_STEP> for each; the result is less <SIO_POKEY_OFFSET>.
;; In: A = VCOUNT at the end, Y = RTCLOK+2 at the end, TIMER1 = the start
;; Out: Y = the divider's low byte, A = its high byte
;; Uses: X, TIMER1, TIMER2, TEMP1, ADDCOR
;; See: <SIO_MEASURE_BAUD>, <SIO_ADJUST_LINE>
SIO_COMPUTE_BAUD = $ECA3

SIO_COMPUTE_BAUD_FRAMES = $ECCC

SIO_COMPUTE_BAUD_INTERPOLATE = $ECE5

SIO_COMPUTE_BAUD_ADD = $ECF8

;; Counts a VCOUNT from where the vertical blank counts RTCLOK up, so that line pairs and RTCLOK's frames line up.
;; In: A = VCOUNT
;; Out: A = the line pairs since <SIO_VBLANK_LINE>, 0 to <SIO_LINE_PAIRS> less 1
;; Keeps: X, Y
SIO_ADJUST_LINE = $ED04

SIO_ADJUST_LINE_BEFORE = $ED0C

;; Measures the cassette's baud rate from the start of a record, sets POKEY to it, and starts the record's buffer
;; and checksum with the two speed bytes it has used.
;;
;; With interrupts disabled, it waits for the input to go to 0 (the first $55's start bit), times
;; <SIO_BAUD_EDGES> changes of the input with VCOUNT and RTCLOK, computes CBAUDL/CBAUDH through
;; <SIO_COMPUTE_BAUD>, and then lets nine more changes pass, to the second $55's stop bit. It stores $55 twice in
;; the buffer and $AA in CHKSUM, and resets the serial port for the record's third byte.
;; In: BUFRLO/BUFRHI = the record's buffer, CDTMV1 = the time allowed, running
;; Out: CBAUDL/CBAUDH = the divider, BUFRLO/BUFRHI = 2 bytes on, CHKSUM = $AA, STATUS = TIMOUT on a timeout
;; Uses: A, X, Y, TIMER1, TIMER2, TEMP1, TEMP3, SAVIO, ADDCOR
;; See: <SIO_CASSETTE>, <SIO_COMPUTE_BAUD>
SIO_MEASURE_BAUD = $ED10

SIO_MEASURE_BAUD_START = $ED17

SIO_MEASURE_BAUD_LEVEL = $ED1F

SIO_MEASURE_BAUD_EDGE = $ED3B

SIO_MEASURE_BAUD_TIMED_OUT = $ED44

SIO_MEASURE_BAUD_CHECK_EDGE = $ED48

SIO_MEASURE_BAUD_DONE = $ED6F

;; Ends the command when BREAK has been pressed: silences POKEY, stops the motor, releases the command line and returns
;; BRKABT from <SIO_MAIN> with the stack as it was there.
;; Out: STATUS = BRKABT, BRKKEY = $FF
;; See: <SIO_MAIN>
SIO_BREAK = $EDA0

;; Starts system timer 1 for SIO's timeout: TIMFLG is set now, and <SIO_TIMEOUT> clears it when the time is up.
;;
;; Rev. B sets TIMFLG after SETVBV has set the timer; rev. A set it first, so a timer 1 still running from before,
;; reaching zero just then, could clear the new flag and end the wait at once. Rev. B keeps Y; rev. A's SETVBV
;; returns Y = $3D after a missed vertical blank (<SET_VBLANK_VECTOR>).
;; In: X = the time in vertical blanks, high byte, Y = its low byte
;; Out: TIMFLG = 1
;; Uses: A, X, Y, CDTMA1, CDTMV1
;; See: <SIO_TIMEOUT>, <SETVBV>
SIO_START_TIMER = $EDB9

;; The dividers for the tape's baud rate, by the line pairs ten bits take: 88, 96, ... 176, about 11.4 a line pair.
;; See: <SIO_COMPUTE_BAUD>
SIO_BAUD_TABLE = $EDD0

;; Initializes the disk handler, through DISKIV: sets the format timeout, DSKTIM, to 160 seconds.
;; Out: A = DISK_FORMAT_TIMEOUT
;; Keeps: X, Y
;; See: <DISK_HANDLER>
DISK_INIT = $EDEA

;; Runs a disk command, through DSKINV: completes the device control block for the drive and calls SIO.
;;
;; The caller sets DUNIT, DCOMND, the buffer (DBUFLO/DBUFHI) and the sector (DAUX1/DAUX2). Every command but a write
;; with verify ('W') and a status ('S') receives 128 bytes, so a plain write ('P') isn't supported. A status reads
;; 4 bytes into DVSTAT, whatever the buffer, and keeps the drive's format timeout from it in DSKTIM. A format ('!')
;; waits DSKTIM seconds, and afterwards DBYTLO/DBYTHI count the bytes of the list of bad sectors at the start of the
;; buffer, the words before the $FFFF that ends it. Every other command waits 7 seconds.
;; In: DUNIT = the drive (1-4), DCOMND = the command, DBUFLO/DBUFHI = the buffer, DAUX1/DAUX2 = the sector
;; Out: Y = the status, also in DSTATS, negative = set on an error
;; Uses: A, X, DDEVIC, DTIMLO, DBYTLO/DBYTHI, BUFADR, DVSTAT (status)
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; See: <DISK_INIT>, <DSKINV>, <SIOV>
DISK_HANDLER = $EDF0

DISK_HANDLER_1 = $EE01

DISK_HANDLER_2 = $EE11

DISK_HANDLER_3 = $EE21

DISK_HANDLER_STATUS = $EE32

DISK_HANDLER_FORMAT = $EE43

DISK_HANDLER_NEXT = $EE4F

DISK_HANDLER_LOW = $EE51

DISK_HANDLER_DONE = $EE69

;; Points BUFADR at the device control block's buffer.
;; Out: BUFADR = DBUFLO/DBUFHI
;; Uses: A
;; Keeps: X, Y
DISK_POINT_BUFFER = $EE6D

;; Initializes the printer handler: sets the timeout, PTIMOT, to 30 seconds.
;; Out: A = PRINTER_FIRST_TIMEOUT
;; Keeps: X, Y
;; See: <PRINTER_STATUS>
PRINTER_INIT = $EE78

;; The address of DVSTAT, where a status goes, for <PRINTER_SET_DCB>.
PRINTER_STATUS_ADDRESS = $EE7D

;; The address of PRNBUF, the line buffer, for <PRINTER_SET_DCB>.
PRINTER_BUFFER_ADDRESS = $EE7F

;; The printer's STATUS: reads its 4-byte status into DVSTAT, and keeps its timeout from it in PTIMOT.
;;
;; The command's auxiliary byte is also 'S'. PBUFSZ is left at 4 until the next put or close sets it from the mode.
;; Out: Y = the status, negative = set on an error (on success the flags follow PTIMOT), DVSTAT = the printer's status
;; Uses: A, X, PBUFSZ, DDEVIC..DAUX1
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; Entry: PRINTER_STATUS_DONE = returns at once, for GET and SPECIAL, which the printer lacks: Y is CIO's FNCNOT
;; See: <PRINTER_SAVE_TIMEOUT>
PRINTER_STATUS = $EE81

PRINTER_STATUS_DONE = $EE9E

;; The printer's OPEN: reads the printer's status, for its timeout, and empties the line buffer.
;;
;; The printer's mode is read from ICAX2Z on each put and close, so the open doesn't look at it.
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, PBPNT, PBUFSZ, DDEVIC..DAUX1
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; See: <PRINTER_STATUS>
PRINTER_OPEN = $EE9F

;; The printer's PUT: adds a byte to the line in PRNBUF, and prints the line when it is full or the byte is an end of
;; line.
;;
;; An end of line stays in the line, and blanks fill the rest of it. Printing empties the buffer.
;; In: A = the byte, ICAX2Z = the mode
;; Out: Y = SUCCES, or the status when a line was printed, negative = set on an error
;; Uses: A, X, PTEMP, PBPNT, PBUFSZ, DDEVIC..DAUX1
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; Entry: PRINTER_PUT_PAD = pads the line from X with blanks and prints it, for <PRINTER_CLOSE>
;; See: <PRINTER_SET_MODE>
PRINTER_PUT = $EEA7

PRINTER_PUT_PAD = $EEC1

PRINTER_PUT_PAD_LOOP = $EEC3

PRINTER_PUT_LINE = $EECB

;; The printer's CLOSE: prints the line in PRNBUF, padded with blanks, if it holds anything.
;; In: ICAX2Z = the mode
;; Out: Y = SUCCES, or the status when a line was printed, negative = set on an error
;; Uses: A, X, PBPNT, PBUFSZ, DDEVIC..DAUX1
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; See: <PRINTER_PUT>
PRINTER_CLOSE = $EEDC

;; Fills in DDEVIC..DAUX1 for the printer, with DCOMND and DAUX1 already set.
;;
;; A status receives; a line is sent. The byte count is PBUFSZ and the timeout PTIMOT.
;; In: X = the buffer's low byte, Y = its high byte, DCOMND = the command
;; Uses: A, X, DBUFLO/DBUFHI, DDEVIC, DUNIT, DSTATS, DBYTLO/DBYTHI, DTIMLO
;; Keeps: Y
PRINTER_SET_DCB = $EEE6

PRINTER_SET_DCB_1 = $EF01

;; Keeps the printer's timeout from the status in DVSTAT, in PTIMOT.
;; Out: A = PTIMOT = the timeout, in seconds
;; Keeps: X, Y
PRINTER_SAVE_TIMEOUT = $EF14

;; Sets up a line for the mode in ICAX2Z: its length in PBUFSZ, and a write command with the mode as its auxiliary
;; byte.
;;
;; A mode other than 'N', 'D' or 'S' is taken as 'N'. The OS User's Manual names 'W' for wide printing, but the code
;; tests 'D'.
;; In: ICAX2Z = the mode
;; Out: PBUFSZ = the line's length, DCOMND = 'W', DAUX1 = the mode
;; Uses: A, X, Y
PRINTER_SET_MODE = $EF1A

PRINTER_SET_MODE_TEST = $EF1E

PRINTER_SET_MODE_DOUBLE = $EF26

PRINTER_SET_MODE_SIDEWAYS = $EF2E

PRINTER_SET_MODE_STORE = $EF34

PRINTER_SET_MODE_UNKNOWN = $EF3D

;; Initializes the cassette handler: sets the baud rate, CBAUDL/CBAUDH, to 600 baud.
;; Out: A = >SIO_CASSETTE_DIVIDER
;; Keeps: X, Y
;; Entry: CASSETTE_SPECIAL = returns at once, for SPECIAL, which the cassette lacks: Y is CIO's FNCNOT
CASSETTE_INIT = $EF41

CASSETTE_SPECIAL = $EF4B

;; The cassette's OPEN: opens the tape for reading or writing, as ICAX1Z says.
;;
;; ICAX2Z picks the gaps between records, kept in FTYPE: negative for short ones, written and read without stopping
;; the motor. An open mode that is neither reading nor writing returns with CIO's FNCNOT, where the OS User's Manual
;; says NVALID.
;; In: ICAX1Z = the open mode, OREAD or OWRIT, ICAX2Z = the gaps' type
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, FTYPE, WMODE, FEOF, BPTR, BLIM, FREQ, PACTL, CDTMV3, CDTMF3, AUDF3, AUDF4, DDEVIC, SSKCTL, SKCTL, POKMSK
;; Errors: Y = BRKABT for BREAK, or the keyboard's status
;; See: <CASSETTE_OPEN_READ>, <CASSETTE_OPEN_WRITE>
CASSETTE_OPEN = $EF4C

;; Opens the tape for reading, through CSOPIV: beeps once, waits for a key, then starts the motor and waits about 10
;; seconds for the leader to go by.
;;
;; The buffer is left empty, so the first get reads a record. BREAK isn't tested during the wait.
;; In: FTYPE = the gaps' type
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, WMODE, FEOF, BPTR, BLIM, FREQ, CDTMV3, CDTMF3, PACTL
;; Errors: Y = the keyboard's status: BRKABT for BREAK, EOFERR for CTRL+3
;; Entry: CASSETTE_OPEN_BREAK = ends an open for BREAK, with Y = BRKABT and BRKKEY set again,
;;   CASSETTE_OPEN_FAILED = ends an open that failed, with Y = the status
;; See: <CSOPIV>, <CASSETTE_BEEP>
CASSETTE_OPEN_READ = $EF5D

CASSETTE_OPEN_READ_WAIT = $EF7C

CASSETTE_OPEN_BREAK = $EF8B

CASSETTE_OPEN_FAILED = $EF8F

;; Opens the tape for writing: beeps twice, waits for a key, then starts the motor and writes about 20 seconds of
;; leader.
;;
;; SENDEV puts POKEY in two-tone mode, so the leader is the steady mark tone, channel 1's.
;; In: FTYPE = the gaps' type
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, WMODE, BPTR, FREQ, PACTL, AUDF3, AUDF4, DDEVIC, CDTMV3, CDTMF3, SSKCTL, SKCTL, POKMSK (SENDEV)
;; Errors: Y = BRKABT for BREAK, or the keyboard's status
;; Entry: CASSETTE_OPEN_DONE = ends an open that succeeded, with Y = SUCCES
;; See: <CASSETTE_BEEP>, <SENDEV>
CASSETTE_OPEN_WRITE = $EF95

CASSETTE_OPEN_WRITE_WAIT = $EFC6

CASSETTE_OPEN_DONE = $EFD3

;; The cassette's GET: returns the next byte of the file, reading a record when the buffer is used up.
;; Out: A = the byte, Y = the status, negative = set on an error or at the end of the file
;; Uses: X, BPTR, BLIM, FEOF, DDEVIC..DAUX2
;; Errors: Y = EOFERR at the end of the file, or SIO's status
;; Entry: CASSETTE_GET_DONE = returns, for <CASSETTE_READ_BLOCK>'s errors
;; See: <CASSETTE_READ_BLOCK>
CASSETTE_GET = $EFD6

CASSETTE_GET_DONE = $EFE8

;; Reads a record into CASBUF, through RBLOKV, then returns its first byte as <CASSETTE_GET> does.
;;
;; A full record holds 128 bytes and a partial one as many as its last byte says. An end-of-file record sets FEOF, and
;; every get after it returns EOFERR. A partial record that counts 0 bytes is passed over to the next record.
;; In: FTYPE = the gaps' type
;; Out: A = the byte, Y = the status, negative = set on an error or at the end of the file
;; Uses: X, BPTR, BLIM, FEOF, DDEVIC..DAUX2
;; Errors: Y = EOFERR at the end of the file, or SIO's status
;; Entry: CASSETTE_READ_BLOCK_EOF = returns EOFERR, for <CASSETTE_GET>
;; See: <RBLOKV>, <CASSETTE_SIO>
CASSETTE_READ_BLOCK = $EFE9

CASSETTE_READ_BLOCK_LIMIT = $F005

CASSETTE_READ_BLOCK_END = $F00B

CASSETTE_READ_BLOCK_EOF = $F00D

;; The cassette's PUT: adds a byte to the record in CASBUF, writing it as a full record when it holds 128 bytes.
;; In: A = the byte
;; Out: Y = SUCCES, or the status when a record was written; the flags don't follow it
;; Uses: A, X, BPTR, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <CASSETTE_WRITE_RECORD>
CASSETTE_PUT = $F010

CASSETTE_PUT_RECORD = $F01E

;; The cassette's STATUS, which has nothing to tell.
;; Out: Y = SUCCES
;; Keeps: A, X
CASSETTE_STATUS = $F028

;; The cassette's CLOSE: after writing, writes what is left in a partial record and then the end-of-file record; then
;; stops the motor.
;;
;; A partial record's unused bytes are whatever the buffer held. An error writing it skips the end-of-file record.
;; In: WMODE = negative when writing
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, CASBUF, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <CASSETTE_WRITE_RECORD>
CASSETTE_CLOSE = $F02B

CASSETTE_CLOSE_MOTOR_OFF = $F032

CASSETTE_CLOSE_WRITE = $F038

CASSETTE_CLOSE_END = $F046

CASSETTE_CLOSE_CLEAR = $F04A

;; Beeps the console speaker a number of times, then waits for a key, the prompt to set up the tape.
;;
;; Each beep is half a second of a tone made by toggling CONSOL's speaker bit in a delay loop, timed by RTCLOK, and the
;; beeps are a sixth of a second apart. The key comes from the keyboard handler's GET.
;; In: A = the number of beeps
;; Out: Y = the keyboard's status, A = Y, negative = set on an error
;; Uses: X, FREQ, CONSOL
;; Errors: Y = BRKABT for BREAK, EOFERR for CTRL+3
;; See: <CASSETTE_WAIT_KEY>
CASSETTE_BEEP = $F058

CASSETTE_BEEP_NEXT = $F05A

CASSETTE_BEEP_CYCLE = $F060

CASSETTE_BEEP_HIGH = $F069

CASSETTE_BEEP_LOW = $F071

CASSETTE_BEEP_GAP_WAIT = $F081

CASSETTE_BEEP_KEY = $F087

;; Waits for a key through the keyboard handler's GET, whose address less 1 it pushes from KEYBDV and returns to.
;; Out: A = the key, Y = the status: BRKABT for BREAK, EOFERR for CTRL+3
;; See: <KEYBDV>
CASSETTE_WAIT_KEY = $F08C

;; Reads or writes a record of CASBUF through SIO, with the gaps FTYPE asks for.
;; In: A = CASSETTE_READ or CASSETTE_WRITE, FTYPE = the gaps' type
;; Out: Y = the status, negative = set on an error
;; Uses: A, X, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <SIOV>
CASSETTE_SIO = $F095

CASSETTE_SIO_DIRECTION = $F0C6

;; Writes CASBUF's record with its speed bytes and the control byte given.
;; In: A = the control byte, CASSETTE_FULL, CASSETTE_PARTIAL or CASSETTE_END
;; Out: Y = the status, negative = set on an error
;; Uses: A, X, CASBUF..CASBUF+2, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <CASSETTE_SIO>
CASSETTE_WRITE_RECORD = $F0D2

;; The handler table that start-up copies to <HATABS>: the printer, the cassette, the screen editor, the display
;; and the keyboard.
;;
;; HATABS is cleared first, so the zero after these entries ends the table until DOS adds its own.
;; See: <COLD_START>, <HATABS>
DEFAULT_HANDLERS = $F0E3

;; The memo pad's message: a clear screen and its title.
;; See: <MEMO_PAD>
MEMO_PAD_MESSAGE = $F0F2

;; The message a failed boot prints.
;; See: <SHOW_BOOT_ERROR>
BOOT_ERROR_MESSAGE = $F10D

;; The screen editor's device name, which start-up opens on IOCB 0.
;; See: <COLD_START>
EDITOR_NAME = $F118

;; Starts again after SYSTEM RESET, WARMSV's target: the power-up start without clearing all of RAM.
;;
;; When the last power-up start did not finish (COLDST is still set), this is a power-up start. Otherwise it sets
;; WARMST and joins <COLD_START>, which clears only the OS's RAM, calls the booted programs' initialization again
;; and restarts the cartridge, the booted program or the memo pad.
;; See: <COLD_START>, <WARMST>, <COLDST>
WARM_START = $F11B

;; Starts the machine at power-up, COLDSV's target: tests and clears RAM, sets up the hardware and the OS, starts
;; the cartridges and the handlers, boots the cassette and the disk, and runs a cartridge, the booted program or the
;; memo pad.
;;
;; In order:
;; - Starts a diagnostic cartridge (<TEST_MEMORY>), finds the top of RAM in TRAMSZ, and zeroes the hardware
;;   registers.
;; - Power-up clears RAM from $0008 to the top, points DOSVEC at the memo pad and sets COLDST; SYSTEM RESET clears
;;   only $0010-$007F and pages two and three, keeping the boot flags and vectors below POKMSK.
;; - Sets the margins, the interrupt vectors (from <DEFAULT_INTERRUPT_VECTORS>) and the OS's variables, starts the
;;   handlers, CIO, SIO and the interrupts (<INIT_OS>), enables IRQs and copies <DEFAULT_HANDLERS> to HATABS.
;; - Starts each cartridge there is, the right one (B) first: TSTDAT and TRAMSZ then say whether each is there.
;; - Opens the screen editor on IOCB 0, starting again if that fails, and waits a few frames for the screen.
;; - Boots the cassette if START was held (<CASSETTE_BOOT>), then the disk when there is no cartridge or a cartridge
;;   asks for it (<DISK_BOOT>). After SYSTEM RESET these only call the booted programs' initialization.
;; - Clears COLDST, then runs the left cartridge, or the right one, if its flags say to run, and otherwise jumps
;;   through DOSVEC.
;;
;; A right cartridge without its run bit (and no left one that runs) sends this back to the disk boot, again and
;; again, without end.
;;
;; Entry:
;;   COLD_START_FLAG = <WARM_START> joins here, with A = $FF for WARMST
;; See: <WARM_START>, <TEST_MEMORY>, <INIT_OS>, <CASSETTE_BOOT>, <DISK_BOOT>, <MEMO_PAD>
COLD_START = $F125

COLD_START_FLAG = $F128

COLD_START_CLEAR_RAM = $F140

COLD_START_WARM_CLEAR = $F160

COLD_START_WARM_CLEAR_PAGES = $F163

COLD_START_WARM_CLEAR_ZERO_PAGE = $F16E

COLD_START_SET_UP = $F173

COLD_START_VECTORS = $F17D

COLD_START_HANDLERS = $F18C

COLD_START_LEFT_CART = $F1AC

COLD_START_OPEN_EDITOR = $F1BD

COLD_START_DELAY = $F1DB

COLD_START_RIGHT_FLAGS = $F1F1

COLD_START_BOOT_FLAG = $F1F8

COLD_START_DISK_BOOT = $F1FC

COLD_START_FINISHED = $F1FF

COLD_START_RIGHT_RUN = $F212

COLD_START_DOS = $F220

;; The memo pad, BLKBDV's target and DOSVEC's at power-up: clears the screen, shows its title, and reads lines from
;; the screen editor for ever, so that what is typed can be edited on the screen and goes nowhere.
;; See: <BLKBDV>, <DOSVEC>, <CALL_EDITOR_GET>
MEMO_PAD = $F223

MEMO_PAD_LOOP = $F22A

;; Gets a byte from the screen editor, through the GET BYTE vector in its table of vectors.
;; Out: A = the byte, Y = the status
;; See: <EDITRV>
CALL_EDITOR_GET = $F230

;; Initializes the left cartridge (A) through CARTAD.
;; See: <CARTAD>
INIT_LEFT_CART = $F239

;; Initializes the right cartridge (B) through CARTADB.
;; See: <CARTADB>
INIT_RIGHT_CART = $F23C

;; Starts a diagnostic cartridge, if the left slot holds one, and otherwise finds the top of RAM.
;;
;; A diagnostic cartridge has a zero at CART that a write doesn't change (so it is ROM) and bit 7 set in CARTFG; it
;; starts through CARTAD and never returns. The memory test then complements the first byte of each 4K block from
;; $1000 up, restoring it, until one doesn't change.
;;
;; Rev. A and PAL decrement CART even when it is nonzero, so with RAM in the left slot each SYSTEM RESET takes 1 from
;; that byte of RAM; rev. B leaves it alone. They also keep the byte under test in TSTDAT and its complement in
;; RAMLO, where rev. B compares with the byte in memory and complements it back.
;; Out: TRAMSZ = the page where RAM ends, a multiple of $10
;; Uses: A, Y, RAMLO, RAMLO+1, TSTDAT
;; Keeps: X
;; See: <CART>, <CARTFG>, <RAMSIZ>
TEST_MEMORY = $F23F

TEST_MEMORY_RESTORE = $F254

TEST_MEMORY_RAM = $F257

TEST_MEMORY_LOOP = $F25F

TEST_MEMORY_DONE = $F276

;; Writes zero to every address of GTIA's, POKEY's, the PIA's and ANTIC's pages, most of which the chips don't decode.
;; Out: A = 0, X = 0
;; Keeps: Y
CLEAR_HARDWARE = $F277

CLEAR_HARDWARE_LOOP = $F27A

;; Sets the OS's variables, starts the handlers, CIO, SIO and the interrupts, and notes START held for a cassette
;; boot.
;;
;; BRKKEY becomes $FF (BREAK not pressed), BRKKY points at the BREAK key's handler (in rev. B, which added it),
;; RAMSIZ and MEMTOP at the top of RAM, and MEMLO at $0700. Each handler starts through the JMP at the end of its
;; table of vectors: the screen editor, the display, the keyboard, the printer and the cassette.
;; Out: CKEY = incremented when START is held
;; Uses: A, X, Y
;; See: <COLD_START>, <CIOINV>, <SIOINV>, <INTINV>
INIT_OS = $F28A

INIT_OS_DONE = $F2CE

;; Boots the disk at power-up, or calls the disk-booted program's initialization after SYSTEM RESET.
;;
;; When drive 1 answers a status command, the boot reads sector 1 into $0400 and goes on in <BOOT_LOAD>. An error
;; reading sector 1, or from the initialization, prints "BOOT ERROR" and starts again from sector 1; one reading a
;; later sector prints it and reads that sector again, for as long as it fails. After SYSTEM RESET, it calls DOSINI
;; if a disk boot succeeded.
;; Uses: A, X, Y
;; See: <BOOT_LOAD>, <BOOTQ>, <DOSINI>
DISK_BOOT = $F2CF

DISK_BOOT_DONE = $F2DC

DISK_BOOT_COLD = $F2DD

DISK_BOOT_START = $F2ED

;; Loads a boot from the disk or the cassette, block by block, and starts it.
;;
;; The first block's header gives the boot's flags (DFLAGS), its number of blocks (DBSECT), where it loads (BOOTAD)
;; and its initialization (DOSINI). Each 128-byte block is copied from $0400 to its place; a cassette boot then reads
;; the end of the file. The boot's code at BOOTAD+6 is called, and returns carry set on failure; then DOSINI is
;; called, and BOOTQ gets bit 0.
;;
;; On a disk, a failed read is tried again and a failed initialization restarts the boot. On the cassette, a
;; failure prints "BOOT ERROR" and returns (printing it twice when a block after the first fails).
;; Out: BOOTQ = incremented on success
;; Uses: A, X, Y, RAMLO
;; See: <DISK_BOOT>, <CASSETTE_BOOT>, <DFLAGS>, <DBSECT>, <BOOTAD>, <DOSINI>
BOOT_LOAD = $F301

BOOT_LOAD_FAILED = $F306

BOOT_LOAD_HEADER = $F30E

BOOT_LOAD_HEADER_LOOP = $F310

BOOT_LOAD_BLOCK = $F32D

BOOT_LOAD_COPY = $F32F

BOOT_LOAD_NEXT = $F34C

BOOT_LOAD_LAST = $F35A

BOOT_LOAD_INIT = $F361

;; Calls the boot's own code, 6 bytes into what it loaded, which returns carry set when the boot failed.
;; Out: carry = set when the boot failed
;; Uses: RAMLO
;; See: <BOOTAD>
CALL_BOOT_INIT = $F36C

;; Calls the disk-booted program's initialization through DOSINI.
;; See: <DOSINI>
CALL_DOSINI = $F37E

;; Prints "BOOT ERROR" on the screen editor.
;; Out: Y = the status
;; Uses: A, X
;; See: <SHOW_MESSAGE>
SHOW_BOOT_ERROR = $F381

;; Prints a message, ending with an end of line, through IOCB 0, the screen editor.
;; In: X = the message's address, low byte, Y = its high byte
;; Out: Y = the status, negative = an error
;; Uses: A, X
;; See: <CIOV>
SHOW_MESSAGE = $F385

;; Reads a boot's next block into $0400: a cassette record when CASSBT is set, and otherwise sector DAUX1 from
;; drive 1.
;; Out: Y = the status, negative = an error
;; Uses: A, X
;; See: <RBLOKV>, <DSKINV>
READ_BOOT_BLOCK = $F39D

READ_BOOT_BLOCK_DISK = $F3A4

;; Boots the cassette at power-up when START was held, or calls the cassette-booted program's initialization after
;; SYSTEM RESET.
;;
;; The boot opens the cassette for reading with short gaps between records and loads through <BOOT_LOAD>. Then,
;; whether or not it succeeded, BOOTQ's bit 0 moves to bit 1 and DOSINI is copied to CASINI; a failure leaves BOOTQ 0.
;; Uses: A, X, Y
;; See: <BOOT_LOAD>, <CKEY>, <CASINI>, <BOOTQ>
CASSETTE_BOOT = $F3B2

CASSETTE_BOOT_DONE = $F3BF

CASSETTE_BOOT_COLD = $F3C0

CASSETTE_BOOT_EXIT = $F3E0

;; Calls the cassette-booted program's initialization through CASINI.
;; See: <CASINI>
CALL_CASINI = $F3E1

;; Initializes the display, editor and keyboard handlers, at power-up and SYSTEM RESET: no key waiting, RAMTOP from
;; MEMTOP, and caps lock on.
;;
;; All three handlers' tables have this as their initialization. RAMTOP is MEMTOP's page rounded down to a 4K
;; boundary.
;; Out: CH = KEY_NONE, RAMTOP, SHFLOK = KEY_SHIFT
;; Uses: A
;; Keeps: X, Y
;; See: <EDITRV>, <SCRENV>, <KEYBDV>
EDITOR_INIT = $F3E4

;; The display handler's (S:) open: sets up the display mode ICAX2 asks for, with a text window and a cleared screen
;; as ICAX1 asks.
;;
;; Mode 0 opens as the screen editor does (<EDITOR_OPEN>), full and cleared whatever ICAX1 says. The open sets the
;; character set, the colours and the tab stops, then allocates the screen memory down from RAMTOP and builds the
;; display list below it, backwards, ending at the top of a page in modes 7-11 so that it doesn't cross a 1K
;; boundary. Modes 8-11 take a second LMS at the 4K boundary their screen crosses, and modes 9-11 set GTIA's mode
;; in GPRIOR. A split screen's window is four text lines at RAMTOP-$A0, which TXTMSC holds; the graphics' screen
;; starts at SAVMSC. MEMTOP ends just below the display list. Unless ICAX1 says not to, the screen is cleared and
;; the window's cursor homed. On an error the screen editor is opened again in mode 0.
;; In: ICAX1Z = the open mode (OSPLIT for a text window, OCLEAR not to clear), ICAX2Z = the display mode
;; Out: Y = the status, A = ATACHR (Y again on an error), DSTAT = SUCCES
;; Errors: Y = BADMOD for a mode beyond 11, SCRMEM when the screen would reach APPMHI
;; Uses: X, DINDEX, CHBAS, CHACT, SDMCTL, POKMSK, IRQEN, TINDEX, SWPFLG, CRSINH, TABMAP, COLOR0..COLOR4, TXTMSC,
;;   GPRIOR, SAVMSC, BOTSCR, SDLSTL, SDLSTH, MEMTOP, TXTROW, TXTCOL, HOLD1, ADRESS, SAVADR, TOADR
;; See: <EDITOR_OPEN>, <DISPLAY_SHOW_CURSOR>
DISPLAY_OPEN = $F3F6

;; The screen editor's (E:) open, and the display handler's for mode 0: a full text screen, cleared.
;;
;; <SCREEN_EDITOR_CHECK> calls it to put mode 0 back when the editor is used on a full graphics screen.
;; It changes what <DISPLAY_OPEN> lists.
;; In: ICAX1Z = the open mode
;; Out: Y = the status, A = ATACHR (Y again on an error), DSTAT = SUCCES
;; See: <DISPLAY_OPEN>
EDITOR_OPEN = $F3FC

EDITOR_OPEN_MODE = $F404

EDITOR_OPEN_TABS = $F430

EDITOR_OPEN_COLOURS = $F438

EDITOR_OPEN_VALID = $F457

EDITOR_OPEN_ALLOCATE = $F460

EDITOR_OPEN_PRIORITY = $F48B

EDITOR_OPEN_WAIT = $F496

EDITOR_OPEN_LIST = $F4AB

EDITOR_OPEN_WINDOW = $F4D5

EDITOR_OPEN_LINES = $F4F5

EDITOR_OPEN_LOWER = $F4FA

EDITOR_OPEN_UPPER = $F51C

EDITOR_OPEN_TOP = $F524

EDITOR_OPEN_CLEAR = $F577

EDITOR_OPEN_ENABLE = $F588

;; The display handler's (S:) get: reads the character or pixel at the cursor and moves the cursor on.
;;
;; <EDITOR_GET> reads a logical line's characters from the screen with it.
;; Out: A = the ATASCII character or the pixel's colour, Y = the status, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, CHAR, COLCRS, ROWCRS, LOGCOL
DISPLAY_GET = $F593

;; Reads the data at the cursor: a character's internal code, or a pixel's colour.
;; Out: A = CHAR = the data, zero = it is 0
;; Uses: X, Y, ADRESS, SHFAMT
DISPLAY_READ = $F5A2

DISPLAY_READ_SHIFT = $F5AA

DISPLAY_READ_DONE = $F5B1

;; The display handler's (S:) put: writes a character or a pixel at the cursor and moves the cursor on.
;;
;; Of the control codes, only clear screen and EOL are obeyed; the rest are shown.
;; In: A = the ATASCII character, or the colour
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, CHAR, COLCRS, ROWCRS, LOGCOL, OLDROW, OLDCOL
DISPLAY_PUT = $F5B7

;; Shows the character in ATACHR at the cursor and moves the cursor on, or starts a new line for EOL.
;;
;; <EDITOR_PUT_CHARACTER> joins here for a character it doesn't obey.
;; In: ATACHR = the character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, CHAR, COLCRS, ROWCRS, LOGCOL, OLDROW, OLDCOL
DISPLAY_SHOW = $F5CA

DISPLAY_SHOW_CHARACTER = $F5D7

;; Writes the character or colour in ATACHR at the cursor, after waiting while CTRL+1 has stopped the screen.
;;
;; The cursor's position is kept in OLDROW and OLDCOL, where DRAWTO starts. The character goes from ATASCII to the
;; internal code; a colour's bits pass through, the rest being masked off.
;; In: ATACHR = the character or colour
;; Uses: A, X, Y, CHAR, OLDROW, OLDCOL, TMPCHR
;; See: <ATASCII_TO_INTERNAL>
DISPLAY_PLOT = $F5E0

DISPLAY_PLOT_CURSOR = $F5E7

;; Writes a character's internal code, or a colour, at the cursor.
;; In: A = the data
;; Out: CHAR = the data
;; Uses: A, X, Y, ADRESS, SHFAMT, TMPCHR
DISPLAY_WRITE = $F5FF

DISPLAY_WRITE_SHIFT = $F608

DISPLAY_WRITE_MERGE = $F610

;; Keeps the data under the cursor in OLDCHR and, in mode 0 unless CRSINH hides it, shows the cursor by inverting
;; it; then returns the status.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, OLDCHR, CHAR
DISPLAY_SHOW_CURSOR = $F621

;; Returns the display handler's status and resets it: the end of each handler call, and the close of E:, S: and K:.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Entry: DISPLAY_IGNORE = only returns: the SPECIAL of E: and K:, and K:'s PUT BYTE
;; Keeps: X
DISPLAY_RETURN = $F634

DISPLAY_IGNORE = $F63D

;; The screen editor's (E:) get: returns the next character of a logical line, reading the line from the screen once
;; RETURN has been pressed.
;;
;; When no line is waiting, it echoes the keys typed and obeys their control codes, sounding the bell as the logical
;; line nears its end, until RETURN. It then measures the logical line from BUFSTR, where the input began or the
;; cursor moves put it, to its last character that isn't blank, and returns it a character a call, then an EOL,
;; after which the cursor goes to the next line. With a forced read open, <KEYBOARD_GET> answers RETURN at once, so
;; the line already on the screen is read. BREAK and CTRL+3 end the line with their status.
;; Out: A = the character, Y = the status, DSTAT = SUCCES
;; Errors: Y = BRKABT for BREAK, EOFERR for CTRL+3, CRSROR when the cursor is outside the screen
;; Uses: X, ATACHR, BUFCNT, BUFSTR, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
;; See: <EDITOR_PUT_CHARACTER>, <SCREEN_MEASURE_LINE>
EDITOR_GET = $F63E

EDITOR_GET_KEY = $F650

EDITOR_GET_NEXT = $F66B

EDITOR_GET_LINE = $F66E

EDITOR_GET_BUFFERED = $F67C

EDITOR_GET_SKIP = $F680

EDITOR_GET_END = $F691

;; Jumps to the routine at ADRESS, so that a JSR here calls it.
;; In: ADRESS = the routine
EDITOR_CALL_ADRESS = $F6A1

;; The screen editor's (E:) put: obeys a control code, or shows any other character, in the text window.
;; In: A = the ATASCII character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, ESCFLG, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
;; See: <EDITOR_PUT_CHARACTER>
EDITOR_PUT = $F6A4

;; Obeys the control code in ATACHR or shows the character, with the text window's variables swapped in, and swaps
;; them out again.
;;
;; A control code is shown instead when DSPFLG is set or it follows ESC; either way ESCFLG is cleared. Its routine
;; comes from the control code table, <CONTROL_CODES>.
;; In: ATACHR = the character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, ESCFLG, ADRESS, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
EDITOR_PUT_CHARACTER = $F6AD

EDITOR_PUT_SHOW = $F6B5

EDITOR_PUT_CONTROL = $F6BE

;; Discards the key in CH and waits for another, for a key that types nothing.
;; Out: A = the character, Y = the status, DSTAT = SUCCES
;; See: <KEYBOARD_GET>
KEYBOARD_GET_AGAIN = $F6DD

;; The keyboard handler's (K:) get: waits for a key and returns its ATASCII character.
;;
;; The keys that type nothing (the Atari key, CAPS/LOWR and the unused codes) take effect and are discarded, and
;; the next key is waited for. With caps lock on, an unshifted letter is looked up again as SHIFT or CTRL with it.
;; Characters other than the control codes are inverted while inverse video is on. A forced read (ICAX1Z bit 0)
;; returns EOL at once, without a key, which is how the screen editor reads the screen without waiting for RETURN.
;; In: ICAX1Z = the open mode
;; Out: A = ATACHR = the character, Y = the status, DSTAT = SUCCES
;; Errors: Y = BRKABT, A = EOL for BREAK; Y = EOFERR, A = EOL for CTRL+3
;; Uses: X, CH, HOLDCH, INVFLG, SHFLOK, BRKKEY
;; See: <KEYBOARD_IRQ>, <KEYBOARD_DEFINITIONS>
KEYBOARD_GET = $F6E2

KEYBOARD_GET_LOOKUP = $F6FE

KEYBOARD_GET_CODE = $F705

KEYBOARD_GET_LOWER = $F71E

KEYBOARD_GET_UPPER = $F729

KEYBOARD_GET_CONTROL = $F734

KEYBOARD_GET_EOF = $F73F

KEYBOARD_GET_ERROR = $F745

KEYBOARD_GET_RETURN = $F749

KEYBOARD_GET_CAPS = $F74D

KEYBOARD_GET_INVERSE = $F768

KEYBOARD_GET_STORE = $F773

KEYBOARD_GET_DONE = $F776

;; ESC ($1B): shows the next character, rather than obeying it.
;; Out: ESCFLG = $80
;; Uses: A
;; Keeps: X, Y
EDIT_ESCAPE = $F779

;; Cursor up ($1C): moves the cursor up a row, from the top row to the bottom one.
;;
;; The column stays. The cursor's logical line is found again, and BUFSTR pointed at its start.
;; Out: ROWCRS, LOGCOL, BUFSTR
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_SET_BUFSTR>
EDIT_CURSOR_UP = $F77F

EDIT_CURSOR_UP_ROW = $F787

EDIT_CURSOR_UP_DONE = $F789

;; Cursor down ($1D): moves the cursor down a row, from the bottom row to the top one.
;;
;; The column stays. The cursor's logical line is found again, and BUFSTR pointed at its start.
;; Out: ROWCRS, LOGCOL, BUFSTR
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_SET_BUFSTR>
EDIT_CURSOR_DOWN = $F78C

;; Cursor left ($1E): moves the cursor left a column, from the left margin to the right margin of the same row.
;; Out: COLCRS, LOGCOL
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_FIND_LOGCOL>
EDIT_CURSOR_LEFT = $F799

EDIT_CURSOR_LEFT_WRAP = $F7A3

EDIT_CURSOR_LEFT_COLUMN = $F7A5

EDIT_CURSOR_LEFT_DONE = $F7A7

;; Cursor right ($1F): moves the cursor right a column, from the right margin to the left margin of the same row.
;; Out: COLCRS, LOGCOL
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_FIND_LOGCOL>
EDIT_CURSOR_RIGHT = $F7AA

;; Clear screen ($7D): clears the screen, makes every row a logical line of its own, and homes the cursor.
;;
;; The screen's open uses it too. It clears whole pages from SAVMSC until the page reaches RAMTOP, so it also
;; clears as many bytes past RAMTOP's page as SAVMSC is past a page boundary ($40 in mode 0).
;; Out: A = 0, the cursor at the top left (see <HOME_CURSOR>)
;; Uses: X, Y, ADRESS
EDIT_CLEAR_SCREEN = $F7B9

EDIT_CLEAR_SCREEN_LOOP = $F7BF

EDIT_CLEAR_SCREEN_MAP = $F7CE

;; Puts the cursor in the top row at the left margin, or at column 0 in a graphics mode, as the start of a logical
;; line.
;;
;; The screen handler uses it when the cursor is out of range.
;; Out: A = 0, ROWCRS = 0, COLCRS, LOGCOL and BUFSTR+1 = the column, BUFSTR = 0
;; Uses: X
;; See: <SCREEN_LEFT_COLUMN>
HOME_CURSOR = $F7D6

;; Backspace ($7E): moves the cursor left and blanks the character there, going back to the end of the row above
;; from the start of a row.
;;
;; At the start of a logical line it does nothing. At the start of a later row of the logical line, that row is
;; deleted first when it's blank (<SCREEN_DROP_BLANK_LINE>).
;; Out: ROWCRS, COLCRS, LOGCOL, ATACHR = a space
;; Uses: A, X, Y
EDIT_BACKSPACE = $F7E6

EDIT_BACKSPACE_LEFT = $F7F5

EDIT_BACKSPACE_BLANK = $F805

EDIT_BACKSPACE_DONE = $F80D

;; Tab ($7F): moves the cursor right to the next tab stop in its logical line, or to the start of the next logical
;; line.
;; Out: ROWCRS, COLCRS, LOGCOL
;; Uses: A, X, Y
;; See: <TABMAP>
EDIT_TAB = $F810

EDIT_TAB_TEST = $F823

EDIT_TAB_DONE = $F82A

;; Set tab ($9F): makes the cursor's column in its logical line a tab stop.
;; Uses: A, X, BITMSK
;; See: <TABMAP>
EDIT_SET_TAB = $F82D

;; Clear tab ($9E): stops the cursor's column in its logical line being a tab stop.
;; Uses: A, X, BITMSK
;; See: <TABMAP>
EDIT_CLEAR_TAB = $F832

;; Insert character ($FF): moves the characters from the cursor to the end of its logical line right one place, and
;; blanks the cursor's place.
;;
;; A character moved past the end of a row moves to the next; when that row starts another logical line and the
;; character isn't a blank, a row is inserted for it (<SCREEN_ADVANCE_KEEP>), so the logical line grows. A blank
;; carried there is dropped. The last character of a full logical line is lost. The cursor stays where it was, less
;; any rows the screen scrolled up to make room (counted in SCRFLG).
;; Uses: A, X, Y, INSDAT, SCRFLG, TMPROW, TMPCOL
EDIT_INSERT_CHARACTER = $F837

EDIT_INSERT_CHARACTER_LOOP = $F844

EDIT_INSERT_CHARACTER_END = $F85E

EDIT_INSERT_CHARACTER_SCROLLED = $F861

EDIT_INSERT_CHARACTER_DONE = $F86A

;; Delete character ($FE): removes the character at the cursor, moving the rest of its logical line left one place.
;;
;; The place at the end of the logical line is blanked, and its last row is deleted when that leaves it blank
;; (<SCREEN_DROP_BLANK_LINE>), so the logical line shrinks. The cursor stays.
;; Uses: A, X, Y, ADRESS, SAVADR, INSDAT, TMPROW, TMPCOL
EDIT_DELETE_CHARACTER = $F86D

EDIT_DELETE_CHARACTER_LOOP = $F870

EDIT_DELETE_CHARACTER_END = $F896

;; Insert line ($9D): moves the cursor's row and those below it down a row, and blanks the cursor's row as the start
;; of a new logical line.
;; Out: COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, SAVADR, TOADR, LINBUF
;; See: <INSERT_ROW>
EDIT_INSERT_LINE = $F8A4

;; Inserts a blank row at the cursor's row, moving it and the rows below it down; the bottom row is lost.
;;
;; The rows move whole, 40 bytes at a time, from the left margin of each row through the next row's margin, so a
;; row's bytes left of the margin move with the row above. The blank row is the 40 bytes from the left margin. The
;; rows move as far as row 23, whatever BOTSCR says.
;;
;; The screen handler uses it with carry clear when a logical line grows into the row below.
;; In: carry = set for the new row to start a logical line, clear for it to continue the one above
;; Out: COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, SAVADR, TOADR, LINBUF
;; See: <SCREEN_INSERT_LOGMAP>, <SCREEN_PUSH_LINE>, <SCREEN_CLEAR_LINE>
INSERT_ROW = $F8A5

INSERT_ROW_LOOP = $F8C6

INSERT_ROW_BLANK = $F8CE

;; Delete line ($9C): deletes the cursor's logical line, moving the screen below it up, and puts the cursor at its
;; start.
;; Out: ROWCRS, COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, BITMSK, HOLD1
;; See: <DELETE_ROWS>
EDIT_DELETE_LINE = $F8D4

;; Deletes the cursor's row, and the rows after it up to the next logical line, moving the screen below up a row
;; each time.
;;
;; Each new bottom row is blank and starts a logical line. The screen handler uses it to delete a blank row that
;; continues a logical line.
;; Out: COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, BITMSK, HOLD1
;; See: <SCREEN_SCROLL_FROM>
DELETE_ROWS = $F8DB

DELETE_ROWS_MAP = $F8DD

;; Bell ($FD): sounds the console speaker, as 33 key clicks.
;;
;; The editor also rings it when the cursor reaches column $71 of a logical line, seven from its end.
;; Uses: X, Y
;; See: <SCREEN_CLICK>
EDIT_BELL = $F90A

EDIT_BELL_LOOP = $F90C

;; Reserves two bytes below ADRESS, for the address of the display list's closing JVB, which is written later.
;; Out: ADRESS = two bytes lower
;; Uses: A, SUBTMP
;; Keeps: X, Y
;; Errors: DSTAT = SCRMEM when the room reaches APPMHI
;; See: <SCREEN_RESERVE>
SCREEN_RESERVE_2 = $F913

;; Puts a byte of the display list, which is built downward from its end, and moves ADRESS down past it.
;;
;; Once DSTAT holds an error, it does nothing.
;; In: A = the byte, ADRESS = where it goes
;; Out: ADRESS = one byte lower
;; Uses: A, Y, SUBTMP
;; Keeps: X
;; Errors: DSTAT = SCRMEM when the room reaches APPMHI
;; See: <SCREEN_RESERVE>
SCREEN_PUT_BYTE = $F917

;; Reserves a byte below ADRESS.
;; Out: ADRESS = one byte lower
;; Uses: A, SUBTMP
;; Keeps: X, Y
;; Errors: DSTAT = SCRMEM when the room reaches APPMHI
;; See: <SCREEN_RESERVE>
SCREEN_RESERVE_1 = $F91F

;; Moves ADRESS down by A bytes, reserving them for the screen or its display list, and checks that it stays above
;; APPMHI, the top of the application's memory.
;;
;; The screen's open reserves memory downward from RAMTOP with it. Once DSTAT holds an error, it does nothing.
;; In: A = the number of bytes, ADRESS = the lowest byte reserved so far
;; Out: ADRESS = A bytes lower
;; Uses: A, SUBTMP
;; Keeps: X, Y
;; Errors: DSTAT = SCRMEM when ADRESS is at or below APPMHI
SCREEN_RESERVE = $F921

SCREEN_RESERVE_CHECK = $F934

SCREEN_RESERVE_FULL = $F942

SCREEN_RESERVE_DONE = $F946

;; Finds the screen address of the cursor's byte, and the mask of its pixel or character in that byte.
;;
;; The address is SAVMSC plus ROWCRS times the line's length, which is 10 shifted left by <MODE_LINE_SHIFTS>, plus
;; COLCRS shifted right by <MODE_PIXEL_SHIFTS>. The bits shifted out are the pixel's place in the byte, which picks
;; its mask in <PIXEL_MASKS>.
;; In: ROWCRS, COLCRS = the cursor, DINDEX = the display mode
;; Out:
;;   ADRESS = the byte's address
;;   OLDADR = the same
;;   Y      = 0
;;   DMASK  = the pixel's mask in the byte
;;   SHFAMT = the same mask, which callers shift right until its low bit leaves, to count the pixel's shift
;; Uses: A, X, TOADR, HOLD1, HOLD2, TMPLBT
;; Keeps: ROWCRS, COLCRS
SCREEN_LOCATE = $F947

SCREEN_LOCATE_ROWS = $F97E

SCREEN_LOCATE_COLUMN = $F988

SCREEN_LOCATE_SHIFT = $F98F

SCREEN_LOCATE_ADD = $F99C

SCREEN_LOCATE_MASK = $F9A6

SCREEN_LOCATE_MASK_SHIFT = $F9A7

;; Moves the cursor on one column without changing the screen, wrapping to the next line at the right margin.
;;
;; INSDAT = 0 says the cursor is only moving: it neither scrolls nor extends a logical line.
;; Out: INSDAT = 0, LOGCOL = the cursor's column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS
;; See: <SCREEN_ADVANCE_KEEP>
SCREEN_ADVANCE = $F9D4

;; Moves the cursor on one column after writing a character, wrapping to the next line at the right margin.
;;
;; INSDAT = EOL says a character was written: at the bottom the screen scrolls, and a full logical line ends.
;; Out: INSDAT = EOL, LOGCOL = the cursor's column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, SAVADR, TOADR, SCRFLG, BUFSTR
;; See: <SCREEN_ADVANCE_KEEP>
SCREEN_ADVANCE_WRITE = $F9D8

SCREEN_ADVANCE_1 = $F9DA

;; Moves the cursor on one column, wrapping to the next line at the right margin (GRAPHICS 0) or the screen's edge.
;;
;; A wrap in GRAPHICS 0 depends on INSDAT, which is zero when the cursor is only moving. A wrap off the third line of
;; a logical line, which can't grow further, starts a new logical line, and ends the line with an EOL when INSDAT is
;; nonzero. A wrap into a line that starts the next logical line inserts a blank line, to extend this logical line,
;; when INSDAT is nonzero. Wrapping off the bottom scrolls when INSDAT is nonzero (see <SCREEN_NEW_LINE>).
;;
;; In GRAPHICS 9-11 the cursor never wraps: their columns pass the test for GRAPHICS 8's two-byte columns, and go on
;; counting from 80, past the edge.
;; In: INSDAT = 0 to move only, or the character being written
;; Out: LOGCOL = the cursor's column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, SAVADR, TOADR, SCRFLG, BUFSTR
;; See: <MODE_COLUMNS>
SCREEN_ADVANCE_KEEP = $F9DC

SCREEN_ADVANCE_CHECK = $F9E4

SCREEN_ADVANCE_DONE = $F9F7

SCREEN_ADVANCE_EDGE = $F9F8

SCREEN_ADVANCE_WRAP = $FA00

SCREEN_ADVANCE_NEXT = $FA14

SCREEN_ADVANCE_FIND = $FA29

;; Ends the line with an EOL: moves the cursor to the start of the next line, which starts a new logical line, and
;; scrolls if it was the last.
;;
;; The screen editor's routine for EOL in <CONTROL_CODES>.
;; Out: INSDAT = EOL, ROWCRS, COLCRS = the start of the next line, LOGCOL = its column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, SCRFLG, BUFSTR
;; See: <SCREEN_NEW_LINE>
SCREEN_NEW_LINE_EOL = $FA30

;; Moves the cursor to the start of the next line, scrolling a text screen when it goes past the bottom and INSDAT is
;; nonzero.
;;
;; The bottom is the 24th line, the 4th of a split screen's text window when it is swapped in, or the mode's last row
;; (where the cursor is left out of range). Scrolling repeats until the top line starts a logical line, so whole
;; logical lines leave the screen; each scroll counts in SCRFLG and moves BUFSTR, the row the editor's input starts
;; on, up a line. The first line scrolled in starts a logical line when INSDAT is EOL, and continues the last one
;; otherwise.
;; In: INSDAT = 0 to move only, EOL to end the line, or the character being written
;; Out: ROWCRS, COLCRS = the start of the next line, LOGCOL = its column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, SCRFLG, BUFSTR
SCREEN_NEW_LINE = $FA34

SCREEN_NEW_LINE_ROWS = $FA4A

SCREEN_NEW_LINE_BOTTOM = $FA4D

SCREEN_NEW_LINE_SCROLL = $FA61

SCREEN_NEW_LINE_DONE = $FA77

;; Subtracts ENDPT from DRAWTO's row or column accumulator.
;; In: X = 0 for ROWAC, 2 for COLAC
;; Uses: A
;; Keeps: X, Y
SCREEN_SUBTRACT_ENDPT = $FA7A

;; Checks the cursor before a screen editor operation, first reopening a full screen in GRAPHICS 0 when it is in
;; another mode.
;;
;; A split screen's text window is left as it is.
;; Out: DSTAT = SUCCES
;; Uses: A, X, Y, BRKKEY
;; Errors: as <SCREEN_CHECK_CURSOR>'s
;; See: <EDITOR_OPEN>
SCREEN_EDITOR_CHECK = $FA88

;; Checks that the cursor is on the screen and that BREAK hasn't been pressed, and if not returns to the handler's
;; caller with an error.
;;
;; It first limits RMARGN to 39. A cursor out of range is moved home (<HOME_CURSOR>). On an error it drops its caller's
;; return address, swaps a swapped-in text window back, and leaves through the handlers' return, <DISPLAY_RETURN>, with
;; the status in Y.
;; Out: DSTAT = SUCCES, BRKKEY = $80
;; Uses: A, X
;; Errors: DSTAT, Y = CRSROR when the cursor is out of range, BRKABT when BREAK was pressed; the return is to the
;;   caller's caller
SCREEN_CHECK_CURSOR = $FA96

SCREEN_CHECK_CURSOR_ROW = $FA9E

SCREEN_CHECK_CURSOR_NARROW = $FAB7

SCREEN_CHECK_CURSOR_COLUMN = $FABB

SCREEN_CHECK_CURSOR_IN = $FAC4

SCREEN_CHECK_CURSOR_OUT = $FAD1

SCREEN_CHECK_CURSOR_ERROR = $FAD6

SCREEN_CHECK_CURSOR_RETURN = $FAE1

;; Takes the cursor off the screen, putting back the character it covered.
;; In: OLDCHR = the character, OLDADR = its address
;; Out: Y = 0
;; Uses: A
;; Keeps: X
SCREEN_ERASE_CURSOR = $FAE4

;; Finds a bit of the map that TABMAP and LOGMAP make together: bits 0-119 are TABMAP's tab stops, one for each
;; column of a logical line, and bits 120-143 are LOGMAP's, one for each row that starts a logical line.
;;
;; Each byte's bit 7 comes first.
;; In: A = the bit's number
;; Out: A, X = the byte's offset from TABMAP, BITMSK = the bit's mask
;; Keeps: Y
;; See: <BIT_MASKS>
SCREEN_MAP_POSITION = $FAEB

;; Moves LOGMAP's bits up a row, for a scroll, with carry as the bottom row's.
;; In: carry = set when the bottom row starts a logical line
;; Keeps: A, X, Y
SCREEN_SCROLL_LOGMAP = $FAFA

;; Sets or clears a bit of the tab and logical line map, as carry says.
;; In: A = the bit's number, carry = set to set it, clear to clear it
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_WRITE = $FB04

;; Sets a bit of the tab and logical line map, such as a tab stop.
;; In: A = the bit's number
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_SET = $FB06

;; Clears a bit of the tab and logical line map, such as a tab stop.
;; In: A = the bit's number
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_CLEAR = $FB12

;; Tests whether the cursor's row starts a logical line.
;; Out: carry = set when it does
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_CURSOR_LINE_STARTS = $FB20

;; Tests whether a row starts a logical line.
;; In: A = the row
;; Out: carry = set when it does
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_ROW_STARTS = $FB22

;; Tests whether a row, plus carry, starts a logical line: with carry set, the row after A.
;; In: A = the row, carry = set for the next row
;; Out: carry = set when it starts a logical line
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_ROW_STARTS_PLUS = $FB23

;; Tests a bit of the tab and logical line map.
;; In: A = the bit's number
;; Out: carry = set when the bit is set
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_TEST = $FB25

SCREEN_MAP_TEST_DONE = $FB31

;; Converts the internal code in CHAR to ATASCII, in ATACHR; in the pixel modes, from GRAPHICS 3, the value is copied
;; as it is.
;; In: CHAR = the internal code or pixel value, DINDEX = the display mode
;; Out: A, ATACHR = the ATASCII character or pixel value
;; Uses: X, Y
;; See: <INTERNAL_TO_ATASCII>
SCREEN_TO_ATASCII = $FB32

SCREEN_TO_ATASCII_DONE = $FB4A

;; Moves a line down a line, as one step of inserting a line: the line at TOADR takes the one at SAVADR, and its own
;; goes to LINBUF to move down in the next step.
;;
;; Called again, it moves the line in LINBUF to the line after, and so on down the screen.
;; In: SAVADR = the line to move, TOADR = the line it replaces
;; Out: SAVADR = LINBUF, TOADR = the next line
;; Uses: A, Y, ADRESS, TMPCHR
;; Keeps: X
SCREEN_PUSH_LINE = $FB4E

SCREEN_PUSH_LINE_LOOP = $FB58

SCREEN_PUSH_LINE_DONE = $FB7A

;; Moves LOGMAP's bits from the cursor's row down a row, for an inserted line, with carry as the inserted row's.
;; In: ROWCRS = the inserted row, carry = set when it starts a logical line
;; Uses: A, X, Y, BITMSK
SCREEN_INSERT_LOGMAP = $FB7B

SCREEN_INSERT_LOGMAP_LOOP = $FB7E

SCREEN_INSERT_LOGMAP_ROW = $FB92

;; Clears the cursor's line, 40 bytes from its left margin.
;;
;; From a margin above 0, the 40 bytes run into the next line's margin.
;; Out: COLCRS = LMARGN, ADRESS = the line's address at the margin, Y = $FF
;; Uses: A, X, OLDADR, DMASK, SHFAMT, TOADR, HOLD1, HOLD2, TMPLBT
;; See: <SCREEN_LOCATE>
SCREEN_CLEAR_LINE = $FB9B

SCREEN_CLEAR_LINE_LOOP = $FBA6

;; Scrolls the screen up a line, with carry saying whether the new bottom line starts a logical line.
;;
;; Every byte from SAVMSC up to RAMTOP takes the byte a line after it; the last line's are cleared.
;; In: carry = set when the bottom line starts a logical line
;; Out: LOGCOL = the cursor's column in its logical line, HOLD1 = the row its logical line starts on
;; Uses: A, X, Y, ADRESS, BITMSK
;; Entry: SCREEN_SCROLL_FROM = moves the lines up from ADRESS only, without LOGMAP
SCREEN_SCROLL = $FBAC

SCREEN_SCROLL_FROM = $FBB7

SCREEN_SCROLL_STORE = $FBCA

;; Works out LOGCOL, the cursor's column in its logical line, from the rows above it back to the row the logical
;; line starts on.
;; Out: LOGCOL = 40 for each row above the cursor's in the logical line, plus COLCRS; HOLD1 = the logical line's first
;;   row
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_FIND_LOGCOL = $FBDD

SCREEN_FIND_LOGCOL_LOOP = $FBE5

SCREEN_FIND_LOGCOL_ADD = $FBF8

;; Measures the logical line the editor returns after RETURN, from BUFSTR to its end without trailing blanks.
;;
;; It moves a copy of the cursor from BUFSTR until it enters the next logical line or reaches the bottom of the
;; screen, then back over blanks. The cursor itself is kept.
;; In: BUFSTR = the row and column the line starts on
;; Out: BUFCNT = the number of characters to return, plus 1
;; Uses: A, X, Y, INSDAT, HOLD1, HOLD3, BITMSK, TMPROW, TMPCOL, ADRESS, OLDADR, DMASK, SHFAMT, CHAR
;; Keeps: ROWCRS, COLCRS, LOGCOL
SCREEN_MEASURE_LINE = $FC00

SCREEN_MEASURE_LINE_LOOP = $FC12

SCREEN_MEASURE_LINE_BOTTOM = $FC1A

SCREEN_MEASURE_LINE_STEP = $FC29

SCREEN_MEASURE_LINE_TRIM = $FC39

SCREEN_MEASURE_LINE_NEXT = $FC51

SCREEN_MEASURE_LINE_DONE = $FC55

;; Makes the start of the cursor's logical line the start of the editor's input, in BUFSTR, after the cursor moves up
;; or down.
;; Out: BUFSTR = the logical line's first row, BUFSTR+1 = LMARGN, LOGCOL = the cursor's column in its logical line
;; Uses: A, X, HOLD1, BITMSK
;; Keeps: Y
SCREEN_SET_BUFSTR = $FC5C

;; Deletes the last line of the logical line before the cursor's when it has become blank, after a character was
;; deleted.
;;
;; When the cursor is at the start of a logical line, it moves up to the line before, then joins
;; <SCREEN_DROP_BLANK_LINE>.
;; Uses: A, X, Y, ROWCRS, ADRESS, OLDADR, DMASK, SHFAMT, TOADR, HOLD1, HOLD2, TMPLBT
;; See: <SCREEN_DROP_BLANK_LINE>
SCREEN_DROP_LAST_LINE = $FC68

SCREEN_DROP_LAST_LINE_1 = $FC70

;; Deletes the cursor's line when it is blank, unless it is the first line of its logical line.
;;
;; It checks RMARGN - LMARGN + 1 bytes from the cursor, which is at the left margin when the editor calls it. The
;; deletion is the editor's delete line, from <DELETE_ROWS>, which shortens the logical line.
;; Uses: A, X, Y, ADRESS, OLDADR, DMASK, SHFAMT, TOADR, HOLD1, HOLD2, TMPLBT
SCREEN_DROP_BLANK_LINE = $FC73

SCREEN_DROP_BLANK_LINE_LOOP = $FC82

SCREEN_DROP_BLANK_LINE_DONE = $FC8C

;; Looks ATACHR up in the screen editor's control codes.
;; In: ATACHR = the character
;; Out: zero = set when it is a control code, X = its entry's offset in CONTROL_CODES
;; Uses: A
;; Keeps: Y
;; See: <CONTROL_CODES>
SCREEN_FIND_CONTROL_CODE = $FC8D

SCREEN_FIND_CONTROL_CODE_LOOP = $FC8F

SCREEN_FIND_CONTROL_CODE_DONE = $FC9C

;; Saves the cursor's row and column in TMPROW and TMPCOL.
;; Out: X = $FF
;; Uses: A
;; Keeps: Y
;; See: <SCREEN_RESTORE_CURSOR>
SCREEN_SAVE_CURSOR = $FC9D

SCREEN_SAVE_CURSOR_LOOP = $FC9F

;; Puts back the cursor's row and column from TMPROW and TMPCOL.
;; Out: X = $FF
;; Uses: A
;; Keeps: Y
;; See: <SCREEN_SAVE_CURSOR>
SCREEN_RESTORE_CURSOR = $FCA8

SCREEN_RESTORE_CURSOR_LOOP = $FCAA

;; Swaps the split screen's text window in or out, then returns as the handlers do.
;; Out: Y = DSTAT, the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X
;; See: <SCREEN_SWAP_WINDOW>, <DISPLAY_RETURN>
SCREEN_SWAP_RETURN = $FCB3

;; Swaps the split screen's text window's cursor and screen variables (TXTROW to TXTOLD) with the main ones
;; (ROWCRS to OLDADR), and turns SWPFLG over; on a full screen it does nothing.
;;
;; The editor works on the text window by swapping its variables in, and swaps them out again before it returns.
;; Uses: A, X, SWPFLG
;; Keeps: Y
SCREEN_SWAP_WINDOW = $FCB9

SCREEN_SWAP_WINDOW_LOOP = $FCC2

SCREEN_SWAP_WINDOW_DONE = $FCD7

;; Clicks the speaker in CONSOL, for a key and, 33 times over, the bell.
;;
;; Over 128 scan lines X counts down and is written to CONSOL, whose bit 3, the speaker, turns over every 8.
;; Out: X = $FF
;; Keeps: A, Y
SCREEN_CLICK = $FCD8

SCREEN_CLICK_LOOP = $FCDA

;; Moves the cursor to the left margin, or to column 0 in a graphics mode; COLCRS+1 is unchanged.
;; Out: A, COLCRS = the column
;; Uses: X
;; Keeps: Y
SCREEN_LEFT_COLUMN = $FCE4

SCREEN_LEFT_COLUMN_MARGIN = $FCEE

SCREEN_LEFT_COLUMN_SET = $FCF0

;; Points ADRESS at the screen's top left corner, SAVMSC.
;; Out: A = SAVMSC's high byte, ADRESS = SAVMSC
;; Keeps: X, Y
SCREEN_TOP_ADDRESS = $FCF3

;; The display handler's SPECIAL entry: runs DRAWTO (CDRAW) or FILL (CFILL), and refuses any other command.
;; In: ICCOMZ = the command
;; Out: Y = the status: NVALID for another command, otherwise as <DRAW_LINE>'s
;; Uses: A, X
;; See: <DRAW_LINE>
SCREEN_SPECIAL = $FCFC

SCREEN_SPECIAL_FILL = $FD0B

;; Draws a line in ATACHR's colour from the last point drawn (OLDROW, OLDCOL) to the cursor, optionally filling.
;;
;; The longer of the row and column changes is ENDPT, the number of points drawn after the first; the first isn't
;; drawn again. For each point, DELTAR is added to ROWAC and DELTAC to COLAC, and an accumulator that reaches ENDPT
;; steps its axis by ROWINC or COLINC and drops by ENDPT. The longer axis so steps every time; the shorter one's
;; accumulator starts at half of ENDPT, so its steps fall midway.
;;
;; When filling, each point is followed by a run to the right in FILDAT's colour, up to the first point that isn't
;; colour 0, wrapping from the right edge to the left edge of the same row. In GRAPHICS 9-11 the cursor doesn't wrap,
;; so a run that reaches the right edge ends the FILL with CRSROR.
;;
;; It ends with the cursor at the line's end. The next DRAWTO starts from OLDROW and OLDCOL, the last point drawn,
;; which after a FILL can be the end of the last run rather than the line's end. A point out of range for the mode
;; ends it with CRSROR, and BREAK with BRKABT (<SCREEN_CHECK_CURSOR>).
;; In: X = 1 to fill, 0 not to, ATACHR = the line's colour, FILDAT = the fill's colour
;; Out: Y = the status, A = ATACHR
;; Uses: X, FILFLG, NEWROW, NEWCOL, ROWAC, COLAC, ENDPT, DELTAR, DELTAC, ROWINC, COLINC, COUNTR, OLDROW, OLDCOL,
;;   HOLD4, TMPROW, TMPCOL
DRAW_LINE = $FD0C

DRAW_LINE_COLUMNS = $FD37

DRAW_LINE_START = $FD5C

DRAW_LINE_CLEAR = $FD62

DRAW_LINE_LONGER = $FD83

DRAW_LINE_LOOP = $FD90

DRAW_LINE_ROW = $FD99

DRAW_LINE_ROW_TEST = $FDA4

DRAW_LINE_ROW_STEP = $FDB2

DRAW_LINE_COLUMN = $FDBE

DRAW_LINE_COLUMN_STEP = $FDD7

DRAW_LINE_RIGHT = $FDEB

DRAW_LINE_COLUMN_DONE = $FDF1

DRAW_LINE_PLOT = $FDF6

DRAW_LINE_FILL = $FE0A

DRAW_LINE_FILL_DONE = $FE27

DRAW_LINE_COUNT = $FE30

DRAW_LINE_DONE = $FE42

;; The screen memory each display mode takes, in 40-byte units, which the screen's open reserves below RAMTOP.
;;
;; GRAPHICS 0 takes its 24 lines. Each other mode takes its rows of pixels and 160 bytes more for a split screen's
;; text window, whether or not it is split; GRAPHICS 8-11 also reserve 16 bytes more, so that the 4K boundary the
;; screen crosses falls between two lines.
;; See: <MODE_LINE_SHIFTS>, <MODE_ROWS>
MODE_MEMORY_SIZES = $FE45

;; The number of mode lines in each display mode's display list after the first one, which loads the screen's
;; address, for a full screen and then (from offset MODE_COUNT) for a split screen.
;;
;; GRAPHICS 8-11 load the address again at the 4K boundary, after 93 more lines; their counts are the lines after
;; that. A split screen's four text lines follow these.
;; See: <MODE_ANTIC_CODES>
MODE_LINE_COUNTS = $FE51

;; ANTIC's mode for each display mode, the instruction its display list repeats; 0 for none.
;;
;; GRAPHICS 9-11 are ANTIC's mode $F, with GTIA's modes selected in PRIOR (GPRIOR).
MODE_ANTIC_CODES = $FE69

;; Nonzero for the display modes whose display list ends at the top of a fresh page, below the screen's, so that
;; the longer list doesn't cross a 1K boundary, which ANTIC can't follow.
MODE_LIST_PAGES = $FE75

;; How far to shift 10 left for each display mode's bytes per line: 40 for 2, 20 for 1 and 10 for 0.
;; See: <SCREEN_LOCATE>
MODE_LINE_SHIFTS = $FE81

;; The number of columns in each display mode, the low byte for GRAPHICS 8's 320.
;; See: <SCREEN_CHECK_CURSOR>, <SCREEN_ADVANCE>
MODE_COLUMNS = $FE8D

;; The number of rows in each display mode, for a full screen.
;; See: <SCREEN_CHECK_CURSOR>, <SCREEN_NEW_LINE>
MODE_ROWS = $FE99

;; How far to shift a column right for its byte in the line in each display mode: 0 for one character or pixel a
;; byte, 1 for two pixels, 2 for four and 3 for eight.
;; See: <SCREEN_LOCATE>, <PIXEL_MASKS>
MODE_PIXEL_SHIFTS = $FEA5

;; The masks of a pixel in its byte, indexed by 2 to the power of the mode's pixel shift, plus the pixel's place in
;; the byte from the left.
;;
;; The first entry is unused; then one pixel a byte, two, four and eight. The eight one-bit masks are also
;; <BIT_MASKS>.
;; See: <SCREEN_LOCATE>, <MODE_PIXEL_SHIFTS>
PIXEL_MASKS = $FEB1

;; The masks of each bit of a byte, from bit 7 down to bit 0: the last eight <PIXEL_MASKS>, for eight pixels a
;; byte, and the masks of TABMAP's and LOGMAP's bits.
;; See: <SCREEN_MAP_POSITION>
BIT_MASKS = $FEB9

;; The colours the screen's open puts in COLOR0-COLOR4: orange, light green, dark blue, red and black.
DEFAULT_COLOURS = $FEC1

;; The control codes the screen editor obeys, unless ESC came before or DSPFLG is set, each a `CONTROL_CODE`.
;;
;; <SCREEN_FIND_CONTROL_CODE> searches it; the editor jumps to the routine with the character in ATACHR.
;; See: <SCREEN_FIND_CONTROL_CODE>
CONTROL_CODES = $FEC6

;; What to OR into an ATASCII character, with its bits 5 and 6 cleared, for its internal code, indexed by those two
;; bits: $00-$1F become $40-$5F, $20-$3F become $00-$1F, $40-$5F become $20-$3F, and $60-$7F stay.
;; See: <INTERNAL_TO_ATASCII>
ATASCII_TO_INTERNAL = $FEF6

;; What to OR into an internal code, with its bits 5 and 6 cleared, for its ATASCII character, indexed by those two
;; bits: the reverse of <ATASCII_TO_INTERNAL>.
;; See: <SCREEN_TO_ATASCII>
INTERNAL_TO_ATASCII = $FEFA

;; The keyboard's definition: the ATASCII character for each key code, 64 alone, then 64 with SHIFT, then 64 with
;; CTRL. The keyboard handler takes CTRL+SHIFT combinations as none.
;;
;; The key code's bits 0-5 are the key, bit 6 SHIFT and bit 7 CTRL. The keys, eight codes to a row, with (none)
;; for the codes no key gives:
;;
;; > $00: L J ; (none) (none) K + *
;; > $08: O (none) P U RETURN I - =
;; > $10: V (none) C (none) (none) B X Z
;; > $18: 4 (none) 3 6 ESC 5 2 1
;; > $20: , SPACE . N (none) M / ATARI
;; > $28: R (none) E Y TAB T W Q
;; > $30: 9 (none) 0 7 BACK-S 8 < >
;; > $38: F H D (none) CAPS/LOWR G S A
;;
;; The codes $80-$85 are the keyboard handler's own, <KEYDEF_NONE> to <KEYDEF_END_OF_FILE>. CTRL+1 never gets here:
;; the keyboard interrupt toggles SSFLAG for it.
KEYBOARD_DEFINITIONS = $FEFE

;; The keyboard interrupt's handler: puts the new key's code in CH for <KEYBOARD_GET>, or toggles SSFLAG for CTRL+1.
;;
;; The same key again before the vertical blank has counted KEYDEL down is a bounce, and ignored. A key other than
;; CTRL+1 ends attract mode. Every key, a bounce included, restarts the auto-repeat delay, which the vertical blank
;; counts. It ends with PLA and RTI, the IRQ handler having pushed A before jumping through VKEYBD.
;; Uses: CH, CH1, KEYDEL, ATRACT, SSFLAG, SRTIMR
;; Keeps: X, Y
;; See: <VKEYBD>, <IRQ_ENTRY>
KEYBOARD_IRQ = $FFBE

KEYBOARD_IRQ_NEW = $FFCB

KEYBOARD_IRQ_STORE = $FFDC

KEYBOARD_IRQ_REPEAT = $FFEB

;; The checksum of the chip at $F000-$FFFF.
;;
;; In rev. A and the PAL OS it is the 16-bit sum of the chip's other bytes, as the pad bytes at $E40F and $E41F hold
;; the $E000-$EFFF chip's (<CHECKSUM_E000>). Rev. B's, $E6F3, is no sum of the chip's bytes; it equals the IRQ vector.
CHECKSUM = $FFF8

;; The 6502's vectors: NMI, reset and IRQ.
;;
;; Rev. A's and PAL's reset vector points at COLDSV, rev. B's straight at <COLD_START>.
;; See: <NMI_HANDLER>, <COLD_START>, <IRQ_ENTRY>
CPU_VECTORS = $FFFA

