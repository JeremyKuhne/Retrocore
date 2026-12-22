; ---------------------------------------------------------------------------------------------------------------------
; What the console driver's releases share, 1.00 (../Console10) included: SOS's and the hardware's addresses, the error
; codes, the characters, the flags, the request's parameters and the table jump
; ---------------------------------------------------------------------------------------------------------------------

;; Jumps through a table of routine addresses, indexed by a value from 0 to 127.
;;
;; The table holds each routine's address less one, which the macro pushes so that an RTS enters it. With a bound,
;; an index above it skips the jump and leaves carry set. With * as the fourth argument the macro only pushes the
;; address, so the caller can do more before its own RTS jumps there.
;; Parameters: p1 = where to load the index from, or blank when it is already in A,
;;   p2 = the highest valid index, or blank for no check, p3 = the table, p4 = * to push without jumping
;; Uses: A, Y
.macro SWITCH p1, p2, p3, p4
    .ifnblank p1
    lda p1
    .endif
    .ifnblank p2
    cmp #<(p2+$01)
    bcs :+
    .endif
    asl a
    tay
    lda p3+$01,y
    pha
    lda p3,y
    pha
    .if .not .xmatch({p4}, {*})
    rts
    .endif
    .ifnblank p2
:
    .endif
.endmacro

; ---------------------------------------------------------------------------------------------------------------------
; SOS's global page and jump table
; ---------------------------------------------------------------------------------------------------------------------

;; The suspend and flush flags for screen output, in SOS's global page, which the keyboard interrupt sets.
;;
;; Bit 7 set suspends output: <CNSLWRIT> waits until it clears. Bit 6 set throws output away.
SUSPFLSH = $1902

;; The screen mode, in SOS's global page: bit 7 set while the video is on, bit 6 set for graphics, bit 2 set for the
;; second page, bit 1 set for 80 columns and bit 0 set for color.
SCRNMODE = $1906

.include "../../SosEntries.asm"

; ---------------------------------------------------------------------------------------------------------------------
; SOS error codes
; ---------------------------------------------------------------------------------------------------------------------

XREQCODE = $20                      ;; error: the request code is not one the driver takes
XCTLCODE = $21                      ;; error: the status or control code is not one the driver takes
XCTLPARM = $22                      ;; error: a status or control list is wrong
XNOTOPEN = $23                      ;; error: the console is not open
XNOTAVIL = $24                      ;; error: the device is not available; the console is already open
XNORESRC = $25                      ;; error: an interrupt resource the driver needs is in use

; ---------------------------------------------------------------------------------------------------------------------
; Hardware
; ---------------------------------------------------------------------------------------------------------------------

KAPORT = $C000                      ;; the keyboard's character; bit 7 set while a key is waiting
KBPORT = $C008                      ;; the keyboard's modifier keys and flags
KYBDSTRB = $C010                    ;; clears the keyboard's waiting key when touched
KYBDCLR = $01                       ;; the keyboard's bit in the VIA's interrupt flags, to clear it
KYBDDSBL = $01                      ;; the keyboard's bit in the VIA's interrupt enable, to disable it
KYBDENBL = $81                      ;; enables the keyboard interrupt in the VIA
BELL = $C040                        ;; sounds the bell when touched
VMODE0 = $C050                      ;; black and white when touched; color at VMODE0+1
VMODE1 = $C052                      ;; 40 columns when touched; 80 columns at VMODE1+1
VMODE2 = $C054                      ;; the first screen page when touched
VMODE3 = $C056                      ;; text when touched
SCRLDSBL = $C0D8                    ;; turns the graphics scroll off when touched
DNLDDSBL = $C0DA                    ;; turns character downloading off when touched
DNLDENBL = $C0DB                    ;; turns character downloading on when touched
VBLCLR = $18                        ;; both vertical-blanking bits in the VIA's interrupt flags, to clear them
VBLDSBL = $18                       ;; both vertical-blanking bits in the VIA's interrupt enable, to disable them
VBLENBL = $90                       ;; enables the vertical-blanking interrupt on CB1
E_REG = $FFDF                       ;; the environment register
E_IORB = $FFE0                      ;; the system VIA's port B; bit 6 follows the screen's composite blanking
E_PCR = $FFEC                       ;; the system VIA's peripheral control register
E_IFR = $FFED                       ;; the system VIA's interrupt flags
E_IER = $FFEE                       ;; the system VIA's interrupt enable
B_REG = $FFEF                       ;; the bank register

; ---------------------------------------------------------------------------------------------------------------------
; Characters and keys
; ---------------------------------------------------------------------------------------------------------------------

.include <ascii.inc>

ASC_NUL = Ascii::NUL
ASC_SOH = Ascii::SOH
ASC_STX = Ascii::STX
ASC_ETX = Ascii::ETX
ASC_ENQ = Ascii::ENQ
ASC_ACK = Ascii::ACK
ASC_BS = Ascii::BS
ASC_HT = Ascii::HT
ASC_LF = Ascii::LF
ASC_VT = Ascii::VT
ASC_FF = Ascii::FF
ASC_CR = Ascii::CR
ASC_NAK = Ascii::NAK
ASC_CAN = Ascii::CAN
ASC_ESC = Ascii::ESC
ASC_FS = Ascii::FS
ASC_GS = Ascii::GS
ASC_US = Ascii::US
ASC_SP = Ascii::SP
LARROW = ASC_BS                     ;; the left-arrow key's code
RARROW = ASC_NAK                    ;; the right-arrow key's code
UARROW = ASC_VT                     ;; the up-arrow key's code
DARROW = ASC_LF                     ;; the down-arrow key's code

; ---------------------------------------------------------------------------------------------------------------------
; Flags and bits
; ---------------------------------------------------------------------------------------------------------------------

TRUE = $80                          ;; a flag's value when on: bit 7 set
FALSE = $00                         ;; a flag's value when off
BITON0 = $01
BITON2 = $04
BITON3 = $08
BITON4 = $10
BITON5 = $20
BITON6 = $40
BITON7 = $80
BITOFF0 = $FE
BITOFF4 = $EF
BITOFF5 = $DF
BITOFF7 = $7F
BUFMAX = $80                        ;; the largest type-ahead buffer, in keys
TEXTCSA = $0C00                     ;; the text character set's 1K image, from which characters are downloaded

; ---------------------------------------------------------------------------------------------------------------------
; The request's parameters, in the driver's zero page
; ---------------------------------------------------------------------------------------------------------------------

SOSINT = $C0                        ;; where SOS puts a request's parameters
REQCODE = SOSINT+$00                ;; the request code
BUFFPTR = SOSINT+$02                ;; read and write: the caller's buffer, an extended pointer
REQCNT = SOSINT+$04                 ;; read and write: how many bytes
RTNCNT = SOSINT+$08                 ;; read: where to put how many bytes were read
SCCODE = SOSINT+$02                 ;; status and control: the code
SCLIST = SOSINT+$03                 ;; status and control: the caller's list, an extended pointer
