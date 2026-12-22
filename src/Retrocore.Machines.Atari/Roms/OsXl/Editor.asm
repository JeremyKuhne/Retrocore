;; THE DISPLAY HANDLER AND THE SCREEN EDITOR ($EF6E-$F2F7)
;;
;; The display handler (S:) opens a display mode: it builds ANTIC's display list and allocates the screen memory below
;; RAMTOP, with a text window of four lines below the graphics when asked, and sets the colours and the tab stops.
;; Its get reads the character or pixel at the cursor, and its put writes one there. The screen editor (E:) is the
;; same handler in mode 0: its put obeys the control codes and shows the other characters, and its get echoes the
;; keys typed until RETURN and then returns the logical line from the screen, a character a call. The cursor
;; movement, the scrolling and the control codes' routines are in <EDIT_ESCAPE> and after; the mode tables
;; (<MODE_ANTIC_CODES>, <MODE_MEMORY_SIZES>, <MODE_LINE_COUNTS>, <MODE_LIST_PAGES>) are in Tables.asm.
;;
;; To the 400's and 800's the XL adds GRAPHICS 12 to 15, fine scrolling in mode 0, when FINE is set at the open, and the
;; function keys' cursor moves.

; The characters the handlers act on, and the key codes they share with the keyboard handler.

DISPLAY_INVERSE = $80               ;; a character's bit for inverse video, and the cursor's
KEY_NONE = $FF                      ;; CH with no key waiting
KEY_SHIFT = $40                     ;; a key code's SHIFT bit, and SHFLOK's value for upper case
KEY_CONTROL = $80                   ;; a key code's CTRL bit, and SHFLOK's value for control characters
KEYBOARD_IRQS = IRQ_BREAK | IRQ_KEY                 ;; IRQEN's BREAK key (bit 7) and keyboard (bit 6) interrupts

; The display modes, as the open's tables number them (GRAPHICS 0-15).

DISPLAY_MODE_BITS = $0F             ;; ICAX2's display mode bits; in ICAX1, the direction and forced read bits
DISPLAY_FIRST_HIRES = 8             ;; the first mode whose screen crosses a 4K boundary, needing a second LMS
DISPLAY_FIRST_GTIA = 9              ;; the first of GTIA's modes, which have no text window
DISPLAY_GTIA_HUES = 11              ;; GTIA's mode of 16 hues, which takes its luminance from COLOR4
DISPLAY_GTIA_LUMINANCE = $06        ;; the luminance mode 11 sets in COLOR4
DISPLAY_GTIA_BITS = $C0             ;; PRIOR's GTIA mode bits

; The screen's layout.

DISPLAY_LINE_BYTES = 40             ;; a text line's bytes, and the unit MODE_MEMORY_SIZES counts the screen memory in
DISPLAY_LINES = 24                  ;; the text lines of a full screen, BOTSCR's value
DISPLAY_WINDOW_LINES = 4            ;; the text lines of a split screen's window, BOTSCR's value
DISPLAY_BOUNDARY_PAD = 16           ;; unused bytes above the screen in modes 8-11 and 15, so a line starts at 4K
DISPLAY_UPPER_LINES = 93            ;; their lines between the first LMS line and the one at the 4K boundary
DISPLAY_WAIT_VCOUNT = $7A           ;; VCOUNT at scan line 244, below the screen, where the open waits
DISPLAY_TAB_STOPS = $01             ;; each TABMAP byte after an open: a stop at the last of its eight columns
DISPLAY_CHACTL = $02                ;; CHACTL's setting: characters with bit 7 shown in inverse video
DISPLAY_DMA_NORMAL = $02            ;; DMACTL's normal playfield width, 40 characters
DISPLAY_DMA_LIST = $20              ;; DMACTL's display list DMA
EDITOR_BELL_COLUMN = 113            ;; the column of the 120-column logical line where typing sounds the bell

; ANTIC's display list instructions, as the open builds them.

DL_BLANK_8 = $70                    ;; eight blank scan lines
DL_LMS = $40                        ;; load memory scan: the next two bytes are the line's address
DL_JVB = $41                        ;; jump and wait for the vertical blank: the next two bytes are the list's start
DL_TEXT = $02                       ;; ANTIC mode 2, 40 characters, the text window's lines
DL_HIRES = $0F                      ;; ANTIC mode 15, 320 dots, the lines of modes 8-11

DISPLAY_FIRST_XL = 12               ;; the first of the modes the XL added, 12-15
DISPLAY_GRAPHICS_15 = 15            ;; the added mode whose screen crosses a 4K boundary, as modes 8-11 do
DISPLAY_INTERNATIONAL = $CC         ;; the page of the international character set
DISPLAY_SUPER_OFFSET = SUPER_CONTROL_CODES - CONTROL_CODES ;; from the control codes to those of SUPERF
.if OS_1200XL_FIRST
DISPLAY_SPLIT_TEXT = $0247          ;; nonzero lets S:'s mode 0 have a text window, but nothing in the ROM sets it
.endif
DL_VSCROLL = $20                    ;; ANTIC's bit in a mode line that scrolls it by VSCROL
DL_DLI = $80                        ;; ANTIC's bit that raises a display list interrupt at the instruction's last line

;; Initializes the display, editor and keyboard handlers, at power-up and SYSTEM RESET: no key waiting, RAMTOP from
;; RAMSIZ, caps lock on, and the ROM's keyboard and function key definitions.
;;
;; All three handlers' tables have this as their initialization.
;; Out: CH = KEY_NONE, RAMTOP, SHFLOK = KEY_SHIFT, KEYDEF, FKDEF
;; Uses: A
;; Keeps: X, Y
;; See: <EDITRV>, <SCRENV>, <KEYBDV>
EDITOR_INIT:
    lda #KEY_NONE
    sta CH
    lda RAMSIZ
    sta RAMTOP
    lda #KEY_SHIFT
    sta SHFLOK
    lda #<KEYBOARD_DEFINITIONS
    sta KEYDEF
    lda #>KEYBOARD_DEFINITIONS
    sta KEYDEF+1
    lda #<FUNCTION_KEY_DEFINITIONS
    sta FKDEF
    lda #>FUNCTION_KEY_DEFINITIONS
    sta FKDEF+1
    rts

;; The display handler's (S:) open: sets up the display mode ICAX2 asks for, with a text window and a cleared screen
;; as ICAX1 asks.
;;
;; Mode 0 opens as the screen editor does (<EDITOR_OPEN>), full and cleared whatever ICAX1 says; but the 1200XL's
;; revision 10, which has no CHSALT or DERRF, does as ICAX1 says there too once a program sets `DISPLAY_SPLIT_TEXT`. The
;; open sets the character set, the colours and the tab stops, then allocates the screen memory down from RAMTOP and
;; builds the display list below it, backwards, ending at the top of a page in modes 7-11, 14 and 15 so that it doesn't
;; cross a 1K boundary. Modes 8-11 and 15 take a second LMS at the 4K boundary their screen crosses, and modes 9-11 set
;; GTIA's mode in GPRIOR. A split screen's window is four text lines at RAMTOP-$A0, which TXTMSC holds; the graphics'
;; screen starts at SAVMSC. MEMTOP ends just below the display list. Unless ICAX1 says not to, the screen is cleared and
;; the window's cursor homed. On an error the screen editor is opened again in mode 0.
;; In: ICAX1Z = the open mode (OSPLIT for a text window, OCLEAR not to clear), ICAX2Z = the display mode
;; Out: Y = the status, A = ATACHR (Y again on an error), DSTAT = SUCCES
;; Errors: Y = SCRMEM when the screen would reach APPMHI
;; Uses: X, DINDEX, CHBAS, CHACT, SDMCTL, POKMSK, IRQEN, TINDEX, SWPFLG, CRSINH, TABMAP, COLOR0..COLOR4, TXTMSC,
;;   GPRIOR, SAVMSC, BOTSCR, SDLSTL, SDLSTH, MEMTOP, TXTROW, TXTCOL, HOLD1, ADRESS, SAVADR, TOADR, CHSALT,
;;   SUBTMP, NMIEN, VDSLST, DERRF
;; See: <EDITOR_OPEN>, <DISPLAY_SHOW_CURSOR>
DISPLAY_OPEN:
    lda ICAX2Z
    and #DISPLAY_MODE_BITS
    bne EDITOR_OPEN_MODE            ; a graphics mode
.if OS_1200XL_FIRST
    ldy DISPLAY_SPLIT_TEXT          ; mode 0 too, with ICAX1Z as it is
    bne EDITOR_OPEN_MODE
.endif

;; The screen editor's (E:) open, and the display handler's for mode 0: a full text screen, cleared.
;;
;; <SCREEN_EDITOR_CHECK> calls it to put mode 0 back when the editor is used on a full graphics screen.
;; It changes what <DISPLAY_OPEN> lists.
;; In: ICAX1Z = the open mode
;; Out: Y = the status, A = ATACHR (Y again on an error), DSTAT = SUCCES
;; See: <DISPLAY_OPEN>
EDITOR_OPEN:
    lda ICAX1Z
    and #DISPLAY_MODE_BITS          ; no text window, and clear the screen
    sta ICAX1Z
    lda #$00
EDITOR_OPEN_MODE:
    sta DINDEX
    cmp #MODE_COUNT
    bcc EDITOR_OPEN_CHARACTERS      ; always, from the 4 bits of a mode
    lda #BADMOD                     ; retrocore: ignore=unreachable -- every value of the 4 bits is a mode here
    jmp EDITOR_OPEN_ERROR
EDITOR_OPEN_CHARACTERS:
    lda #>DISPLAY_CHARACTER_SET
    sta CHBAS
.if OS_1200XL_FIRST = 0
    lda #DISPLAY_INTERNATIONAL
    sta CHSALT
.endif
    lda #DISPLAY_CHACTL
    sta CHACT
    sta SDMCTL                      ; DISPLAY_DMA_NORMAL: the display list off while it's built
    lda #SUCCES
    sta DSTAT
    lda #KEYBOARD_IRQS
    ora POKMSK
    sta POKMSK
    sta IRQEN
    lda #NMI_VBLANK
    sta NMIEN
    bit FINE
    bpl EDITOR_OPEN_NMIS
    lda #<FINE_SCROLL_DLI           ; fine scrolling: its interrupt too
    sta VDSLST
    lda #>FINE_SCROLL_DLI
    sta VDSLST+1
    lda #NMI_DLI | NMI_VBLANK
EDITOR_OPEN_NMIS:
    sta NMIEN
    lda #$00
    sta TINDEX                      ; the text window is mode 0
    sta ADRESS
    sta SWPFLG
    sta CRSINH
    ldy #LOGMAP-TABMAP-1
    lda #DISPLAY_TAB_STOPS
EDITOR_OPEN_TABS:
    sta TABMAP,y
    dey
    bpl EDITOR_OPEN_TABS
    ldx #COLOR4-COLOR0
EDITOR_OPEN_COLOURS:
    lda DEFAULT_COLOURS,x
    sta COLOR0,x
    dex
    bpl EDITOR_OPEN_COLOURS
    ldy RAMTOP
    dey
    sty TXTMSC+1
    lda #$100 - DISPLAY_WINDOW_LINES * DISPLAY_LINE_BYTES
    sta TXTMSC                      ; the window's four lines end at RAMTOP
    ldx DINDEX
    lda MODE_ANTIC_CODES,x          ; the mode's ANTIC mode
EDITOR_OPEN_VALID:
    sta HOLD1
    lda RAMTOP
    sta ADRESS+1
    ldy MODE_MEMORY_SIZES,x         ; the screen's size, in lines of 40 bytes
EDITOR_OPEN_ALLOCATE:
    lda #DISPLAY_LINE_BYTES
    jsr SCREEN_RESERVE
    dey
    bne EDITOR_OPEN_ALLOCATE
    lda GPRIOR
    and #DISPLAY_GTIA_BITS ^ $FF
    sta TOADR+1
    tay
    cpx #DISPLAY_FIRST_HIRES
    bcc EDITOR_OPEN_PRIORITY
    cpx #DISPLAY_GRAPHICS_15
    beq EDITOR_OPEN_BOUNDARY
    cpx #DISPLAY_FIRST_XL
    bcs EDITOR_OPEN_PRIORITY
    txa                             ; modes 8-11 rotate to $00, $40, $80, $C0
    ror A
    ror A
    ror A
    and #DISPLAY_GTIA_BITS
    ora TOADR+1
    tay
EDITOR_OPEN_BOUNDARY:
    lda #DISPLAY_BOUNDARY_PAD
    jsr SCREEN_RESERVE
    cpx #DISPLAY_GTIA_HUES
    bne EDITOR_OPEN_PRIORITY
    lda #DISPLAY_GTIA_LUMINANCE
    sta COLOR4
EDITOR_OPEN_PRIORITY:
    sty GPRIOR
    lda ADRESS
    sta SAVMSC
    lda ADRESS+1
    sta SAVMSC+1
EDITOR_OPEN_WAIT:
    lda VCOUNT
    cmp #DISPLAY_WAIT_VCOUNT
    bne EDITOR_OPEN_WAIT
    jsr SCREEN_RESERVE_1            ; the display list's last byte
    lda MODE_LIST_PAGES,x
    beq EDITOR_OPEN_LIST
    lda #$FF                        ; a long list: from the top of the page below
    sta ADRESS
    dec ADRESS+1
EDITOR_OPEN_LIST:
    jsr SCREEN_RESERVE_2
    lda ADRESS
    sta SAVADR                      ; where the jump's address goes, last
    lda ADRESS+1
    sta SAVADR+1
    lda #DL_JVB
    jsr SCREEN_PUT_BYTE
    stx TOADR                       ; the mode, MODE_LINE_COUNTS's index
    lda #DISPLAY_LINES
    sta BOTSCR
    lda DINDEX
    cmp #DISPLAY_FIRST_XL
    bcs EDITOR_OPEN_SPLIT
    cmp #DISPLAY_FIRST_GTIA
    bcs EDITOR_OPEN_LINES
EDITOR_OPEN_SPLIT:
    lda ICAX1Z
    and #OSPLIT
    beq EDITOR_OPEN_LINES
    lda #DISPLAY_WINDOW_LINES
    sta BOTSCR
    ldx #DISPLAY_WINDOW_LINES-2
    lda FINE
    beq EDITOR_OPEN_WINDOW
    jsr SCREEN_PUT_LAST_LINE        ; the window scrolls finely
EDITOR_OPEN_WINDOW:
    lda #DL_TEXT
    jsr SCREEN_PUT_SCROLLED
    dex
    bpl EDITOR_OPEN_WINDOW
    ldy RAMTOP
    dey
    tya
    jsr SCREEN_PUT_BYTE
    lda #$100 - DISPLAY_WINDOW_LINES * DISPLAY_LINE_BYTES
    jsr SCREEN_PUT_BYTE
    lda #DL_LMS | DL_TEXT           ; the window's first line, at TXTMSC
    jsr SCREEN_PUT_SCROLLED
    clc
    lda #MODE_COUNT                 ; the split screens' line counts
    adc TOADR
    tay
    ldx MODE_LINE_COUNTS,y
    bne EDITOR_OPEN_LOWER           ; always
EDITOR_OPEN_LINES:
    ldy TOADR
    ldx MODE_LINE_COUNTS,y          ; the lines after the first
    lda DINDEX
    bne EDITOR_OPEN_LOWER
    lda FINE
    beq EDITOR_OPEN_LOWER
    jsr SCREEN_PUT_LAST_LINE        ; mode 0 scrolls finely
    lda #DL_VSCROLL | DL_TEXT
    sta HOLD1
EDITOR_OPEN_LOWER:
    lda HOLD1
    jsr SCREEN_PUT_BYTE
    dex
    bne EDITOR_OPEN_LOWER
    lda DINDEX
    cmp #DISPLAY_FIRST_HIRES
    bcc EDITOR_OPEN_TOP
    cmp #DISPLAY_GRAPHICS_15
    beq EDITOR_OPEN_BOUNDARY_LMS
    cmp #DISPLAY_FIRST_XL
    bcs EDITOR_OPEN_TOP
EDITOR_OPEN_BOUNDARY_LMS:
    ldx #DISPLAY_UPPER_LINES
    lda RAMTOP
    sec
    sbc #$10                        ; RAMTOP less 4K
    jsr SCREEN_PUT_BYTE
    lda #$00
    jsr SCREEN_PUT_BYTE
    lda HOLD1                       ; the line at the 4K boundary
    ora #DL_LMS
    jsr SCREEN_PUT_BYTE
EDITOR_OPEN_UPPER:
    lda HOLD1
    jsr SCREEN_PUT_BYTE
    dex
    bne EDITOR_OPEN_UPPER
EDITOR_OPEN_TOP:
    lda SAVMSC+1
    jsr SCREEN_PUT_BYTE
    lda SAVMSC
    jsr SCREEN_PUT_BYTE
    lda HOLD1
    ora #DL_LMS                     ; the first line, at SAVMSC
    jsr SCREEN_PUT_BYTE
    lda #DL_BLANK_8
    jsr SCREEN_PUT_BYTE
    lda #DL_BLANK_8
    jsr SCREEN_PUT_BYTE
    lda ADRESS
    sta SDLSTL
    lda ADRESS+1
    sta SDLSTH
    lda #DL_BLANK_8                 ; the list's first instruction
    jsr SCREEN_PUT_BYTE
    lda ADRESS
    sta MEMTOP
    lda ADRESS+1
    sta MEMTOP+1
    ldy #1
    lda SDLSTL
    sta (SAVADR),y
    iny
    lda SDLSTH
    sta (SAVADR),y
    lda DSTAT
    bpl EDITOR_OPEN_CLEAR
EDITOR_OPEN_ERROR:
.if OS_1200XL_FIRST
    pha                             ; no room: open mode 0, and return this one's error
    jsr EDITOR_OPEN
    pla
.else
    sta DERRF                       ; no room: open mode 0, and return this one's error
    jsr EDITOR_OPEN
    lda DERRF
    ldy #0
    sty DERRF
.endif
    tay
    rts
EDITOR_OPEN_CLEAR:
    lda ICAX1Z
    and #OCLEAR
    bne EDITOR_OPEN_ENABLE
    jsr EDIT_CLEAR_SCREEN
    sta TXTROW
    lda LMARGN
    sta TXTCOL
EDITOR_OPEN_ENABLE:
    lda #DISPLAY_DMA_LIST | DISPLAY_DMA_NORMAL
    ora SDMCTL
    sta SDMCTL
    jmp DISPLAY_SHOW_CURSOR

;; The display handler's (S:) get: reads the character or pixel at the cursor and moves the cursor on.
;;
;; <EDITOR_GET> reads a logical line's characters from the screen with it.
;; Out: A = the ATASCII character or the pixel's colour, Y = the status, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, CHAR, COLCRS, ROWCRS, LOGCOL
DISPLAY_GET:
    jsr SCREEN_CHECK_CURSOR
    jsr DISPLAY_READ
    jsr SCREEN_TO_ATASCII           ; to ATASCII
    jsr SCREEN_ADVANCE
    jmp DISPLAY_RETURN

;; Reads the data at the cursor: a character's internal code, or a pixel's colour.
;; Out: A = CHAR = the data, zero = it is 0
;; Uses: X, Y, ADRESS, SHFAMT
DISPLAY_READ:
    jsr SCREEN_LOCATE
    lda (ADRESS),y
    and DMASK
DISPLAY_READ_SHIFT:
    lsr SHFAMT
    bcs DISPLAY_READ_DONE
    lsr A
    bpl DISPLAY_READ_SHIFT          ; always
DISPLAY_READ_DONE:
    sta CHAR
    cmp #$00
    rts

;; The display handler's (S:) put: writes a character or a pixel at the cursor and moves the cursor on.
;;
;; Of the control codes, only clear screen and EOL are obeyed; the rest are shown.
;; In: A = the ATASCII character, or the colour
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, CHAR, COLCRS, ROWCRS, LOGCOL, OLDROW, OLDCOL
DISPLAY_PUT:
    sta ATACHR
    cmp #CLEAR_SCREEN
    bne DISPLAY_PUT_CHARACTER
    jsr EDIT_CLEAR_SCREEN
    jmp DISPLAY_SHOW_CURSOR
DISPLAY_PUT_CHARACTER:
    jsr SCREEN_CHECK_CURSOR

;; Shows the character in ATACHR at the cursor and moves the cursor on, or starts a new line for EOL.
;;
;; <EDITOR_PUT_CHARACTER> joins here for a character it doesn't obey; on the 1200XL it calls <DISPLAY_PUT_CHARACTER>,
;; just above.
;; In: ATACHR = the character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, CHAR, COLCRS, ROWCRS, LOGCOL, OLDROW, OLDCOL
DISPLAY_SHOW:
    lda ATACHR
    cmp #EOL
    bne DISPLAY_SHOW_CHARACTER
    jsr SCREEN_NEW_LINE_EOL
    jmp DISPLAY_SHOW_CURSOR
DISPLAY_SHOW_CHARACTER:
    jsr DISPLAY_PLOT
    jsr SCREEN_ADVANCE_WRITE
    jmp DISPLAY_SHOW_CURSOR

;; Writes the character or colour in ATACHR at the cursor, after waiting while CTRL+1 has stopped the screen.
;;
;; The cursor's position is kept in OLDROW and OLDCOL, where DRAWTO starts. The character goes from ATASCII to the
;; internal code; a colour's bits pass through, the rest being masked off.
;; In: ATACHR = the character or colour
;; Uses: A, X, Y, CHAR, OLDROW, OLDCOL, TMPCHR
;; See: <ATASCII_TO_INTERNAL>
DISPLAY_PLOT:
    lda SSFLAG
    bne DISPLAY_PLOT                ; stopped
    ldx #$02
DISPLAY_PLOT_CURSOR:
    lda ROWCRS,x
    sta OLDROW,x
    dex
    bpl DISPLAY_PLOT_CURSOR
    lda ATACHR
    tay
    rol A
    rol A
    rol A
    rol A
    and #$03                        ; bits 5 and 6
    tax
    tya
    and #$9F
    ora ATASCII_TO_INTERNAL,x

;; Writes a character's internal code, or a colour, at the cursor.
;; In: A = the data
;; Out: CHAR = the data
;; Uses: A, X, Y, ADRESS, SHFAMT, TMPCHR
DISPLAY_WRITE:
    sta CHAR
    jsr SCREEN_LOCATE
    lda CHAR
DISPLAY_WRITE_SHIFT:
    lsr SHFAMT
    bcs DISPLAY_WRITE_MERGE
    asl A
    jmp DISPLAY_WRITE_SHIFT
DISPLAY_WRITE_MERGE:
    and DMASK
    sta TMPCHR
    lda DMASK
    eor #$FF
    and (ADRESS),y
    ora TMPCHR
    sta (ADRESS),y
    rts

;; Keeps the data under the cursor in OLDCHR and, in mode 0 unless CRSINH hides it, shows the cursor by inverting
;; it; then returns the status.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, OLDCHR, CHAR
DISPLAY_SHOW_CURSOR:
    jsr DISPLAY_READ
    sta OLDCHR
    ldx DINDEX
    bne DISPLAY_RETURN
    ldx CRSINH
    bne DISPLAY_RETURN
    eor #DISPLAY_INVERSE
    jsr DISPLAY_WRITE

;; Returns the display handler's status and resets it: the end of each handler call, and the close of K:.
;; E: and S: close with <EDITOR_CLOSE>.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Keeps: X
DISPLAY_RETURN:
    ldy DSTAT
.if OS_1200XL_FIRST = 0
    jmp DISPLAY_RETURN_STATUS

;; What the machine does with nothing to run, where PUPDIV and DOSVEC lead: the self-test, or the 1200XL's logo.
;; See: <PUPDIV>, <SELF_TEST_START>
POWER_UP_DISPLAY:
.if OS_1200XL
    jmp SHOW_LOGO
.else
    jmp SELF_TEST
.endif
DISPLAY_RETURN_STATUS:
.endif
    lda #SUCCES
    sta DSTAT
    lda ATACHR

;; Only returns: the SPECIAL of E: and K:, and K:'s PUT BYTE.
DISPLAY_IGNORE:
    rts

;; The close of E: and S:. It ends fine scrolling, by opening the editor again without it; the 1200XL's revision 10 only
;; puts VDSLST back, with FINE and the interrupt still on.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES, as <DISPLAY_RETURN> returns
EDITOR_CLOSE:
    bit FINE
    bpl DISPLAY_RETURN
.if OS_1200XL_FIRST = 0
    lda #NMI_VBLANK
    sta NMIEN
    lda #$00
    sta FINE
.endif
    lda #<IGNORE_NMI
    sta VDSLST
    lda #>IGNORE_NMI
    sta VDSLST+1
.if OS_1200XL_FIRST
    bne DISPLAY_RETURN              ; always
.else
    jmp EDITOR_OPEN
.endif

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
EDITOR_GET:
    jsr SCREEN_SWAP_RETURN          ; the text window's variables
    jsr SCREEN_EDITOR_CHECK
    lda BUFCNT
    bne EDITOR_GET_BUFFERED
    lda ROWCRS
    sta BUFSTR
    lda COLCRS
    sta BUFSTR+1
EDITOR_GET_KEY:
    jsr KEYBOARD_GET
    sty DSTAT
    lda ATACHR
    cmp #EOL
    beq EDITOR_GET_LINE
    jsr EDITOR_PUT_CHARACTER
    jsr SCREEN_SWAP_RETURN
    lda LOGCOL
    cmp #EDITOR_BELL_COLUMN
    bne EDITOR_GET_NEXT
    jsr EDIT_BELL
EDITOR_GET_NEXT:
    jmp EDITOR_GET_KEY
EDITOR_GET_LINE:
    jsr SCREEN_ERASE_CURSOR         ; the cursor off
    jsr SCREEN_MEASURE_LINE
    lda BUFSTR
    sta ROWCRS
    lda BUFSTR+1
    sta COLCRS
EDITOR_GET_BUFFERED:
    lda BUFCNT
    beq EDITOR_GET_END
EDITOR_GET_SKIP:
    dec BUFCNT
    beq EDITOR_GET_END
    lda DSTAT
    bmi EDITOR_GET_SKIP             ; an error: to the line's end
    jsr DISPLAY_GET
    sta ATACHR
    jmp SCREEN_SWAP_RETURN
EDITOR_GET_END:
    jsr SCREEN_NEW_LINE_EOL
    lda #EOL
    sta ATACHR
    jsr DISPLAY_SHOW_CURSOR
    sty DSTAT                       ; the status, for SCREEN_SWAP_RETURN to return
    jmp SCREEN_SWAP_RETURN

;; Jumps to the routine at ADRESS, so that a JSR here calls it.
;; In: ADRESS = the routine
EDITOR_CALL_ADRESS:
    jmp (ADRESS)

;; The screen editor's (E:) put: obeys a control code, or shows any other character, in the text window.
;; In: A = the ATASCII character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, ESCFLG, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
;; See: <EDITOR_PUT_CHARACTER>
EDITOR_PUT:
    sta ATACHR
    jsr SCREEN_SWAP_RETURN          ; the text window's variables
    jsr SCREEN_EDITOR_CHECK
    lda #$00
    sta SUPERF

;; Obeys the control code in ATACHR or shows the character, with the text window's variables swapped in, and swaps
;; them out again.
;;
;; A control code is shown instead when DSPFLG is set or it follows ESC; either way ESCFLG is cleared. Its routine
;; comes from the control code table, <CONTROL_CODES>.
;; In: ATACHR = the character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, ESCFLG, ADRESS, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
EDITOR_PUT_CHARACTER:
    jsr SCREEN_ERASE_CURSOR         ; the cursor off
    jsr SCREEN_FIND_CONTROL_CODE
    beq EDITOR_PUT_CONTROL
EDITOR_PUT_SHOW:
    asl ESCFLG
.if OS_1200XL
    jsr DISPLAY_PUT_CHARACTER       ; checks that the cursor is on the screen first
.else
    jsr DISPLAY_SHOW
.endif
    jmp SCREEN_SWAP_RETURN
EDITOR_PUT_CONTROL:
    lda DSPFLG
    ora ESCFLG
    bne EDITOR_PUT_SHOW
    asl ESCFLG
    inx                             ; the routine's address
    lda SUPERF
    beq EDITOR_PUT_CALL
    txa                             ; a function key's cursor move: X is past the codes of <CONTROL_CODES>
    clc
    adc #DISPLAY_SUPER_OFFSET-3
    tax
EDITOR_PUT_CALL:
    lda CONTROL_CODES,x
    sta ADRESS
    lda CONTROL_CODES+1,x
    sta ADRESS+1
    jsr EDITOR_CALL_ADRESS
    jsr DISPLAY_SHOW_CURSOR
    jmp SCREEN_SWAP_RETURN
