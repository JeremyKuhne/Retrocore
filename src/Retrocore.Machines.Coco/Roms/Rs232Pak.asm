; retrocore: style=strict ignore=unlinked-name:EXEC|LLIST|Menu -- keys, BASIC's commands and the menu's words
;; TRS-80 COLOR COMPUTER DELUXE RS-232 PROGRAM PAK ($C000-$CFFF), VERSION 1.00.00
;;
;; The Deluxe RS-232 Program Pak (26-2226, 1983) is a 6551 ACIA at <AciaData> and this 4K ROM, a terminal program
;; for information services. Its manual has BASIC start it with EXEC &HC000, which reaches <Start>; it does not start
;; itself, since the pak's CART line is the ACIA's interrupt rather than the Q clock (docs/Coco.md, "Serial ports").
;;
;; <Initialize> takes a work area of <WORK_SIZE> bytes just below BASIC's strings in use, below it a receive buffer
;; of at least 512 bytes from the string space, and keeps where Y points into the work area in <WorkPointer>. Y
;; points into it everywhere, and its fields are in <Work>. The ACIA's interrupt drives CART, which PIA 1 turns into
;; an FIRQ, and the program points both FIRQ and SWI at <InterruptHandler>, which puts each character received into
;; the buffer; SWI lets the program take a character itself while it waits for keys and to send.
;;
;; The Protocol Menu (<Menu>) sets the baud rate, duplex, word length, parity, stop bits, line feeds, case and
;; modem, and chooses a communications mode: the terminal (<Terminal>), a page stored to forward, a BASIC program
;; sent with LLIST or received as typing, machine code sent or received, or BASIC. BREAK comes back to it. The
;; terminal shows what arrives on a text page with its own cursor, takes a host's escape codes (<Escape>), its
;; packets (<ReceivePacket>) and its enquiry, keeps eight pages to review, and can print what arrives on a serial
;; printer through the serial I/O port. Leaving it resets the machine, so BASIC starts warm with its program kept.
;;
;; The names are our own: no listing of the program was published. Its manual (docs/Bibliography.md, RS232PAK83)
;; gives the menu's keys and modes.
;;
;; Maintained by hand. CocoRomSourceTests check that it assembles byte-identically to the pak's ROM.

.cpu M6809
.include <ascii.inc>

.include "ColorBasicEquates.asm"
.include "ColorBasicEntries.asm"
.include "Rs232PakEquates.asm"

.org $C000

;; Starts the terminal: EXEC &HC000, as the manual says, or EXEC 49152.
.proc Start
    .assert * = $C000, "The pak's entry is the start of its ROM."
    lbra Initialize
.endproc

;; Puts a character the ACIA has received into the receive buffer: the FIRQ the ACIA's interrupt raises through CART
;; and PIA 1's CB1, and SWI, which the program uses to take a character while it waits for something else.
;;
;; While <TerminalActive> is not <TERMINAL_ACTIVE>, it only reads the ACIA's data and status to let the interrupt go.
;; A character that came with an overrun is dropped. Reading PIA 1's port B clears CB1's flag.
;; Keeps: A, B, X, Y, U
.proc InterruptHandler
    pshs a,b
    lda TerminalActive
    cmpa #TERMINAL_ACTIVE
    beq Active
    ldd AciaData                    ; the data, then the status: both let the interrupt go
    bra Done

    Active:
    ldb AciaStatus
    lda AciaData
    bitb #STATUS_OVERRUN
    bne Done
    bitb #STATUS_RECEIVE_FULL
    beq Done
    lbsr BufferReceived

    Done:
    lda PIA1+2                      ; clears CB1's flag
    puls a,b
    rti
.endproc

.include "Rs232PakTables.asm"
.include "Rs232PakScreen.asm"
.include "Rs232PakTransfer.asm"
.include "Rs232PakMenu.asm"
.include "Rs232PakBasic.asm"
.include "Rs232PakTerminal.asm"
