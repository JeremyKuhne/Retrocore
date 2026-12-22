; ---------------------------------------------------------------------------------------------------------------------
; The device information block and the defaults
; ---------------------------------------------------------------------------------------------------------------------

;; The device information block (DIB), through which SOS finds the driver: the entry point, the device's name, its
;; slot and unit, its type, the manufacturer and the version.
;; See: <CNSLDH>, <DEVTYPE>, <RELEASE>
IDBLK:
    .word $00                       ; the next DIB: none, the driver runs one device
    .word CNSLDH                    ; the entry point
    .byte $08                       ; the name's length
    .byte ".CONSOLE       "         ; the name, padded to 15 characters
    .byte $80, $00, $00             ; active; built in, so no slot; unit 0
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00                       ; reserved
    .word $00                       ; no blocks: a character device
    .word APPLE
    .word RELEASE
    .word $00                       ; no configuration block, says the DIB, but see DFLTVAL

;; The values control code 0 gives <DFLTTBL>, in its order. They are where a configuration block would be, but the DIB
;; gives it no length, so the System Configuration Program does not show them.
;;
;; They are: console mode; reads that do not end at a new-line character (Return, when turned on) and that wait for
;; keys; echo without control characters; character copy with the right arrow; character delete with Control-H and line
;; delete with Control-X, without erasing; escape mode; 80 columns with scrolling, wrapping and automatic advance but no
;; cursor; the whole screen as the viewport; and white text on black for 40 columns.
;; See: <CCNTL00>, <CNSLINIT>
DFLTVAL:
    .byte FALSE
    .byte FALSE
    .byte ASC_CR
    .byte FALSE
    .byte TRUE
    .byte TRUE
    .byte ASC_NAK
    .byte TRUE
    .byte ASC_BS
    .byte TRUE
    .byte ASC_CAN
    .byte TRUE
    .byte $02
    .byte $0D
    .byte 0
    .byte 0
    .byte 0
    .byte 79
    .byte 0
    .byte 23
    .byte $0F
    .byte $00
    .assert * - DFLTVAL = DFLTLEN, "A default for each byte of DFLTTBL."
    .byte "(C) 1980 by Apple Computer Inc."

; ---------------------------------------------------------------------------------------------------------------------
; Zero-page data the driver keeps between requests
; ---------------------------------------------------------------------------------------------------------------------

ZPDATA = SOSINT+10                  ;; the driver's own zero page, after the parameters
BASE1 = ZPDATA+$00                  ;; the current line: its text in 40 columns, its even columns in 80
BASE2 = ZPDATA+$02                  ;; the current line: its colors in 40 columns, its odd columns in 80
ZPLENGTH = $04                      ;; the bytes of zero page kept between requests

;; Where the zero page the driver keeps, <BASE1> and <BASE2>, waits between requests: the start of each text page at
;; first.
;; See: <ZPIN>, <ZPOUT>
ZPSAVE:
    .word $0400
    .word $0800

; ---------------------------------------------------------------------------------------------------------------------
; Zero-page work space, which lasts only for a request
; ---------------------------------------------------------------------------------------------------------------------

WRITCNT = SOSINT+$08                ;; write: the bytes done so far (two bytes), where a read has RTNCNT
COUNT = ZPDATA+ZPLENGTH             ;; read: the bytes done so far (two bytes)
ONEBYTE = COUNT+$02                 ;; read: bit 7 set when the request is for one byte
WORK1 = ONEBYTE+$01                 ;; a work pointer, used with BASE1
WORK2 = WORK1+$02                   ;; a work pointer, used with BASE2
LD8FIRST = WORK1                    ;; LOAD8: where the list's first character is
LD8CNT = WORK2                      ;; LOAD8: how many characters the list has
IMGPTR = WORK2+$02                  ;; LOAD8: where a character's image goes in the copy of the set
TEMPY = IMGPTR+$02                  ;; a column, while half of it is in Y
BLANK = TEMPY+$01                   ;; a space, normal or inverse, for clearing
FLAGS = BLANK+$01                   ;; bit 7: SCROLL's direction, set for down, or SHIFT's, set for left
SHFTCOL = FLAGS+$01                 ;; SHIFT: the screen column that many columns past the viewport's first
SHFTLAST = SHFTCOL+$01              ;; SHIFT: how many columns move, less one: VPHMAX less the shift
SHFTIDX = SHFTLAST+$01              ;; SHIFT: SHFTLAST, or half of it in 80 columns

; ---------------------------------------------------------------------------------------------------------------------
; The console state table, which status and control code 1 read and write whole
; ---------------------------------------------------------------------------------------------------------------------

;; The console state table: the events, the console's modes and switches, and the screen's state.
;; Status and control code 1 read and write it whole, <CONSTLEN> bytes; most of the events, modes and switches also have
;; codes of their own.
;;
;; A flag here is on when bit 7 is set. For the editing switches, bit 6 says more: with <ECHO> it echoes control
;; characters too, and erases what the delete keys back up over. With <LNDELFLG> and echo it backs up over the line
;; instead of starting a new one. With <CHDELFLG> it does nothing here, though later releases erase the character by it
;; (<BACKSP>).
;; See: <CSTAT01>, <CCNTL01>
CONSTTBL:
;; The any-key event: its priority, zero while it is not armed, its identifier, and its handler's address and bank.
;; The first key typed while no read is waiting queues it and disarms it; the type-ahead buffer is emptied, then the
;; key goes in.
;; See: <KIHCKEV>, <CSTAT08>, <CCNTL08>
ANYKYEVNT:
    .res $05
;; The attention event, in the same form, queued by the key in <ATTNCHAR>. It also ends a read in progress and
;; empties the type-ahead buffer.
;; See: <KIHCKEV>, <CSTAT06>, <CCNTL06>
ATTNEVNT:
    .res $05
ATTNCHAR:
    .byte $00                       ; the attention event's key
;; The modes, switches, editing keys and screen state that control code 0 resets from <DFLTVAL>.
DFLTTBL:
KYBDMODE:
    .byte $00                       ; keyboard mode: reads return two bytes per key, unedited
NEWLINE:
    .byte $00                       ; a read ends at the new-line character
NEWLNCHR:
    .byte $00                       ; the new-line character
NOWAIT:
    .byte $00                       ; a read returns what is buffered rather than waiting for keys
ECHO:
    .byte $00                       ; reads show what is typed (bit 6: control characters too)
CHCPYFLG:
    .byte $00                       ; the copy key copies the character under the cursor
CHCPYCHR:
    .byte $00                       ; the copy key
CHDELFLG:
    .byte $00                       ; the character delete key deletes a character
CHDELCHR:
    .byte $00                       ; the character delete key
LNDELFLG:
    .byte $00                       ; the line delete key deletes the line (bit 6: backing up over it)
LNDELCHR:
    .byte $00                       ; the line delete key
ESCAPE:
    .byte $00                       ; Escape starts escape mode (bit 6: in escape mode)
;; The screen's state: the hardware and software modes, the cursor position, the viewport and the text colors.
;; <VERIFY> checks it and derives the driver's own copies.
;; See: <CF_SOH>, <CF_EOT>
SCRSTTBL:
HMODE:
    .byte $00                       ; 0 for 40 columns, 1 for 40 columns with color, 2 for 80 columns
SMODE:
    .byte $00                       ; inverse, cursor, scroll, return, line feed, advance: bits 5-0, see SMFLAGS
TPX:
    .byte $00                       ; the cursor's column in the viewport
TPY:
    .byte $00                       ; the cursor's line in the viewport
VPL:
    .byte $00                       ; the viewport's left column on the screen
VPR:
    .byte 79                        ; its right column
VPT:
    .byte $00                       ; its top line
VPB:
    .byte 23                        ; its bottom line
TCF:
    .byte $0F                       ; the text color, for 40 columns
TCB:
    .byte $00                       ; the background color, for 40 columns
SCRSTLEN = *-SCRSTTBL               ;; the screen state's length
DFLTLEN = *-DFLTTBL                 ;; the length of the part control code 0 resets
CONSTLEN = *-CONSTTBL               ;; the console state table's length

; ---------------------------------------------------------------------------------------------------------------------
; The driver's own variables
; ---------------------------------------------------------------------------------------------------------------------

E_SAVE = $01FE                      ;; the program's environment register, on SOS's stack, for SOS to put back
KYBDBUFS = $1500                    ;; the type-ahead buffers: KABUF, then KBBUF
KABUF = KYBDBUFS                    ;; the buffered keys' characters
KBBUF = KYBDBUFS+BUFMAX             ;; the buffered keys' modifier bytes
;; The keyboard layout table, which SOS.DRIVER supplies. Its last 66 bytes, from $BE, turn the keyboard's character
;; into a key number, a multiple of 4; the entry at that number plus 1 for Shift and 2 for Control is the character
;; typed.
;; See: <KIHXFORM>
XFORMTBL = $1700
KADATA:
    .byte $00                       ; the key being handled: its character
KBDATA:
    .byte $00                       ; and its modifier byte
KEYCNT:
    .byte $00                       ; how many keys are in the type-ahead buffer
BUFSIZ:
    .byte $00                       ; the buffer's size; 0 turns buffering off
BUFHEAD:
    .byte $00                       ; where the oldest key is
BUFTAIL:
    .byte $00                       ; where the next key goes
OPENFLG:
    .byte $00                       ; the console is open
READING:
    .byte $00                       ; a read is waiting for keys; the attention key clears it
DSPLYCTL:
    .byte $00                       ; bit 7 set to show control characters rather than carry them out
COLUMN80:
    .byte $00                       ; bit 7 set for 80 columns
;; The software mode's flags, one byte each with the flag in bit 7, which <VERIFY> sets from <SMODE>.
SMFLAGS:
SMINV:
    .byte $00                       ; inverse: $80 clears bit 7 of each character, which shows it inverse
SMCURSOR:
    .byte $00                       ; the cursor is shown
SMSCROLL:
    .byte $00                       ; a line feed at the bottom scrolls
SMAUTOCR:
    .byte $00                       ; the cursor wraps at the viewport's edges
SMAUTOLF:
    .byte $00                       ; a return also moves down a line
SMAUTOADV:
    .byte $00                       ; the cursor advances after each character
SCRHMAX:
    .byte 79                        ; the screen's last column
SCRVMAX:
    .byte 23                        ; the screen's last line
VPHMAX:
    .byte 79                        ; the viewport's last column, counting from 0
VPVMAX:
    .byte 23                        ; the viewport's last line
TCOLOR:
    .byte $F0                       ; the color byte for 40 columns: text color times 16, plus the background
CTLCODE:
    .byte $00                       ; the control code being collected, or 0 for none
CTLINDX:
    .byte $00                       ; how many bytes of it have come, the code included
CTLPARMS:
    .res $08                        ; its parameters
;; The screen state that control code $01 and a reset save, and that $04 brings back.
SCRSTSAV:
    .res SCRSTLEN
DNLDFLG:
    .byte $00                       ; downloading: bit 7 while active, bit 6 while more of a set is to come
DNLDCEL:
    .byte $00                       ; the download cell being loaded, 0-7
DNLDCHR:
    .byte $00                       ; the character code being loaded
DNLDIMG:
    .word $00                       ; the next character image of a whole set

; ---------------------------------------------------------------------------------------------------------------------
; Addresses for calls, and the interrupt resources the driver claims
; ---------------------------------------------------------------------------------------------------------------------

ANYKYPARM:
    .word ANYKYEVNT                 ; for QUEEVENT
ATTNPARM:
    .word ATTNEVNT                  ; for QUEEVENT
KYBDSADR:
    .word KYBDSTBL                  ; for ALLOCSIR and DEALCSIR
;; The keyboard's interrupt resource: SIR 2, handled by <KYBDMIH> in the driver's bank.
KYBDSTBL:
    .byte $02, $00
    .word KYBDMIH
KYBDBANK:
    .byte $00
KYBDSSIZ = *-KYBDSTBL               ;; the request's length
DNLDSADR:
    .word DNLDSTBL                  ; for ALLOCSIR and DEALCSIR
;; The resources a character download needs: SIR 5 and SIR 6, the two vertical-blanking edges, with SIR 6 handled by
;; <DNLDINT>, and SIR 16, character downloading.
DNLDSTBL:
    .byte $05, $00, $00, $00, $00
    .byte $06, $00
    .word DNLDINT
DNLDBANK:
    .byte $00
    .byte $10, $00, $00, $00, $00
DNLDSSIZ = *-DNLDSTBL               ;; the request's length
SYNCSADR:
    .word SYNCSTBL                  ; for ALLOCSIR and DEALCSIR
;; The resource control code $16 waits on: SIR 5, vertical blanking on the VIA's CB2.
SYNCSTBL:
    .byte $05, $00, $00, $00, $00
SYNCSSIZ = *-SYNCSTBL               ;; the request's length

; ---------------------------------------------------------------------------------------------------------------------
; Tables
; ---------------------------------------------------------------------------------------------------------------------

;; The low byte of each screen line's address, for lines 0-23.
;; See: <BASH>, <TBASCAL>
BASL:
    .byte $00, $80, $00, $80
    .byte $00, $80, $00, $80
    .byte $28, $A8, $28, $A8
    .byte $28, $A8, $28, $A8
    .byte $50, $D0, $50, $D0
    .byte $50, $D0, $50, $D0
;; The high byte of each screen line's address in the first text page, $0400-$07FF; the same line's address in the
;; second page, $0800-$0BFF, has bits 2 and 3 flipped.
;; See: <BASL>
BASH:
    .byte $04, $04, $05, $05
    .byte $06, $06, $07, $07
    .byte $04, $04, $05, $05
    .byte $06, $06, $07, $07
    .byte $04, $04, $05, $05
    .byte $06, $06, $07, $07
;; The keys escape mode takes, in the order of the control codes they stand for in <ESCOP>.
ESCCMD:
    .byte 'B'                       ; the viewport's bottom right corner here
    .byte 'T'                       ; the viewport's top left corner here
    .byte 'V'                       ; the whole screen as the viewport
    .byte 'S'                       ; clear the viewport
    .byte 'P'                       ; clear to the end of the viewport
    .byte 'L'                       ; clear to the end of the line
    .byte 'H'                       ; the cursor to the top left
    .byte ASC_BS                    ; left
    .byte ASC_NAK                   ; right
    .byte ASC_VT                    ; up
    .byte ASC_LF                    ; down
ECMDCNT = *-ESCCMD                  ;; how many keys escape mode takes
;; The control code each key in <ESCCMD> writes.
ESCOP:
    .byte ASC_ETX
    .byte ASC_STX
    .byte ASC_SOH
    .byte ASC_FS
    .byte ASC_GS
    .byte ASC_US
    .byte ASC_FF
    .byte ASC_BS
    .byte ASC_HT
    .byte ASC_VT
    .byte ASC_LF
