; retrocore: style=strict
;; LISA VIDEO STATE PROM (341-0229-A)
;;
;; The Lisa's video has no counters of its own for lines and frames: a 256-byte PROM times the whole picture. Each step
;; lasts 16 pixels of the 20.37504 MHz dot clock, four 68000 clocks. A step reads the PROM at its count within the line
;; (address bits 0-5), video address bit 8 (bit 6) and video address bit 14 (bit 7), and the byte it reads says what the
;; step does: the constants below name its bits. A step that fetches a word counts the video address up, so the address
;; bits the PROM sees are how far the picture has come: bit 14 sets when the address reaches $4000, 4 words past the 364
;; lines of 45 words, which starts the vertical retrace, and the frame ends in the line where bit 8 sets again, 256
;; words later. The frame is 371 lines of 56 steps, 720 by 364 pixels on screen, about 61.3 frames a second.
;;
;; Bit 7 of each byte is a bit of the machine's serial number, which the boot ROM's <ReadSerialNumber> reads as bit 15
;; of its MMU register reads, timed from the start of the retrace; every Lisa's PROM differs in that bit (MAME's notes
;; on the dump), so this source gives the serial number of the machine MAME's dump came from.
;;
;; Sources: the Lisa Hardware Reference Manual (May 1983) sections 2.8 and 4.5, MAME's lisavideo.cpp; the names are
;; this source's own. LisaVideo runs the PROM as the video board does.
;;
;; Maintained by hand. LisaChipSourceTests check that it assembles byte-identically to the PROM (MAME's
;; 341-0229-a.rom).

; What a step does, the PROM's bits 0 to 6. Bits 1, 4 and 5 are active low: set, they are off.

;; Ends the line: the next step counts from 0.
END_LINE = $01

;; Set except in vertical sync.
NO_VERTICAL_SYNC = $02

;; Fetches a word of the picture and counts the video address up.
FETCH = $04

;; Ends the frame: the video address goes back to 0.
END_FRAME = $08

;; Set except in composite sync.
NO_COMPOSITE_SYNC = $10

;; Set except while the vertical retrace interrupt is requested.
NO_RETRACE_INTERRUPT = $20

;; What MAME calls horizontal sync.
HORIZONTAL_SYNC = $40

;; A picture line's signals outside horizontal blanking and sync: fetching, with no sync or interrupt.
PICTURE = NO_VERTICAL_SYNC | FETCH | NO_COMPOSITE_SYNC | NO_RETRACE_INTERRUPT

;; The signals of the steps no line reaches, past the count at which every line ends: each ends the line and the
;; frame.
UNREACHED = END_LINE | NO_VERTICAL_SYNC | END_FRAME | NO_COMPOSITE_SYNC | NO_RETRACE_INTERRUPT

;; The serial number's bits in the picture's lines, one per step from count 0, as bit 7 of each byte.
.define SERIAL_PICTURE "1111111100000000000100000110100100010110000001100001000000000000"

;; The serial number's bits in the retrace's lines, one per step from count 0, as bit 7 of each byte.
.define SERIAL_RETRACE "1111111100000101100000110010010110000000001000110010000000000000"

;; Emits {count} steps that each give {signals}, with the serial number's bit for each step's count from {serial}.
;;
;; Parameters:
;;   serial  = the serial number's bits for the line, <SERIAL_PICTURE> or <SERIAL_RETRACE>
;;   count   = the steps
;;   signals = the signals, from the constants above
;; See: <Alternate>
.macro Steps serial, count, signals
    .repeat count
        .byte (signals) | ((.strat(serial, StepCount & $3F) - '0') << 7)
        StepCount .set StepCount + 1
    .endrepeat
.endmacro

;; Emits {count} pairs of steps, the first of each fetching and the second not: the retrace's way of counting the
;; video address up a word every other step.
;;
;; Parameters:
;;   serial  = the serial number's bits for the line, <SERIAL_PICTURE> or <SERIAL_RETRACE>
;;   count   = the pairs
;;   signals = the signals of the step that does not fetch, from the constants above
;; See: <Steps>
.macro Alternate serial, count, signals
    .repeat count
        Steps serial, 1, (signals) | FETCH
        Steps serial, 1, signals
    .endrepeat
.endmacro

;; Emits the 64 steps of a picture line, for either value of video address bit 8, which the picture's lines ignore:
;; 45 words fetched from count 0, horizontal sync over their first 7 and last 2 and from $2D to the line's end,
;; composite sync from $2E to $32, and the line's end at $37.
.macro PictureLine
    Steps SERIAL_PICTURE, 7, PICTURE | HORIZONTAL_SYNC           ; $00-$06
    Steps SERIAL_PICTURE, 36, PICTURE                            ; $07-$2A
    Steps SERIAL_PICTURE, 2, PICTURE | HORIZONTAL_SYNC           ; $2B-$2C: the last words
    Steps SERIAL_PICTURE, 1, PICTURE & ~FETCH | HORIZONTAL_SYNC  ; $2D
    Steps SERIAL_PICTURE, 5, NO_VERTICAL_SYNC | NO_RETRACE_INTERRUPT | HORIZONTAL_SYNC                  ; $2E-$32
    Steps SERIAL_PICTURE, 4, NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC | NO_RETRACE_INTERRUPT | HORIZONTAL_SYNC  ; $33-$36
    Steps SERIAL_PICTURE, 1, END_LINE | NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC | NO_RETRACE_INTERRUPT | HORIZONTAL_SYNC
    Steps SERIAL_PICTURE, 8, UNREACHED                           ; $38-$3F
.endmacro

.org $0000

;; The steps emitted so far, whose low six bits are the next step's count within its line.
StepCount .set 0

    ; Video address bits 14 and 8 clear, then bit 8 set: the picture's lines, the same for both.
    PictureLine
    PictureLine

    ; Video address bit 14 set and bit 8 clear: vertical sync, with the retrace interrupt requested, from count $04 of
    ; the line after the picture (its first 4 words, at the picture's table, set bit 14), through the next five lines
    ; of 42 words, and into the sixth, where the count $08 word sets bit 8.
    Alternate SERIAL_RETRACE, 3, HORIZONTAL_SYNC                 ; $00-$05
    Steps SERIAL_RETRACE, 1, FETCH | HORIZONTAL_SYNC             ; $06
    Steps SERIAL_RETRACE, 34, FETCH                              ; $07-$28
    Steps SERIAL_RETRACE, 2, FETCH | NO_COMPOSITE_SYNC           ; $29-$2A
    Steps SERIAL_RETRACE, 2, FETCH | NO_COMPOSITE_SYNC | HORIZONTAL_SYNC  ; $2B-$2C
    Steps SERIAL_RETRACE, 1, NO_COMPOSITE_SYNC | HORIZONTAL_SYNC ; $2D
    Steps SERIAL_RETRACE, 9, HORIZONTAL_SYNC                     ; $2E-$36
    Steps SERIAL_RETRACE, 1, END_LINE | HORIZONTAL_SYNC          ; $37
    Steps SERIAL_RETRACE, 8, UNREACHED                           ; $38-$3F

    ; Video address bits 14 and 8 set: vertical sync is over, the interrupt still requested, and the line fetches a
    ; word every other step to $1E, then ends the frame at $37.
    Alternate SERIAL_RETRACE, 3, NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC | HORIZONTAL_SYNC  ; $00-$05
    Steps SERIAL_RETRACE, 1, NO_VERTICAL_SYNC | FETCH | NO_COMPOSITE_SYNC | HORIZONTAL_SYNC  ; $06
    Steps SERIAL_RETRACE, 1, NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC   ; $07
    Alternate SERIAL_RETRACE, 12, NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC  ; $08-$1F
    Steps SERIAL_RETRACE, 11, NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC  ; $20-$2A
    Steps SERIAL_RETRACE, 3, NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC | HORIZONTAL_SYNC  ; $2B-$2D
    Steps SERIAL_RETRACE, 5, NO_VERTICAL_SYNC | HORIZONTAL_SYNC  ; $2E-$32
    Steps SERIAL_RETRACE, 4, NO_VERTICAL_SYNC | NO_COMPOSITE_SYNC | HORIZONTAL_SYNC  ; $33-$36
    Steps SERIAL_RETRACE, 1, END_LINE | NO_VERTICAL_SYNC | END_FRAME | NO_COMPOSITE_SYNC | HORIZONTAL_SYNC  ; $37
    Steps SERIAL_RETRACE, 8, UNREACHED                           ; $38-$3F

.assert * = $0100, "The PROM is 256 bytes."
