; ---------------------------------------------------------------------------------------------------------------------
; What the graphics driver's releases share, 1.00 (../Grafix10) included: the DIB's values, SOS's and the hardware's
; addresses, the error codes, the request block and the default color operator table
; ---------------------------------------------------------------------------------------------------------------------

; ---------------------------------------------------------------------------------------------------------------------
; The DIB's values
; ---------------------------------------------------------------------------------------------------------------------

;; The device type: a character device for graphics.
DEVTYPE = $62

;; The device subtype.
SUBTYPE = $01

;; The manufacturer: Apple.
MANID = $0001

; ---------------------------------------------------------------------------------------------------------------------
; SOS
; ---------------------------------------------------------------------------------------------------------------------

;; The screen mode: bit 7 set = the screen is on, bit 6 set = the graphics driver owns it, bits 0-2 = the display
;; mode switches (<VMODE0>, <VMODE1>, <VMODE2>) to touch.
SCRNMODE = $1906

;; The graphics memory set aside from $2000 in bank 0, in 256-byte pages: $20 for 8K, $40 for 16K, $80
;; for 32K.
GRSIZE = $1907

.include "../../SosEntries.asm"

;; The X-bytes of the driver's zero page ($1800): extended addressing through a pointer at $18xx uses the byte at
;; SXPAGE plus the pointer's address plus 1.
SXPAGE = $1400

;; The environment register SOS restores when the request ends; bit 5 set = the screen on.
E_SAVE = $01FE

;; The X-byte that points a zero-page pointer at bank 0's graphics pages.
GRAPHICS_XBYTE = $8F

; ---------------------------------------------------------------------------------------------------------------------
; Errors
; ---------------------------------------------------------------------------------------------------------------------

;; Error: an unknown request.
XREQCODE = $20

;; Error: an unknown status or control code.
XCTLCODE = $21

;; Error: a status or control list of the wrong length.
XCTLPARM = $22

;; Error: the device is not open.
XNOTOPEN = $23

;; Error: the device is already open.
XNOTAVAIL = $24

;; Error: SOS has not set aside the graphics memory the mode needs (<GRSIZE>).
XNOGRMEM = $30

; ---------------------------------------------------------------------------------------------------------------------
; Requests and the request block
; ---------------------------------------------------------------------------------------------------------------------

D_READ = 0                                  ;; Read: the color under the pen.
D_WRITE = 1                                 ;; Write characters and control codes.
D_STATUS = 2                                ;; A status request.
D_CONTROL = 3                               ;; A control request.
D_OPEN = 6                                  ;; Open the device.
D_CLOSE = 7                                 ;; Close the device.
D_INIT = 8                                  ;; Initialize the driver, once, when SOS starts.

;; The request block, which SOS fills in zero page.
SOSINT = $C0

;; The request: <D_READ> to <D_INIT>.
REQCODE = SOSINT + $00

;; D_READ and D_WRITE: the buffer, through extended addressing.
BUFFER = SOSINT + $02

;; D_READ and D_WRITE: the number of bytes.
REQCNT = SOSINT + $04

;; D_READ: the pointer to where the number of bytes read goes.
RTNCNT = SOSINT + $08

;; D_WRITE: the number of bytes taken so far, kept where D_READ's <RTNCNT> is.
WRITTEN = SOSINT + $08

;; D_STATUS and D_CONTROL: the status or control code.
CTLSTAT = SOSINT + $02

;; D_STATUS and D_CONTROL: the pointer to the status or control list.
CSLIST = SOSINT + $03

; ---------------------------------------------------------------------------------------------------------------------
; The hardware
; ---------------------------------------------------------------------------------------------------------------------

;; Black and white when touched; color at VMODE0+1.
VMODE0 = $C050

;; 40 columns when touched; 80 columns at VMODE1+1.
VMODE1 = $C052

;; The first screen page when touched; the second at VMODE2+1.
VMODE2 = $C054

;; Text when touched; graphics at VMODE3+1.
VMODE3 = $C056

; ---------------------------------------------------------------------------------------------------------------------
; Macros
; ---------------------------------------------------------------------------------------------------------------------

;; The default color operator table: 16 rows of 8 bytes, each row's pen color in both nibbles of every byte, so the
;; pen's color replaces any screen color.
.macro DEFAULT_COLORS
.repeat 16, COLOR
    .res 8, COLOR * $11
.endrepeat
.endmacro
