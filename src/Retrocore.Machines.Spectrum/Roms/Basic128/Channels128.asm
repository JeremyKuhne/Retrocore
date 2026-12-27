; retrocore: style=strict

;; What goes to <ChannelData> and <Streams> at the start.

;; The four channels, as <ChannelsStart> has them at first: each the output routine, the input routine, and a letter.
;; The routines are in the other ROM, or in the RAM.
InitialChannels128:
    .word BASIC_PRINT, BASIC_READ_KEY
    .byte 'K'                           ; the keyboard and the lower part of the screen
    .word BASIC_PRINT, BASIC_INVALID_DEVICE
    .byte 'S'                           ; the upper part of the screen
    .word BASIC_INSERT, BASIC_INVALID_DEVICE
    .byte 'R'                           ; the workspace
    .word SerialOutput, SerialInput
    .byte 'P'                           ; the printer, on the RS232 port
    .byte CHANNELS_END

;; The streams from -3 to 3, as <Streams> has them at first: each the distance of its channel from <ChannelsStart>, plus
;; 1.
InitialStreams128:
    .word 1                             ; LOWER_STREAM: K
    .word 6                             ; UPPER_STREAM: S
    .word 11                            ; WORKSPACE_STREAM: R
    .word 1, 1                          ; 0 and 1: K
    .word 6                             ; 2: S
    .word 16                            ; 3: P
