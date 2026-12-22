;; THE VECTORS ($E400-$E4C0)
;;
;; The fixed addresses programs call the OS through: the vector tables of the five resident CIO handlers (E:, S:, K:, P:
;; and C:) at $E400-$E44F and the documented jump vectors at $E450-$E48E, with the parallel bus's generic handler's
;; table after them, except on the 1200XL. Those up to $E47F are the 400's and 800's; the XL added the rest. The
;; defaults of page two's vectors, which were here, are in Reset.asm.

; The layout of a handler's vector table: six routines' addresses, each less 1 because CIO calls them by pushing the
; address and returning to it, then a JMP to the handler's initialization and a pad byte.

HANDLER_OPEN = $00                  ;; the offset of a handler's OPEN routine's address, less 1, in its vector table
HANDLER_CLOSE = $02                 ;; the offset of its CLOSE routine's address, less 1
HANDLER_GET = $04                   ;; the offset of its GET BYTE routine's address, less 1
HANDLER_PUT = $06                   ;; the offset of its PUT BYTE routine's address, less 1
HANDLER_STATUS = $08                ;; the offset of its STATUS routine's address, less 1
HANDLER_SPECIAL = $0A               ;; the offset of its SPECIAL routine's address, less 1, for commands $0E up
HANDLER_INIT = $0C                  ;; the offset of the JMP to its initialization (the address itself, not less 1)
HANDLER_TABLE_SIZE = $10            ;; the size of a resident handler's vector table, with its pad byte

;; Emits the six routine addresses of a handler's vector table, each less 1 for CIO's push-and-return call.
;; Parameters: open = the OPEN routine, close = the CLOSE routine, get = the GET BYTE routine, put = the PUT BYTE
;;   routine, status = the STATUS routine, special = the SPECIAL routine
;; See: <HANDLER_OPEN>, <CIO_CALL_HANDLER>
.macro HANDLER_VECTORS open, close, get, put, status, special
    .word open-1, close-1, get-1, put-1, status-1, special-1
.endmacro

;; The screen editor's (E:) vector table, which HATABS lists for E:.
;;
;; Its GET BYTE reads a logical line from the keyboard, echoing it; its PUT BYTE writes through the display; and its
;; SPECIAL does nothing, so CIO returns FNCNOT for it. Its CLOSE turns fine scrolling off, but not in the 1200XL's
;; revision 10. The start-up code calls the initialization through EDITRV+HANDLER_INIT, as it does every handler's.
;; See: <HATABS>, <EDITOR_INIT>
EDITRV:
    HANDLER_VECTORS EDITOR_OPEN, EDITOR_CLOSE, EDITOR_GET, EDITOR_PUT, DISPLAY_RETURN, DISPLAY_IGNORE
    jmp EDITOR_INIT
    .byte $00                       ; pad

;; The display handler's (S:) vector table, which HATABS lists for S:.
;;
;; OPEN sets up a graphics mode from ICAX1 and ICAX2, GET BYTE and PUT BYTE read and plot at the cursor, and SPECIAL
;; runs DRAWTO ($11) and FILL ($12). It shares the screen editor's initialization and CLOSE.
;; See: <HATABS>, <SCREEN_SPECIAL>
SCRENV:
    HANDLER_VECTORS DISPLAY_OPEN, EDITOR_CLOSE, DISPLAY_GET, DISPLAY_PUT, DISPLAY_RETURN, SCREEN_SPECIAL
    jmp EDITOR_INIT
    .byte $00                       ; pad

;; The keyboard handler's (K:) vector table, which HATABS lists for K:.
;;
;; Only GET BYTE does anything: OPEN, CLOSE and STATUS share the screen editor's routine, which returns the display
;; handler's status, and PUT BYTE and SPECIAL return at once, so CIO reports FNCNOT for them.
;; See: <HATABS>, <KEYBOARD_GET>
KEYBDV:
    HANDLER_VECTORS DISPLAY_RETURN, DISPLAY_RETURN, KEYBOARD_GET, DISPLAY_IGNORE, DISPLAY_RETURN, DISPLAY_IGNORE
    jmp EDITOR_INIT
    .byte $00                       ; pad

;; The printer handler's (P:) vector table, which HATABS lists for P:.
;;
;; GET BYTE and SPECIAL return at once, so CIO reports FNCNOT for them.
;; See: <HATABS>, <PRINTER_INIT>
PRINTV:
    HANDLER_VECTORS PRINTER_OPEN, PRINTER_CLOSE, PRINTER_STATUS_DONE, PRINTER_PUT, PRINTER_STATUS, PRINTER_STATUS_DONE
    jmp PRINTER_INIT
    .byte $00                       ; pad

;; The cassette handler's (C:) vector table, which HATABS lists for C:.
;;
;; SPECIAL returns at once, so CIO reports FNCNOT for it.
;; See: <HATABS>, <CASSETTE_INIT>
CASETV:
    HANDLER_VECTORS CASSETTE_OPEN, CASSETTE_CLOSE, CASSETTE_GET, CASSETTE_PUT, CASSETTE_STATUS, CASSETTE_SPECIAL
    jmp CASSETTE_INIT
    .byte $00                       ; pad

    .assert EDITRV = $E400, "The screen editor's vectors are at $E400."
    .assert SCRENV = EDITRV + HANDLER_TABLE_SIZE, "The display handler's vectors are at $E410."
    .assert KEYBDV = SCRENV + HANDLER_TABLE_SIZE, "The keyboard handler's vectors are at $E420."
    .assert PRINTV = KEYBDV + HANDLER_TABLE_SIZE, "The printer handler's vectors are at $E430."
    .assert CASETV = PRINTV + HANDLER_TABLE_SIZE, "The cassette handler's vectors are at $E440."

;; Initializes the disk handler (an OS-internal vector).
;; See: <DISK_INIT>
DISKIV:
    jmp DISK_INIT

;; Reads or writes a disk sector, or gets a drive's status, as the device control block says.
;; See: <DISK_HANDLER>, <DDEVIC>
DSKINV:
    jmp DISK_HANDLER

;; CIO's entry: carries out the command in the IOCB that X selects.
;; See: <CIO_MAIN>
CIOV:
    jmp CIO_MAIN

;; SIO's entry: carries out the serial bus operation the device control block describes, or a parallel device's, except
;; on the 1200XL.
;; See: `PARALLEL_SIO_ENTRY`, <SIO_MAIN>, <DDEVIC>
SIOV:
.if OS_1200XL
    jmp SIO_MAIN
.else
    jmp PARALLEL_SIO_ENTRY
.endif

;; Sets a system timer, or the vertical blank vectors, so that no vertical blank sees half of the value.
;; See: <SET_VBLANK_VECTOR>
SETVBV:
    jmp SET_VBLANK_VECTOR

;; The vertical blank's first stage, which VVBLKI points to by default; a program's own VVBLKI routine jumps here when
;; it is done.
;; See: <SYSTEM_VBLANK>, <VVBLKI>
SYSVBV:
    jmp SYSTEM_VBLANK

;; The vertical blank's exit, which VVBLKD points to by default; a program's own VVBLKD routine jumps here when it is
;; done.
;; See: <EXIT_VBLANK>, <VVBLKD>
XITVBV:
    jmp EXIT_VBLANK

;; Initializes SIO (an OS-internal vector).
;; See: <SIO_INIT>
SIOINV:
    jmp SIO_INIT

;; Enables POKEY's serial output interrupts to send (an OS-internal vector).
;; See: <SIO_SEND_ENABLE>
SENDEV:
    jmp SIO_SEND_ENABLE

;; Turns on the vertical blank's NMI and notes whether a cartridge is in (an OS-internal vector).
;; See: <INIT_INTERRUPTS>
INTINV:
    jmp INIT_INTERRUPTS

;; Initializes CIO, marking every IOCB closed (an OS-internal vector).
;; See: <CIO_INIT>
CIOINV:
    jmp CIO_INIT

;; What the machine does with nothing to run: the self-test, or the 1200XL's logo, where the 400 and 800 had the
;; blackboard mode.
;; See: <POWER_UP_DISPLAY>, <DOSVEC>
BLKBDV:
    jmp POWER_UP_DISPLAY

;; The warm start, as SYSTEM RESET does.
;; See: <WARM_START>
WARMSV:
    jmp WARM_START

;; The cold start, as at power-up, which programs jump to to start the machine again.
;; See: <COLD_START>
COLDSV:
    jmp COLD_START

;; Reads a block from the cassette (an OS-internal vector).
;; See: <CASSETTE_READ_BLOCK>
RBLOKV:
    jmp CASSETTE_READ_BLOCK

;; Opens the cassette for reading (an OS-internal vector), as the cassette boot does.
;; See: <CASSETTE_OPEN_READ>
CSOPIV:
    jmp CASSETTE_OPEN_READ

;; Starts what the machine shows with nothing to run, the self-test, or on the 1200XL its logo. DOSVEC points at the
;; routine itself.
;; See: <POWER_UP_DISPLAY>
PUPDIV:
    jmp POWER_UP_DISPLAY

;; Starts the self-test, with its ROM already at $5000, as `SELF_TEST` or the 1200XL's `SHOW_LOGO` leaves it.
;; See: <SELF_TEST_START>
SLFTSV:
    jmp SELF_TEST_START

;; Adds a device's letter and its handler's table to HATABS.
;; See: <HANDLER_NAME_ENTER>
PENTV:
    jmp HANDLER_NAME_ENTER

;; Takes a loaded handler off the chain.
;; See: <HANDLER_REMOVE>
PHUNLV:
    jmp HANDLER_REMOVE

;; Puts a loaded handler on the chain, and starts it.
;; See: <HANDLER_ADD_AT>
PHINIV:
    jmp HANDLER_ADD_AT

.if OS_1200XL
.if OS_1200XL_FIRST = 0
    .res 3, $00                     ; unused
.include "HandlerAtOpen.asm"
.endif
.else
;; The parallel bus's generic CIO handler's vector table, for a device's initialization to list in HATABS.
;; See: <PARALLEL_HANDLER>
GPDVV:
    HANDLER_VECTORS PARALLEL_OPEN, PARALLEL_CLOSE, PARALLEL_GET, PARALLEL_PUT, PARALLEL_STATUS, PARALLEL_SPECIAL

;; The JMP of the generic handler's table, to the parallel bus's initialization, which the start-up calls here.
;; See: <PARALLEL_INIT>
PARALLEL_INIT_ENTRY:
    jmp PARALLEL_INIT
    .assert GPDVV = $E48F, "GPDVV is at $E48F."
.if VERSION = VERSION_800XE

.include "SelfTestTextPlaces.asm"
.endif
.endif

    .assert PUPDIV = $E480, "PUPDIV is at $E480."
    .assert SLFTSV = $E483, "SLFTSV is at $E483."
    .assert PENTV = $E486, "PENTV is at $E486."
    .assert PHUNLV = $E489, "PHUNLV is at $E489."
    .assert PHINIV = $E48C, "PHINIV is at $E48C."

    .res $E4C0 - *, $00             ; unused

; An RTS at $E4C0, which nothing in the ROM uses.
    rts
