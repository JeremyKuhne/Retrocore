; retrocore: style=strict

;; What goes to <ChannelData> and <Streams> at the start, and the first text on the screen.

;; The four channels, as <ChannelsStart> has them at first: each the output routine, the input routine, and a letter.
;; The routines are in ROM 3.
InitialChannels128:
    .word BASIC_PRINT, BASIC_READ_KEY
    .byte 'K'                           ; the keyboard and the lower part of the screen
    .word BASIC_PRINT, BASIC_INVALID_DEVICE
    .byte 'S'                           ; the upper part of the screen
    .word BASIC_INSERT, BASIC_INVALID_DEVICE
    .byte 'X'                           ; the workspace: R on the older machines
    .word BASIC_PRINTER_OUTPUT, BASIC_PRINTER_INPUT
    .byte 'P'                           ; the printer
    .byte CHANNELS_END

;; The streams from -3 to 3, as <Streams> has them at first: each the distance of its channel from <ChannelsStart>, plus
;; 1.
InitialStreams128:
    .word 1                             ; LOWER_STREAM: K
    .word 6                             ; UPPER_STREAM: S
    .word 11                            ; WORKSPACE_STREAM: X
    .word 1, 1                          ; 0 and 1: K
    .word 6                             ; 2: S
    .word 16                            ; 3: P

;; The first text, at the bottom of the screen.
CopyrightText:
    .byte $7F                           ; the copyright sign
    .byte "1982, 1986, 1987 Amstrad Plc", '.', $8D
