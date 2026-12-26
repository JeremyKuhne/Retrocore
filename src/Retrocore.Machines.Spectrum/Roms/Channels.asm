; retrocore: style=strict

;; The channels and streams: input and output that a program can direct. A stream is a number, which <Streams> gives a
;; channel; a channel has the addresses of its output and input routines, and a letter.

;; Waits for a character from the current channel.
;; Out: A = the character
;; Errors: End of file
;; Also: WAIT_KEY (SPECROM)
.proc WaitForKey
    BIT CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    JR NZ,Again
    SET MODE_CHANGED,[IY+ScreenFlags-ErrorNumber] ; so that the cursor shows
    ;; Also: WAIT_KEY1 (SPECROM)
    Again:
    CALL ReadCharacter
    RET C
    JR Z,Again                          ; nothing yet
    ;; Also: REPORT_8 (SPECROM)
    EndOfFile:
    RST $08
    .byte ErrorCode::END_OF_FILE
.endproc

;; Calls the current channel's input routine, with the other set of BC, DE and HL.
;; Out: A, carry, zero = what the routine gives
;; Also: INPUT_AD (SPECROM)
.proc ReadCharacter
    EXX
    PUSH HL
    LD HL,[CurrentChannel]
    INC HL
    INC HL
    JR PrintDigit::Call
.endproc

;; Prints a digit, or a letter for numbers above it.
;; In: A = the number, less the `0`
;; Also: OUT_CODE (SPECROM)
.proc PrintDigit
    LD E,'0'
    ADD A,E
    ;; Calls the current channel's output routine for the character in A.
    ;; Also: PRINT_A_2 (SPECROM)
    PrintInA:
    EXX
    PUSH HL
    LD HL,[CurrentChannel]
    ;; Also: CALL_SUB (SPECROM)
    Call:
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    CALL OpenChannel::CallHl
    POP HL
    EXX
    RET
.endproc

;; Makes a stream's channel the current one.
;; In: A = the stream, from -3 to 15
;; Errors: Invalid stream
;; Also: CHAN_OPEN (SPECROM)
.proc OpenChannel
    ADD A,A
    ADD A,<Streams+6
    LD L,A
    LD H,>Streams
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    JR NZ,GetChannel
    ;; Also: REPORT_O (SPECROM)
    InvalidStream:
    RST $08
    .byte ErrorCode::INVALID_STREAM
    ;; Also: CHAN_OP_1 (SPECROM)
    GetChannel:
    DEC DE                              ; it has 1 added
    LD HL,[ChannelsStart]
    ADD HL,DE
    ;; Makes the channel at HL the current one.
    ;; Also: CHAN_FLAG (SPECROM)
    SetChannel:
    LD [CurrentChannel],HL
    RES USING_K_CHANNEL,[IY+MoreFlags-ErrorNumber]
    INC HL
    INC HL
    INC HL
    INC HL
    LD C,[HL]                           ; its letter
    LD HL,ChannelFlagOffsets
    CALL FindInTable::Start
    RET NC                              ; it has no flags of its own
    LD D,0
    LD E,[HL]
    ADD HL,DE
    ;; Goes to the address in HL. A `CALL` to here calls it.
    ;; Also: CALL_JUMP (SPECROM)
    CallHl:
    JP [HL]
.endproc

;; The routines that set the flags for the channels, each as the distance to it from here.
ChannelFlagOffsets:
    .byte 'K', SetKeyboardFlags - *
    .byte 'S', SetScreenFlags - *
    .byte 'P', SetPrinterFlags - *
    .byte 0

;; Sets the flags for channel K: the keyboard and the lower part of the screen.
;; Also: CHAN_K (SPECROM)
.proc SetKeyboardFlags
    SET LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    SET USING_K_CHANNEL,[IY+MoreFlags-ErrorNumber]
    JR SetScreenFlags::Colors
.endproc

;; Sets the flags for channel S: the upper part of the screen.
;; Also: CHAN_S (SPECROM)
.proc SetScreenFlags
    RES LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    ;; Also: CHAN_S_1 (SPECROM)
    Colors:
    RES TO_PRINTER,[IY+Flags-ErrorNumber]
    JP SetTemporaryColors
.endproc

;; Sets the flags for channel P: the printer.
;; Also: CHAN_P (SPECROM)
.proc SetPrinterFlags
    SET TO_PRINTER,[IY+Flags-ErrorNumber]
    RET
.endproc
