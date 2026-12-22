; ---------------------------------------------------------------------------------------------------------------------
; Zero-page data the driver keeps between requests
; ---------------------------------------------------------------------------------------------------------------------

ZPDATA = SOSINT+10                  ;; the driver's own zero page, after the parameters
BASEPTRS = ZPDATA+$00               ;; the two screen pointers
BASE1 = BASEPTRS+$00                ;; the current line: its text in 40 columns, its even columns in 80
BASE2 = BASEPTRS+$02                ;; the current line: its colors in 40 columns, its odd columns in 80
ZPLENGTH = $04                      ;; the bytes of zero page kept between requests

;; Where the zero page the driver keeps, <BASE1> and <BASE2>, waits between requests.
;; See: <CNSLDH>, <ZPOUT>
ZPSAVE:
    .res ZPLENGTH

; ---------------------------------------------------------------------------------------------------------------------
; Zero-page work space, which lasts only for a request
; ---------------------------------------------------------------------------------------------------------------------

WORKPTRS = ZPDATA+ZPLENGTH          ;; two work pointers, partners of BASE1 and BASE2
WORK1 = WORKPTRS+$00                ;; a work pointer, used with BASE1
WORK2 = WORKPTRS+$02                ;; a work pointer, used with BASE2
COUNT = WORKPTRS+$04                ;; read and write: the bytes done so far (two bytes)
ONEBYTE = COUNT+$02                 ;; read: bit 7 set when the request is for one byte
BLANK = ONEBYTE+$01                 ;; a space, normal or inverse, for clearing
TEMPX = BLANK+$01                   ;; a place to keep X
FLAGS = TEMPX+$01                   ;; flags for SCROLL, SHIFT and SCRNDUMP
TEMP1 = FLAGS+$01                   ;; work bytes for SCROLL, SHIFT and SCRNDUMP
TEMP2 = TEMP1+$01
TEMP3 = TEMP2+$01
TEMP4 = TEMP3+$01
