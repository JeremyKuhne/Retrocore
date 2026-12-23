;; MICRO-SEP 1600 SPANISH BASIC ($F000-$FEFF)
;;
;; The third ROM of the Micro-SEP 1600, the Color Computer made for Mexico's schools, by CINVESTAV, 1987. It puts
;; Spanish in place of Extended Color BASIC's words and errors, adds MIENTRAS (WHILE), REPETIR (REPEAT), REL, CJUNTAR,
;; EVAL and BOTON, draws text on the graphics pages with the Spanish characters, and lets the cursor move about the text
;; screen and back through sixteen lines that have scrolled off it.
;;
;; The machine's Extended BASIC 1.1 jumps to <SPSTART> in place of its sign-on, and holds part of the new code where
;; DLOAD was: ExtendedBasic.asm and ColorBasic.asm build both ROMs when CLONE is CLONE_MICROSEP1600. The words have
;; BASIC's own tokens, so programs are stored as Tandy's are. <SPINIT> points BASIC's tables of words at them, and the
;; hooks for errors, console in and console out at the routines here.
;;
;; No document describes this ROM. The names and comments are our own, from the code.
;;
;; Maintained by hand. CocoRomSourceTests check that it assembles byte-identically to the ROM.

.cpu M6809
.include <ascii.inc>

.include "ColorBasicEquates.asm"
.include "ColorBasicEntries.asm"
.include "ExtendedBasicEquates.asm"
.include "ExtendedBasicEntries.asm"
.include "SpanishBasicEquates.asm"

.org $F000

    BRA SPANISH                     ; past <SPTEXT>
;; Where <TXCHAR> is, for programs that draw text on the graphics page.
SPTEXT:
    .dbyt TXCHAR

;; Puts BASIC into Spanish by hand with a disk controller fitted, where the start-up leaves Disk BASIC's English:
;; nothing in the ROMs comes here, so it is for EXEC &HF000. Without one, clears the screen and does nothing.
SPANISH:
    JSR CLRSCN
    JSR HASDISK
    BEQ SPINIT
    RTS                             ; no controller

;; Starts the Spanish BASIC: Extended BASIC's cold start jumps here in place of its sign-on (<XBINIT_SIGNON>). With a
;; disk controller fitted, Disk BASIC starts instead, in English.
SPSTART:
    JSR HASDISK
    LBEQ DKCOLD                     ; a disk controller: Disk BASIC starts
    LDD #$0614                      ; Disk BASIC's table: 6 functions and 20 commands
    STA COMVEC+25
    STB COMVEC+20
    LDX #SPDCMD
    STX COMVEC+23
    LDX #SPDFUN
    STX COMVEC+28

;; Puts the Spanish words, commands, functions, errors and screen in place of BASIC's, sets the text on graphics pages
;; to its start, then signs on and goes on with the cold start: Disk BASIC's with a controller fitted, else Extended
;; BASIC's.
SPINIT:
    LDX #EDITIN
    STX RVEC4+1
    LDX #HISRAM
    STX HISPOS
    LDA #'`'                        ; a blank under the cursor
    STA UNDCUR
    LDX #SPOUT
    STX RVEC3+1
    LDX #SPDCOM
    STX COMVEC+21
    LDX #SPDFNS
    STX COMVEC+26
    LDA #7                          ; the user's table: this BASIC's seven commands
    STA COMVEC+30
    LDX #SPCOM
    STX COMVEC+31
    LDX #SPCMD
    STX COMVEC+33
    LDA #2                          ; and two functions
    STA COMVEC+35
    LDX #SPFNS
    STX COMVEC+36
    LDX #SPFUN
    STX COMVEC+38
    CLR COMVEC+40                   ; then none of a user's own, commands
    LDX #FCERR
    STX COMVEC+43
    CLR COMVEC+45                   ;   or functions
    STX COMVEC+48
    LDA #$7E                        ; JMP
    STA RVEC17
    LDX #MSERROR
    STX RVEC17+1
    LDX #SPCOLOR
    STX COMVEC+1
    LDX #SPCOLORFNS
    STX COMVEC+6
    LDX #SPEXT
    STX COMVEC+11
    LDX #SPEXTFNS
    STX COMVEC+16
    LDA #1                          ; a row between lines, and the history on
    STA TXGAP
    STA HISTON
    LDX BEGGRP
    STX TXPOS
    CLR TXCOL
    LDX #TXGLYPHS
    STX TXFONT
    LDA #Ascii::ESC                 ; text on the graphics page starts at its start
    JSR TXCHAR
    CLR TXPAGE                      ; but is not in use yet
    LDX #SPSIGNON-1
    JSR HASDISK
    LBEQ DKINIT_SIGNON
    JMP XBINIT_SHOW

;; The sign-on.
SPSIGNON:
    .byte "BASICO CINVESTAV-IPN 1.0", Ascii::CR, "D.R. CINVESTAV 1987", Ascii::CR
    .byte "Y MICROSOFT, 1982.", Ascii::CR, Ascii::CR, 0

; ----------------------------------------------------------------------------------------------------------------
; The screen: the editor, and the lines that have left it
; ----------------------------------------------------------------------------------------------------------------

;; The console in hook: keys typed at the screen come through the screen editor here. The down arrow starts moving the
;; cursor about the screen (<EDITMOVE>), and the right arrow types the character under the cursor again.
;;
;; Out:  A = the character
EDITIN:
    LDA DEVNUM
    BLE EDITIN_MINE
    JSR HASDISK
    LBEQ DVEC4_FILE                 ; a disk file: Disk BASIC reads it
    RTS
EDITIN_MINE:
    LEAS 2,S                        ; return from <CONIN> with the character
    CLR CINBFL
    TST DEVNUM
    BEQ EDITIN_SCREEN
    JMP CONIN_DEVICE                ; the cassette
EDITIN_SCREEN:
    PSHS B,X
EDITIN_KEY:
    JSR BLINK
    JSR KEYIN
    BEQ EDITIN_KEY
    LDB #'`'
    STB [CURPOS]                    ; the cursor off
    CMPA #Ascii::LF
    BNE EDITIN_RIGHT
    BSR EDITMOVE                    ; the down arrow
    BRA EDITIN_KEY
EDITIN_RIGHT:
    CMPA #Ascii::HT
    BNE EDITIN_DONE
    LDA UNDCUR                      ; the right arrow: the character under the cursor
    BSR SCRASC
EDITIN_DONE:
    LDX CURPOS
    LDB 1,X                         ; the cursor moves on to it
    STB UNDCUR
    PULS B,X,PC

;; Moves the cursor about the screen: I, J, K and M go up, left, right and down, round the edges. N and U
;; scroll back and forward through the lines that have left the screen (<HISDOWN>, <HISUP>). The down arrow ends it.
EDITMOVE:
    JSR EDITBLINK
    JSR KEYIN
    BEQ EDITMOVE
    LDX CURPOS
    LDB UNDCUR
    CMPA #'I'
    BEQ EDITMOVE_UP
    CMPA #'J'
    BEQ EDITMOVE_LEFT
    CMPA #'K'
    BEQ EDITMOVE_RIGHT
    CMPA #'M'
    BEQ EDITMOVE_DOWN
    TST HISTON
    BEQ EDITMOVE_END                ; no history
    PSHS A
    LDA TOPRAM
    CMPA #$7F
    PULS A
    BNE EDITMOVE_END                ; less than 32K, so no RAM under this ROM
    CMPA #'N'
    BEQ EDITMOVE_OLDER
    CMPA #'U'
    BEQ EDITMOVE_NEWER
EDITMOVE_END:
    CMPA #Ascii::LF
    BNE EDITMOVE                    ; the down arrow ends it
    RTS
EDITMOVE_UP:
    STB ,X
    LEAX -32,X
    BRA EDITMOVE_TOP
EDITMOVE_LEFT:
    STB ,X
    LEAX -1,X
EDITMOVE_TOP:
    CMPX #VIDRAM
    BHS EDITMOVE_TO
    LEAX 512,X                      ; round to the bottom
    BRA EDITMOVE_TO
EDITMOVE_RIGHT:
    STB ,X+
    BRA EDITMOVE_BOTTOM
EDITMOVE_DOWN:
    STB ,X
    LEAX 32,X
EDITMOVE_BOTTOM:
    CMPX #VIDRAM+512
    BLO EDITMOVE_TO
    LEAX -512,X                     ; round to the top
EDITMOVE_TO:
    LDB ,X
    STB UNDCUR
    STX CURPOS
    BRA EDITMOVE
EDITMOVE_OLDER:
    JSR HISDOWN
    BRA EDITMOVE
EDITMOVE_NEWER:
    JSR HISUP
    BRA EDITMOVE

;; Turns a character as the screen holds it into ASCII.
;;
;; In:   A = the screen's code
;; Out:  A = the ASCII code
SCRASC:
    CMPA #$20
    BHS SCRASC_UPPER
    ADDA #$60
    BRA SCRASC_DONE
SCRASC_UPPER:
    CMPA #$60
    BLO SCRASC_DONE
    SUBA #$40
SCRASC_DONE:
    RTS

;; Blinks the cursor while it moves: every eleventh call changes its color, then waits a moment, as <BLINK> does.
EDITBLINK:
    DEC BLKCNT
    BNE EDITBLINK_WAIT
    LDB #11                         ; as <BLINK>, with a different mask
    STB BLKCNT
    LDA [CURPOS]
    ADDA #$10
    ANDA #$F3
    ORA #$83
    STA [CURPOS]
EDITBLINK_WAIT:
    JMP BLINK_WAIT

;; Scrolls the screen up a line, taking the line that comes in at the bottom from the RAM at <HISRAM>, where the top
;; line goes.
;;
;; Keeps: A, B, X, Y
HISUP:
    PSHS A,B,X,Y
    LDA UNDCUR
    STA [CURPOS]                    ; the character under the cursor, not the cursor
    JSR HISINIT
    LDB #32
    LDX #VIDRAM
    LDY HISPOS
HISUP_TOP:
    LDA ,X+
    JSR HISRUN
    DECB
    BNE HISUP_TOP
    CMPY #HISRAM+511
    BLS HISUP_MOVE
    LDY #HISRAM
HISUP_MOVE:
    STY HISPOS
HISUP_ROW:
    LDD ,X++
    STD -34,X
    CMPX #VIDRAM+512
    BLO HISUP_ROW
    LEAX -32,X
    LDD #$A6A0                      ; LDA ,Y+: load from now on
    STD HISMOV+3
    LDB #32
HISUP_BOTTOM:
    JSR HISRUN
    STA ,X+
    DECB
    BNE HISUP_BOTTOM
    LDA [CURPOS]
    STA UNDCUR
    PULS A,B,X,Y,PC

;; Scrolls the screen down a line, taking the line that comes in at the top from the RAM at <HISRAM>, where the bottom
;; line goes.
;;
;; Keeps: A, B, X, Y
HISDOWN:
    PSHS A,B,X,Y
    LDA UNDCUR
    STA [CURPOS]
    JSR HISINIT
    LDD #$A7A2                      ; STA ,-Y: store downward
    STD HISMOV+3
    LDB #32
    LDX #VIDRAM+512
    LDY HISPOS
    LEAY 32,Y
HISDOWN_BOTTOM:
    LDA ,-X
    JSR HISRUN
    DECB
    BNE HISDOWN_BOTTOM
    CMPY #HISRAM
    BHI HISDOWN_ROW
    LDY #HISRAM+512
HISDOWN_ROW:
    LDD ,--X
    STD 32,X
    CMPX #VIDRAM
    BHI HISDOWN_ROW
    LEAX 32,X
    LDD #$A6A2                      ; LDA ,-Y: load from now on
    STD HISMOV+3
    LDB #32
HISDOWN_TOP:
    JSR HISRUN
    STA ,-X
    DECB
    BNE HISDOWN_TOP
    LDA [CURPOS]
    STA UNDCUR
    STY HISPOS
    PULS A,B,X,Y,PC

;; The console out hook: draws characters on the graphics page while it shows, once an ESC has been printed (<TXCHAR>).
;; Otherwise the screen goes back to text, and a line about to scroll off the top goes to the RAM at <HISRAM>.
;;
;; In:   A = the character
SPOUT:
    TST DEVNUM
    LBGT DVEC3_FILE                 ; a disk file: Disk BASIC writes it
    BEQ SPOUT_SCREEN
    JMP XVEC3_DEVICE                ; the cassette, printer or DLOAD's device
SPOUT_SCREEN:
    TST PIA1+2
    BPL SPOUT_TEXT                  ; the text screen shows
    CMPA #Ascii::ESC
    BNE SPOUT_PAGE
    STA TXPAGE
SPOUT_PAGE:
    TST TXPAGE
    BNE TXCHAR                      ; text on the page is in use
SPOUT_TEXT:
    PSHS A,B,X,Y
    JSR TEXTSCREEN
    LDX CURPOS
    CMPX #VIDRAM+480
    BLO SPOUT_DONE                  ; above the last line
    CMPX #VIDRAM+511
    BEQ SPOUT_KEEP                  ; the last place: a character drawn there scrolls
    CMPA #Ascii::CR
    BNE SPOUT_DONE
SPOUT_KEEP:
    LDB HISTON
    BEQ SPOUT_DONE                  ; no history
    BSR HISINIT
    LDX #VIDRAM
    LDY HISPOS
    LDB #32
SPOUT_COPY:
    LDA ,X+
    JSR HISRUN
    DECB
    BNE SPOUT_COPY
    CMPY #HISRAM+511
    BLO SPOUT_KEPT
    LDY #HISRAM
SPOUT_KEPT:
    STY HISPOS
    LDA #'`'
    STA UNDCUR
SPOUT_DONE:
    PULS A,B,X,Y,PC

;; Copies <HISCODE> into RAM at <HISMOV>, set to store at Y.
HISINIT:
    LDX #HISCODE
    LDY #HISMOV
HISINIT_COPY:
    LDA ,X+
    STA ,Y+
    CMPX #HISCODE_END-1
    BLS HISINIT_COPY
    RTS

;; Moves a byte to the RAM under this ROM: <HISINIT> copies it to <HISMOV>, as the ROMs are out while it runs.
HISCODE:
    STA SAMREG+31                   ; the RAM in
    STA ,Y+                         ; or the load or store put here
    STA SAMREG+30                   ; the ROMs back
    RTS
HISCODE_END:

;; Tests for a disk controller's ROM, which starts with "DK".
;;
;; Out:  zero = set when there is one
;; Keeps: A, B
HASDISK:
    PSHS A,B
    LDD ROMPAK
    CMPD #$444B
    PULS A,B,PC

;; Moves a byte to or from the RAM under this ROM, as <HISMOV> is set, with interrupts off while the ROMs are out.
HISRUN:
    ORCC #$50
    JSR HISMOV
    ANDCC #$AF
    RTS

; ----------------------------------------------------------------------------------------------------------------
; Text on the graphics page
; ----------------------------------------------------------------------------------------------------------------

;; Draws a character on the graphics page, or carries out a control character. <SPTEXT> points here.
;;
;; In:   A = the character
;; Keeps: A, B, X, Y, U
TXCHAR:
    PSHS A,B,X,Y,U
    BSR TXPUT
    PULS A,B,X,Y,U,PC

;; Does <TXCHAR>'s work. ESC starts text at <HORBEG>, <VERBEG>, where the last graphics
;; statement left them; other codes go through <TXPUT_CODE>.
TXPUT:
    CMPA #Ascii::ESC
    BNE TXPUT_CHAR
    LDX BEGGRP
    LDA HORBEG+1                    ; the point's byte: four pixels each
    LSRA
    LSRA
    LDB #$01
    CLR TXTWOC
    BITB PMODE                      ; modes 0, 2 and 4 have two colors
    BNE TXPUT_AT
    STB TXTWOC
    LSRA
    .byte $81                       ; CMPA #: skips the INCB below, so one byte across
TXPUT_AT:
    INCB                            ; two bytes across
    STA TXCOL
    STB TXWIDE
    LEAX A,X
    LDB HORBYT
    LDA VERBEG+1
    MUL
    LEAX D,X
    STX TXPOS
    RTS

;; Works out the columns and lines of text in the graphics mode.
TXSETUP:
    LDB HORBYT
    STB TXCOLS
    TST TXTWOC
    BEQ TXSETUP_FOUR
    .byte $8C                       ; CMPX #: skips the DEC below
TXSETUP_FOUR:
    DEC TXCOLS                      ; the last byte cannot start a character
    JMP TXSIZES

;; Draws a character, or carries out a control character, at <TXPOS>, moving up the page first when the line is past
;; its end.
TXPUT_CHAR:
    LDA BAKCOL
    LDB #$55                        ; the color in every pixel of a byte
    MUL
    STB WCOLOR
    LDA FORCOL
    LDB #$55
    MUL
    STB ALLCOL
    BSR TXSETUP
    LDX TXPOS
    CMPX BEGGRP
    BHS TXPUT_LOW
    LDX BEGGRP
TXPUT_LOW:
    CMPX TXFULL
    BLS TXPUT_EDGE
    CLRA
    LDB HORBYT
    ADDD TXFULL
    PSHS A,B
    CMPX ,S++
    BLS TXPUT_EDGE
    JSR TXLINE                      ; past the last line
TXPUT_EDGE:
    TST TXTWOC
    BNE TXPUT_CODE
    LDA TXCOL                       ; two bytes would run off the line
    CMPA TXCOLS
    BNE TXPUT_CODE
    LEAX -1,X
    STX TXPOS
    JSR TXNEXT
;; SO switches [, \, ], { and | between themselves and the Spanish characters. Codes from the space up are drawn.
TXPUT_CODE:
    LDA 2,S                         ; the character, which <TXCHAR> saved
    CMPA #Ascii::SO
    LBHI TXDRAW                     ; not a control character
    BNE TXPUT_CR
    COM TXALT
;; CR ends the line, and the text until the next ESC.
TXPUT_CR:
    CMPA #Ascii::CR
    BNE TXPUT_FF
    CLR TXPAGE
    LDB TXCOLS
    SUBB TXCOL
    BEQ TXPUT_CR_END
    DECB
TXPUT_CR_END:
    ABX
    LDB TXCOLS
    STB TXCOL
    STX TXPOS
    JSR TXNEXT
    BRA TXPUT_KEEP
;; Moves the page up a line, and clears the last line in the background color.
TXSCROLL:
    LDX BEGGRP
    CLRA
    LDB HORBYT
    ADDD TXDOWN
    LEAU D,X
TXSCROLL_COPY:
    LDA ,U+
    STA ,X+
    CMPU ENDGRP
    BNE TXSCROLL_COPY
    LDX TXFULL
    CLRA
    LDB HORBYT
    PSHS A,B
    LDD ENDGRP
    SUBD TXDOWN
    SUBD ,S++
    TFR D,U
    LDA WCOLOR
TXSCROLL_CLEAR:
    STA ,U+
    CMPU ENDGRP
    BNE TXSCROLL_CLEAR
    CLR TXCOL
TXPUT_KEEP:
    STX TXPOS
    RTS
;; FF clears the page and goes to its top left corner.
TXPUT_FF:
    CMPA #Ascii::FF
    BNE TXPUT_HOME
    JSR PCLS_BACK
    LDX BEGGRP
    STX TXPOS
    CLR TXCOL
    RTS
;; VT goes to the top left corner without clearing the page.
TXPUT_HOME:
    CMPA #Ascii::VT
    BNE TXPUT_LF
    CLR TXCOL
    LDX BEGGRP
    STX TXPOS
;; LF goes down a line in the same column.
TXPUT_LF:
    CMPA #Ascii::LF
    BNE TXPUT_TAB
TXLINE:
    CLRA
    LDB HORBYT
    ADDD TXDOWN
    PSHS A,B
    TFR X,D
    ADDD ,S++
    CMPD ENDGRP
    BLS TXLINE_AT
    LDB TXCOL
    PSHS B
    BSR TXSCROLL
    PULS B
    STB TXCOL
    CLRA
    LEAX D,X
    TFR X,D
TXLINE_AT:
    TFR D,X
    STX TXPOS
    RTS
;; TAB goes on to the next column that is a multiple of eight.
TXPUT_TAB:
    CMPA #Ascii::HT
    BNE TXPUT_BS
TXPUT_TAB_NEXT:
    JSR TXNEXT
    LDA #7
    BITA TXCOL
    BNE TXPUT_TAB_NEXT
    RTS
;; BS goes back a column, or to the end of the line above.
TXPUT_BS:
    CMPA #Ascii::BS
    BNE TXPUT_BEL
    TST TXCOL
    BEQ TXPUT_BS_UP
    LDB TXCOL
    SUBB TXWIDE
    STB TXCOL
TXPUT_BS_BACK:
    CLRA
    LDB TXWIDE
    PSHS A,B
    LDD TXPOS
    SUBD ,S++
    TFR D,X
    STX TXPOS
    CMPX BEGGRP
    BHS TXPUT_BS_DONE
    LDX BEGGRP
    STX TXPOS
    CLR TXCOL
TXPUT_BS_DONE:
    RTS
TXPUT_BS_UP:
    LDB HORBYT
    SUBB TXWIDE
    STB TXCOL
    TFR X,D
    SUBD TXDOWN
    STD TXPOS
    BRA TXPUT_BS_BACK
;; BEL sounds a tone.
TXPUT_BEL:
    CMPA #Ascii::BEL
    BNE TXPUT_OVER
    LDD #$C801                      ; the tone, and the shortest time
    STA SNDTON
    JMP SOUND_DURATION
;; EOT draws characters over what is on the page.
TXPUT_OVER:
    CMPA #Ascii::EOT
    BNE TXPUT_OPAQUE
    CLR TXOPAQ
;; STX draws them on the background color.
TXPUT_OPAQUE:
    CMPA #Ascii::STX
    BNE TXPUT_RTS
    STA TXOPAQ
TXPUT_RTS:
    RTS

;; Draws a character, then moves on a column.
TXDRAW:
    CMPA #' '
    BLO TXPUT_RTS
    TST TXALT
    BEQ TXDRAW_FONT
    CMPA #'['
    BLO TXDRAW_BRACE
    CMPA #']'
    BHI TXDRAW_BRACE
    SUBA #'['                       ; codes $80 to $82
    ADDA #$80
TXDRAW_BRACE:
    CMPA #'|'
    BHI TXDRAW_FONT
    CMPA #'{'
    BLO TXDRAW_FONT
    SUBA #'{'                       ; codes $83 and $84
    ADDA #$83
TXDRAW_FONT:
    SUBA #' '
    LDB #8                          ; eight rows each
    MUL
    LDU TXFONT
    LEAU D,U
    CLRB
TXDRAW_ROW:
    CMPX ENDGRP
    BHS TXNEXT                      ; past the page
    LDA ,U+
    INCB
    CMPB #9
    LBEQ TXNEXT
    TST TXTWOC
    BEQ TXDRAW_FOUR
    STA TXBITS
    BSR TXMASK
    LDA TXBITS
    BSR TXSTORE
    LDA HORBYT
    LEAX A,X
    BRA TXDRAW_ROW

;; Draws a row of a character in a four-color mode, each pixel two bits wide.
TXDRAW_FOUR:
    PSHS B
    CLRB                            ; each pixel's bit goes to two: the right half first
    LSRA
    RORB
    ASRB
    LSRA
    RORB
    ASRB
    LSRA
    RORB
    ASRB
    LSRA
    RORB
    ASRB
    PSHS B
    LSRA
    RORB
    ASRB
    LSRA
    RORB
    ASRB
    LSRA
    RORB
    ASRB
    LSRA
    RORB
    ASRB
    PSHS B
    LDD ,S
    BSR TXMASK2
    LDD ,S++
    BSR TXSTORE2
    LDA HORBYT
    LEAX A,X
    PULS B
    BRA TXDRAW_ROW

;; Moves on a column, to the next line at the end of one, scrolling past the last.
TXNEXT:
    LDA TXCOL
    LDX TXPOS
    ADDA TXWIDE
    CMPA TXCOLS
    BLO TXNEXT_KEEP
    BHI TXNEXT_LINE
    TST TXTWOC
    BNE TXNEXT_LINE
    LEAX 1,X                        ; past the byte left over
TXNEXT_LINE:
    LDD TXDOWN
    LEAX D,X
    CLRA
TXNEXT_KEEP:
    PSHS A
    LDA TXWIDE
    LEAX A,X
    PULS A
    STA TXCOL
    STX TXPOS
    CMPX TXLAST
    LBHI TXSCROLL                   ; past the last line
    RTS

;; Keeps in <TXBACK> what shows around a row's pixels: the page's own, or the background color after an STX.
;;
;; In:   A = the row's pixels, X = the byte
TXMASK:
    COMA
    TST TXOPAQ
    BNE TXMASK_OPAQUE
    ANDA ,X
    BRA TXMASK_KEEP
TXMASK_OPAQUE:
    ANDA WCOLOR
TXMASK_KEEP:
    STA TXBACK
    RTS

;; Draws a row's pixels in the foreground color with <TXBACK> around them.
;;
;; In:   A = the row's pixels, X = the byte
TXSTORE:
    ANDA ALLCOL
    ORA TXBACK
    STA ,X
    RTS

;; As <TXMASK>, for the two bytes of a four-color row.
;;
;; In:   D = the row's pixels, X = the first byte
TXMASK2:
    COMA
    COMB
    TST TXOPAQ
    BNE TXMASK2_OPAQUE
    ANDA ,X
    ANDB 1,X
    BRA TXMASK2_KEEP
TXMASK2_OPAQUE:
    ANDA WCOLOR
    ANDB WCOLOR
TXMASK2_KEEP:
    STD TXBACK
    RTS

;; As <TXSTORE>, for the two bytes of a four-color row, unless they are past the page.
;;
;; In:   D = the row's pixels, X = the first byte
TXSTORE2:
    ANDA ALLCOL
    ANDB ALLCOL
    ORA TXBACK
    ORB TXBACK+1
    CMPX ENDGRP
    BHS TXSTORE2_DONE
    STD ,X
TXSTORE2_DONE:
    RTS

;; Works out the page's sizes: from a line to the next less a row, a line's rows, and where the last lines start.
TXSIZES:
    LDA HORBYT
    LDB TXGAP
    ANDB #$0F
    MUL
    STD FP0EXP
    LDA HORBYT
    LDB #7
    MUL
    ADDD FP0EXP
    STD TXDOWN
    LDB #8
    LDA HORBYT
    MUL
    STD TXROWS
    LDD ENDGRP
    SUBD TXROWS
    STD TXLAST
    CLRA
    LDB HORBYT
    PSHS A,B
    LDD ENDGRP
    SUBD ,S++
    SUBD TXROWS
    STD TXFULL
    RTS

;; The characters, eight rows each from the top, from the space to code $7F, then the Spanish ones.
TXGLYPHS:
    .byte $00, $00, $00, $00, $00, $00, $00, $00    ; space
    .byte $10, $10, $10, $10, $10, $00, $10, $00    ; !
    .byte $00, $24, $24, $24, $00, $00, $00, $00    ; "
    .byte $24, $24, $7E, $24, $7E, $24, $24, $00    ; #
    .byte $08, $1C, $2A, $18, $0C, $2A, $1C, $08    ; $
    .byte $64, $64, $08, $10, $20, $4C, $4C, $00    ; %
    .byte $30, $48, $48, $30, $4A, $44, $3A, $00    ; &
    .byte $00, $10, $10, $10, $00, $00, $00, $00    ; '
    .byte $08, $10, $20, $20, $20, $10, $08, $00    ; (
    .byte $20, $10, $08, $08, $08, $10, $20, $00    ; )
    .byte $00, $54, $38, $FE, $38, $54, $00, $00    ; *
    .byte $00, $10, $10, $7C, $10, $10, $00, $00    ; +
    .byte $00, $00, $00, $00, $00, $60, $60, $80    ; ,
    .byte $00, $00, $00, $7C, $00, $00, $00, $00    ; -
    .byte $00, $00, $00, $00, $00, $18, $18, $00    ; .
    .byte $04, $04, $08, $10, $20, $40, $40, $00    ; /
    .byte $3C, $42, $46, $4A, $52, $62, $3C, $00    ; 0
    .byte $08, $18, $08, $08, $08, $08, $1C, $00    ; 1
    .byte $3C, $42, $02, $0C, $10, $20, $7E, $00    ; 2
    .byte $3C, $42, $02, $1C, $02, $42, $3C, $00    ; 3
    .byte $0C, $14, $24, $44, $7E, $04, $04, $00    ; 4
    .byte $7E, $40, $7C, $02, $02, $42, $3C, $00    ; 5
    .byte $3C, $42, $40, $7C, $42, $42, $3C, $00    ; 6
    .byte $7E, $42, $04, $08, $10, $10, $10, $00    ; 7
    .byte $3C, $42, $42, $3C, $42, $42, $3C, $00    ; 8
    .byte $3C, $42, $42, $3E, $02, $42, $3C, $00    ; 9
    .byte $00, $18, $18, $00, $00, $18, $18, $00    ; :
    .byte $00, $18, $18, $00, $00, $18, $18, $20    ; ;
    .byte $04, $08, $10, $20, $10, $08, $04, $00    ; <
    .byte $00, $00, $7C, $00, $00, $7C, $00, $00    ; =
    .byte $40, $20, $10, $08, $10, $20, $40, $00    ; >
    .byte $1C, $22, $02, $0C, $08, $00, $08, $00    ; ?
    .byte $3C, $42, $02, $32, $4A, $4A, $34, $00    ; @
    .byte $18, $24, $42, $42, $7E, $42, $42, $00    ; A
    .byte $7C, $22, $22, $3C, $22, $22, $7C, $00    ; B
    .byte $3C, $42, $40, $40, $40, $42, $3C, $00    ; C
    .byte $7C, $22, $22, $22, $22, $22, $7C, $00    ; D
    .byte $7E, $22, $20, $3C, $20, $22, $7E, $00    ; E
    .byte $7E, $22, $20, $3C, $20, $20, $70, $00    ; F
    .byte $3C, $42, $40, $4E, $42, $42, $3C, $00    ; G
    .byte $42, $42, $42, $7E, $42, $42, $42, $00    ; H
    .byte $38, $10, $10, $10, $10, $10, $38, $00    ; I
    .byte $0E, $04, $04, $04, $04, $44, $38, $00    ; J
    .byte $42, $44, $48, $50, $68, $44, $42, $00    ; K
    .byte $70, $20, $20, $20, $20, $22, $7E, $00    ; L
    .byte $42, $66, $5A, $5A, $42, $42, $42, $00    ; M
    .byte $42, $62, $52, $4A, $46, $42, $42, $00    ; N
    .byte $3C, $42, $42, $42, $42, $42, $3C, $00    ; O
    .byte $7C, $22, $22, $3C, $20, $20, $70, $00    ; P
    .byte $3C, $42, $42, $42, $4A, $44, $3A, $00    ; Q
    .byte $7C, $22, $22, $3C, $28, $24, $72, $00    ; R
    .byte $3C, $42, $40, $3C, $02, $42, $3C, $00    ; S
    .byte $7F, $49, $08, $08, $08, $08, $1C, $00    ; T
    .byte $42, $42, $42, $42, $42, $42, $3C, $00    ; U
    .byte $42, $42, $42, $42, $42, $24, $18, $00    ; V
    .byte $41, $41, $49, $49, $5D, $36, $22, $00    ; W
    .byte $42, $42, $24, $18, $24, $42, $42, $00    ; X
    .byte $41, $41, $22, $1C, $08, $08, $08, $00    ; Y
    .byte $3E, $22, $04, $08, $10, $22, $3E, $00    ; Z
    .byte $1C, $10, $10, $10, $10, $10, $1C, $00    ; [
    .byte $40, $40, $20, $10, $08, $04, $04, $00    ; \
    .byte $38, $08, $08, $08, $08, $08, $38, $00    ; ]
    .byte $08, $14, $22, $00, $00, $00, $00, $00    ; ^
    .byte $00, $00, $00, $00, $00, $00, $00, $FF    ; _
    .byte $10, $08, $04, $00, $00, $00, $00, $00    ; `
    .byte $00, $00, $3C, $02, $3E, $42, $3D, $00    ; a
    .byte $70, $20, $3C, $22, $22, $22, $3C, $00    ; b
    .byte $00, $00, $38, $44, $40, $44, $38, $00    ; c
    .byte $0E, $04, $3C, $44, $44, $44, $3C, $00    ; d
    .byte $00, $00, $3C, $42, $7E, $40, $3E, $00    ; e
    .byte $1C, $22, $20, $78, $20, $20, $70, $00    ; f
    .byte $00, $02, $3C, $42, $42, $3C, $02, $3C    ; g
    .byte $70, $20, $3C, $22, $22, $22, $22, $00    ; h
    .byte $10, $00, $30, $10, $10, $10, $38, $00    ; i
    .byte $04, $00, $0E, $04, $04, $04, $44, $38    ; j
    .byte $70, $20, $26, $24, $38, $24, $26, $00    ; k
    .byte $30, $10, $10, $10, $10, $10, $38, $00    ; l
    .byte $00, $00, $6C, $92, $92, $92, $92, $00    ; m
    .byte $00, $00, $78, $44, $44, $44, $44, $00    ; n
    .byte $00, $00, $3C, $42, $42, $42, $3C, $00    ; o
    .byte $00, $00, $3C, $22, $22, $3C, $20, $20    ; p
    .byte $00, $00, $3C, $44, $44, $3C, $04, $04    ; q
    .byte $00, $00, $2C, $32, $20, $20, $70, $00    ; r
    .byte $00, $00, $3E, $40, $3C, $02, $7C, $00    ; s
    .byte $00, $20, $7C, $20, $20, $22, $1C, $00    ; t
    .byte $00, $00, $44, $44, $44, $44, $38, $00    ; u
    .byte $00, $00, $44, $44, $44, $28, $10, $00    ; v
    .byte $00, $00, $92, $92, $92, $AA, $44, $00    ; w
    .byte $00, $00, $42, $24, $18, $24, $42, $00    ; x
    .byte $00, $00, $44, $44, $44, $3C, $04, $38    ; y
    .byte $00, $00, $7C, $48, $10, $24, $7C, $00    ; z
    .byte $0C, $10, $10, $20, $10, $10, $0C, $00    ; {
    .byte $10, $10, $10, $00, $10, $10, $10, $00    ; |
    .byte $30, $08, $08, $04, $08, $08, $30, $00    ; }
    .byte $30, $49, $06, $00, $00, $00, $00, $00    ; ~
    .byte $04, $08, $00, $00, $00, $00, $00, $00    ; code $7F
    .byte $10, $00, $10, $10, $10, $10, $10, $00    ; inverted !
    .byte $3E, $00, $22, $32, $2A, $26, $22, $00    ; N with a tilde
    .byte $10, $00, $10, $30, $40, $44, $38, $00    ; inverted ?
    .byte $22, $00, $22, $22, $22, $22, $1C, $00    ; u with two dots
    .byte $3C, $00, $3C, $22, $22, $22, $22, $00    ; n with a tilde

; ----------------------------------------------------------------------------------------------------------------
; The commands and functions this BASIC adds
; ----------------------------------------------------------------------------------------------------------------

;; Runs a command of the fourth table: the seven this BASIC adds, <SPCOM>'s, or a user's own after them.
;;
;; In:   A = the token
SPCMD:
    CMPA #TK_CJUNTAR
    BHI SPCMD_USER
    LDX #SPCOMDSP
    SUBA #TK_MIENTRAS               ; the token's place in the table
    JMP GONE_DISPATCH
SPCMD_USER:
    JMP [COMVEC+43]

;; Runs a function of the fourth table: EVAL and BOTON, or a user's own after them.
;;
;; In:   B = the token's code times two
SPFUN:
    CMPB #(FN_BOTON * 2)
    BLS SPFUN_OWN                   ; EVAL and BOTON
    JMP [COMVEC+48]
SPFUN_OWN:
    SUBB #(FN_EVAL * 2)
    LDX #SPFUNDSP
    JMP EVAL_FN_DISPATCH

;; The words of the commands this BASIC adds, from <TK_MIENTRAS>.
SPCOM:
    KEYWORD "MIENTRAS"
    KEYWORD "REPETIR"
    KEYWORD "MFIN"
    KEYWORD "HASTA"
    KEYWORD "HACER"
    KEYWORD "REL"
    KEYWORD "CJUNTAR"

;; The functions' words, from <FN_EVAL>.
SPFNS:
    KEYWORD "EVAL"
    KEYWORD "BOTON"

;; The commands' routines, as <SPCOM>'s words.
SPCOMDSP:
    .dbyt WHILE
    .dbyt REPEAT                    ; REPETIR
    .dbyt WEND                      ; MFIN
    .dbyt UNTIL                     ; HASTA
    .dbyt REM                       ; HACER on its own: a remark
    .dbyt RELAY                     ; REL
    .dbyt CMERGE                    ; CJUNTAR

;; The functions' routines, as <SPFNS>'s words.
SPFUNDSP:
    .dbyt EVALFN
    .dbyt BUTTONFN                  ; BOTON

;; Runs MIENTRAS (WHILE): MIENTRAS condition HACER goes on while the condition is true, and otherwise goes on after
;; the MFIN that matches it. The stack keeps the token, the line and where the condition is, for MFIN.
WHILE:
    LDX CHARAD
    PSHS X                          ; where the condition is
    JSR FRMNUM
    JSR GETCCH
    LDB #TK_HACER                   ; HACER must follow
    JSR SYNCHR
    TST FP0EXP
    BNE WHILE_TRUE
    PULS B                          ; half of what is kept: a count of loops inside
    CLR ,S
    JSR GETCCH
    BRA WHILE_NEXT
WHILE_SKIP:
    LDA #':'
    BSR SKIPTO
WHILE_NEXT:
    TSTA
    BNE WHILE_WORD
WHILE_LINE:
    BSR NEXTLINE
    TSTA
    BNE WHILE_WORD
    PULS B,PC                       ; no MFIN: the program ends
WHILE_WORD:
    JSR GETNCH
    TSTA
    BEQ WHILE_LINE
    CMPA #':'
    BEQ WHILE_WORD
    CMPA #TK_ELSE
    BEQ WHILE_WORD
    CMPA #TK_MFIN
    BEQ WHILE_MFIN
    CMPA #TK_MIENTRAS
    BNE WHILE_SKIP
    INC ,S                          ; a loop inside
    BRA WHILE_SKIP
WHILE_MFIN:
    TST ,S
    BEQ WHILE_FALSE
    DEC ,S                          ; the end of one inside
    BRA WHILE_SKIP
WHILE_FALSE:
    LEAS 1,S
    JSR GETNCH
    JMP GONE2
WHILE_TRUE:
    LDB #TK_MIENTRAS
    LDX CURLIN
    PSHS B,X
;; Goes on after the statement that starts a loop.
LOOPBODY:
    JSR GETCCH
    JMP NEWSTT

;; Skips to the statement's end, the line's end, or a THEN, past strings.
;;
;; In:   A = the character that ends the search, a colon or a quote
;; Out:  A = the character it stopped at, 0 at the line's end
SKIPTO:
    PSHS A
SKIPTO_CHAR:
    JSR GETNCH
    TSTA
    BEQ SKIPTO_DONE
    BMI SKIPTO_TOKEN
    CMPA ,S
    BEQ SKIPTO_DONE
    CMPA #'"'
    BNE SKIPTO_CHAR
    BSR SKIPTO                      ; a string: to its closing quote
    TSTA
    BNE SKIPTO_CHAR
    BRA SKIPTO_DONE
SKIPTO_TOKEN:
    CMPA #$FF
    BNE SKIPTO_THEN
    JSR GETNCH                      ; a function's token has two bytes
    BRA SKIPTO_CHAR
SKIPTO_THEN:
    CMPA #TK_THEN
    BNE SKIPTO_CHAR
SKIPTO_DONE:
    PULS B,PC

;; Goes on to the next line of the program, unless there is none.
;;
;; Out:  A = 0 at the program's end
NEXTLINE:
    LDX CHARAD
    LEAX 1,X
    LDA ,X++
    BEQ NEXTLINE_DONE               ; the program's end
    LDU ,X+
    STU CURLIN
    STX CHARAD
NEXTLINE_DONE:
    RTS

;; Runs MFIN (WEND): goes back to the MIENTRAS that the stack keeps.
;;
;; Errors: ?SN ERROR without one, shown in Spanish as every error is
WEND:
    LEAS 2,S                        ; not back to the interpreter
    PULS A,X,Y
    CMPA #TK_MIENTRAS
    BEQ WEND_AGAIN
    JMP SNERR                       ; no loop to go back to
WEND_AGAIN:
    STX CURLIN
    STY CHARAD
    JSR GETCCH
    LBRA WHILE

;; Runs the EVAL function: the value of an expression in a string.
;;
;; Errors: ?ID ERROR outside a program; ?TM ERROR when the value is a string or the argument is empty
EVALFN:
    LDA CURLIN
    INCA
    BNE EVALFN_RUN
    JMP NODIRECT_ID           ; no program is running
EVALFN_RUN:
    LDB #4
    JSR GETSTK
    JSR PARENS
    JSR FRESTR
    TSTB
    BNE EVALFN_TEXT
    BRA EVALFN_DONE                 ; an empty string
EVALFN_TEXT:
    LDU #LINBUF                     ; a copy, ended by a zero
    JSR MOVEXU
    CLR ,U
    LDX CHARAD
    PSHS X
    LDX #LINBUF
    STX CHARAD
    JSR CRUNCH
    LDX #LINBUF
    STX CHARAD
    LDA ,X
    JSR FRMEVL
    PULS X
    STX CHARAD
EVALFN_DONE:
    JMP GETCCH

;; Shows an error in Spanish, then prompts. <MSERROR> comes here.
;;
;; In:   B = the error's code
SPERROR:
    JSR MOTOROFF
    JSR SNDOFF
    CLR DEVNUM
    JSR NEWLIN
    JSR OUTQST
    LDX #SPERRTAB
    ABX
    LDB #$FF
    LDX ,X                          ; the message, less one
    JMP REPORT

;; The errors' messages, as <SPERRTAB> has them.
SPERR_NF:
    .byte "SGTE SIN DESDE", 0
SPERR_SN:
    .byte "ERROR DE SINTAXIS", 0
SPERR_RG:
    .byte "RETORNO SIN IRSUB", 0
SPERR_OD:
    .byte "FIN DE DATOS", 0
SPERR_FC:
    .byte "FUNCION NO EJECUTABLE", 0
SPERR_OV:
    .byte "RESULTADO EXCESIVO", 0
SPERR_OM:
    .byte "FALTA MEMORIA", 0
SPERR_UL:
    .byte "LINEA INEXISTENTE", 0
SPERR_BS:
    .byte "MAL SUBINDICE", 0
SPERR_DD:
    .byte "REDIMENSIONAMIENTO", 0
SPERR_DV0:
    .byte "DIVISION ENTRE CERO", 0
SPERR_ID:
    .byte "ILEGAL COMO COMANDO", 0
SPERR_TM:
    .byte "TIPOS DISTINTOS", 0
SPERR_OS:
    .byte "FALTA ESPACIO DE TEXTO", 0
SPERR_LS:
    .byte "TEXTO MUY LARGO", 0
SPERR_ST:
    .byte "OPERACION DE TEXTO MUY COMPLEJA", 0
SPERR_CN:
    .byte "NO SE PUEDE CONTINUAR", 0
SPERR_FD:
    .byte "ERROR EN DATO DE ARCHIVO", 0
SPERR_AO:
    .byte "YA ESTA ABIERTO", 0
SPERR_DN:
    .byte "MAL # DE DISPOSITIVO", 0
SPERR_IO:
    .byte "ERROR DE ENTRADA/SALIDA", 0
SPERR_FM:
    .byte "MAL TIPO DE ARCHIVO", 0
SPERR_NO:
    .byte "ARCHIVO SIN ABRIR", 0
SPERR_IE:
    .byte "ENTRADA TRAS FIN DE ARCHIVO", 0
SPERR_DS:
    .byte "ARCHIVO CON COMANDO", 0
SPERR_UF:
    .byte "FUNCION INDEFINIDA", 0
SPERR_NE:
    .byte "NO EXISTE", 0

;; ?REESCRIBE, asking for INPUT's line again, which Color BASIC's <ColorBasic:MSGRDO> gives way to.
SPREDO:
    .byte "?REESCRIBE", Ascii::CR, 0

;; Where each error's message is, less one, in the order of the errors' codes.
SPERRTAB:
    .dbyt SPERR_NF-1
    .dbyt SPERR_SN-1
    .dbyt SPERR_RG-1
    .dbyt SPERR_OD-1
    .dbyt SPERR_FC-1
    .dbyt SPERR_OV-1
    .dbyt SPERR_OM-1
    .dbyt SPERR_UL-1
    .dbyt SPERR_BS-1
    .dbyt SPERR_DD-1
    .dbyt SPERR_DV0-1
    .dbyt SPERR_ID-1
    .dbyt SPERR_TM-1
    .dbyt SPERR_OS-1
    .dbyt SPERR_LS-1
    .dbyt SPERR_ST-1
    .dbyt SPERR_CN-1
    .dbyt SPERR_FD-1
    .dbyt SPERR_AO-1
    .dbyt SPERR_DN-1
    .dbyt SPERR_IO-1
    .dbyt SPERR_FM-1
    .dbyt SPERR_NO-1
    .dbyt SPERR_IE-1
    .dbyt SPERR_DS-1
    .dbyt SPERR_UF-1
    .dbyt SPERR_NE-1

; ----------------------------------------------------------------------------------------------------------------
; The Spanish words in place of BASIC's own, in the order of their tokens
; ----------------------------------------------------------------------------------------------------------------

;; Color BASIC's commands and operators.
SPCOLOR:
    KEYWORD "DESDE"
    KEYWORD "IR"
    KEYWORD "COM"
    KEYWORD "'"
    KEYWORD "OSINO"
    KEYWORD "SI"
    KEYWORD "DATOS"
    KEYWORD "IMPRIM"
    KEYWORD "EN"
    KEYWORD "PEDIR"
    KEYWORD "FIN"
    KEYWORD "SGTE"
    KEYWORD "DIM"
    KEYWORD "LEER"
    KEYWORD "CORRER"
    KEYWORD "RESTAURAR"
    KEYWORD "RETORNO"
    KEYWORD "ALTO"
    KEYWORD "DEPOS"
    KEYWORD "CONT"
    KEYWORD "LISTAR"
    KEYWORD "LIMPIAR"
    KEYWORD "NUEVO"
    KEYWORD "CCARGAR"
    KEYWORD "CGUARDAR"
    KEYWORD "ABRIR"
    KEYWORD "CERRAR"
    KEYWORD "IMPLIST"
    KEYWORD "GRAF"
    KEYWORD "BORRAR"
    KEYWORD "BPANT"
    KEYWORD "MOTOR"
    KEYWORD "SONIDO"
    KEYWORD "AUDIO"
    KEYWORD "EJEC"
    KEYWORD "SALTAR"
    KEYWORD "TAB("
    KEYWORD "AL"
    KEYWORD "SUB"
    KEYWORD "LUEGO"
    KEYWORD "NO"
    KEYWORD "INC"
    KEYWORD "APAG"
    KEYWORD "+"
    KEYWORD "-"
    KEYWORD "*"
    KEYWORD "/"
    KEYWORD "^"
    KEYWORD "\Y"
    KEYWORD "\O"
    KEYWORD ">"
    KEYWORD "="
    KEYWORD "<"

;; Color BASIC's functions.
SPCOLORFNS:
    KEYWORD "SGNO"
    KEYWORD "PENT"
    KEYWORD "ABS"
    KEYWORD "USR"
    KEYWORD "AZAR"
    KEYWORD "SEN"
    KEYWORD "EXAM"
    KEYWORD "LONG"
    KEYWORD "TEXTO$"
    KEYWORD "VAL"
    KEYWORD "ASC"
    KEYWORD "CAR$"
    KEYWORD "FDA"
    KEYWORD "PAL"
    KEYWORD "IZQ$"
    KEYWORD "DER$"
    KEYWORD "CENT$"
    KEYWORD "PUNTO"
    KEYWORD "TECLA$"
    KEYWORD "MEM"

;; Extended BASIC's commands.
SPEXT:
    KEYWORD "ELIM"
    KEYWORD "EDITAR"
    KEYWORD "TRAZAR"
    KEYWORD "NTRAZAR"
    KEYWORD "DEF"
    KEYWORD "SEA"
    KEYWORD "LINEA"
    KEYWORD "PBPANT"
    KEYWORD "PGRAF"
    KEYWORD "PBORRAR"
    KEYWORD "PANTALLA"
    KEYWORD "MGRAF"
    KEYWORD "COLOR"
    KEYWORD "CIRCULO"
    KEYWORD "PINTAR"
    KEYWORD "OBTENER"
    KEYWORD "PONER"
    KEYWORD "DIBUJAR"
    KEYWORD "GCOPIAR"
    KEYWORD "MODO"
    KEYWORD "TOCAR"
    KEYWORD "SCARGAR"
    KEYWORD "RENUM"
    KEYWORD "FN"
    KEYWORD "USANDO"

;; Extended BASIC's functions.
SPEXTFNS:
    KEYWORD "ATN"
    KEYWORD "COS"
    KEYWORD "TAN"
    KEYWORD "EXP"
    KEYWORD "FIJO"
    KEYWORD "LOG"
    KEYWORD "POS"
    KEYWORD "RAIZ"
    KEYWORD "HEX$"
    KEYWORD "APNTVAR"
    KEYWORD "LOCTEXT"
    KEYWORD "TIEMPO"
    KEYWORD "PPUNTO"
    KEYWORD "LETRA$"

;; Disk BASIC's commands.
SPDCOM:
    KEYWORD "DIR"
    KEYWORD "DISCO"
    KEYWORD "CAMPO"
    KEYWORD "ARCHIVOS"
    KEYWORD "QUITAR"
    KEYWORD "CARGAR"
    KEYWORD "JIZQ"
    KEYWORD "JUNTAR"
    KEYWORD "CAMBIAR"
    KEYWORD "JDER"
    KEYWORD "GUARDAR"
    KEYWORD "ESCRIBIR"
    KEYWORD "REVISAR"
    KEYWORD "DESCARGAR"
    KEYWORD "INIDISC"
    KEYWORD "RESPALDAR"
    KEYWORD "COPIAR"
    KEYWORD "DISENT$"
    KEYWORD "DISAL$"
    KEYWORD "SOP"

;; Disk BASIC's functions.
SPDFNS:
    KEYWORD "CVN"
    KEYWORD "LIBRE"
    KEYWORD "LOC"
    KEYWORD "ULT"
    KEYWORD "NUM$"
    KEYWORD "COMO"

;; Runs a command of Disk BASIC's table when this ROM's words are in it, with no disk to run them: ?SN ERROR, or a
;; command of the table after it, through <SPCMD>.
;;
;; In:   A = the token
SPDCMD:
    CMPA #(TK_MIENTRAS - 1)
    BHI SPDCMD_USER
    JMP SNERR
SPDCMD_USER:
    CMPA #(TK_MIENTRAS - 1)
    LBLS SNERR                      ; never, after the check above
    JMP [COMVEC+33]

;; Runs a function of Disk BASIC's table with no disk: ?FC ERROR, or a function of the
;; table after it, through <SPFUN>.
;;
;; In:   B = the token's code times two
SPDFUN:
    CMPB #(FN_EVAL * 2 - 2)
    BLS SPDFUN_FC
    JMP [COMVEC+38]
SPDFUN_FC:
    JMP FCERR

;; Unused: the English words for this BASIC's own commands and functions.
SPENGLISH:
    KEYWORD "WHILE"
    KEYWORD "REPEAT"
    KEYWORD "WEND"
    KEYWORD "UNTIL"
    KEYWORD "DO"
    KEYWORD "REL"
    KEYWORD "CMERGE"
    KEYWORD "EVAL"
    KEYWORD "BUTTON"

    .res $FF00 - *, $FF
