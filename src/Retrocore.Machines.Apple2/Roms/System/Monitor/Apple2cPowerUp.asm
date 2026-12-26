; retrocore: style=strict
;; The IIc Monitor's clearing of memory at power-up ($FCC9-$FD0B), where the older Monitors have their cassette
;; routines.

; The memory power-up spoils and the screen holes it sets.

;; The last page <Startup::ClearMemory> writes to; it goes down to page 2.
LAST_RAM_PAGE = $BF

;; The offset in each page of the higher of the two bytes <Startup::ClearMemory> writes in the last one, which moves
;; down by one a page.
FIRST_CLEAR_OFFSET = $B0

;; The bytes from $0478 up in auxiliary memory that <Startup::ClearMemory> copies.
PORT_DEFAULT_BYTES = $88

;; The index of the first byte, $04F8, of the eight whose match shows that they are still set.
PORT_CHECK_INDEX = $80

;; What is left of the cassette's header routine: the IIc has no cassette port.
.scope Cassette

;; Does nothing: the IIc has no cassette port.
;;
;; At $FCC9.
;; Also: HEADR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc WriteHeader
    .assert * = $FCC9, "Cassette::WriteHeader must stay at $FCC9."
    rts
.endproc

.endscope

; Startup: clearing memory, after the cassette's rts.
.scope Startup continued

;; Spoils any program in memory for a power-up, and sets the ports' settings in auxiliary memory if they are not set
;; yet.
;;
;; At $FCCA. It writes two blanks in each page from $BF down to 2, moving down one byte a page. The serial ports'
;; settings are in the screen holes of auxiliary memory at $0478-$047F, which a power-up by the Apple keys keeps: the
;; bytes at $04F8-$04FF, which are then what the bytes <PORT_CHECK_INDEX> after the settings in ROM happen to be, show
;; that they were set. When one differs, all from $04FF down to $0478 are copied, and with them the three lines of text
;; that share the memory between.
;; Out: X = 0, or <PORT_CHECK_INDEX> + 1 when they were set
;; Uses: A, Y, Address1/Address1High
;; Also: COLDSTART (IICREF84)
.proc ClearMemory
    ldy #FIRST_CLEAR_OFFSET
    stz Address1
    ldx #LAST_RAM_PAGE

    ;; Writes two blanks in page X.
    ;; Also: BLAST (IICREF84)
    NextPage:
    stx Address1High
    lda #' '
    sta (Address1),y
    dey
    sta (Address1),y
    dex
    cpx #1
    bne NextPage

    ; The screen holes of auxiliary memory. The carry is set while the bytes match.
    sta Store80On
    lda Page2On
    .if ROM_VERSION = $FF
    sec
    .endif
    ldx #PORT_DEFAULT_BYTES

    ;; Compares or copies byte X, from the last down.
    ;; Also: COM1 (IICREF84)
    NextByte:
    lda PortDefaults - 1,x
    bcc Store
    cmp TextPage1 + $78 - 1,x
    clc
    bne Store

    ; It matches: the carry stays set above the last byte to compare, and there the settings are still set.
    cpx #PORT_CHECK_INDEX + 2
    bcc Done

    ;; Stores it, whether or not it matched.
    ;; Also: COM2 (IICREF84)
    Store:
    sta TextPage1 + $78 - 1,x
    dex
    bne NextByte

    ;; Main memory's screen again.
    ;; Also: COM3 (IICREF84)
    Done:
    lda Page2Off
    sta Store80Off
    rts
.endproc
.if ROM_VERSION = $FF

;; The computer's name, which <Startup::ShowTitle> shows.
;; Also: APPLE2C (IICREF84)
TitleText:
    .byte "Apple //c"
.elseif ROM_VERSION = 5

;; Sets normal text, then resets the accelerator: the IIc Plus's <Startup::Reset> begins with it.
.proc ResetAccelerator
    jsr SetNormal

    ; Call 0, its reset.
    lda #0
    pha
    jsr CallAccelerator
    rts
.endproc
.elseif ROM_VERSION = 0

    ; Unused.
    .byte $F1, $FE, $FE, $FF, $FF, $FF, $FF, $FF, $FF, $FF
.elseif ROM_VERSION = 3

    ; Unused.
    .byte $F1, $FF, $FF, $FF, $FF, $FF, $BF, $FE, $FE, $FE
.else

    ; Unused.
    .byte $FF, $B2, $FE, $FF, $FF, $FF, $FF, $FF, $FF, $FF
.endif

.endscope
