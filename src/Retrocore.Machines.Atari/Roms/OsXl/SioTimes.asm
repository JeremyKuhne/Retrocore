;; SIO'S TIMES FOR EACH VIDEO STANDARD ($EE11-$EE1C)
;;
;; The cassette's times for each video standard, NTSC then PAL, by PALNTS.
;;
;; The leaders are counted in vertical blanks, so PAL, at 50 a second rather than 60, counts five sixths as many for the
;; same time; and a PAL frame has 312 lines, not 262, so VCOUNT counts 156 line pairs a frame, not 131.

SIO_NTSC_LINE_PAIRS = 131           ;; the line pairs in an NTSC frame, as VCOUNT counts them
SIO_PAL_LINE_PAIRS = 156            ;; the line pairs in a PAL frame

;; The tone written before a record with normal gaps, in vertical blanks (3 seconds).
SIO_WRITE_LEADERS:
    .byte 180, 150

;; The tape skipped before reading a record with normal gaps, in vertical blanks (2 seconds).
SIO_READ_LEADERS:
    .byte 120, 100

;; The tone written before a record with short gaps, in vertical blanks.
SIO_WRITE_SHORT_LEADERS:
    .byte 15, 13

;; The tape skipped before reading a record with short gaps, in vertical blanks.
SIO_READ_SHORT_LEADERS:
    .byte 10, 8

;; The line pairs in a frame, as VCOUNT counts them.
SIO_FRAME_LINE_PAIRS:
    .byte SIO_NTSC_LINE_PAIRS, SIO_PAL_LINE_PAIRS

;; The line pairs from the vertical blank, where RTCLOK counts up, to the frame's end.
;; See: <SIO_VBLANK_LINE>
SIO_BAUD_ADJUST:
    .byte SIO_NTSC_LINE_PAIRS - SIO_VBLANK_LINE, SIO_PAL_LINE_PAIRS - SIO_VBLANK_LINE
