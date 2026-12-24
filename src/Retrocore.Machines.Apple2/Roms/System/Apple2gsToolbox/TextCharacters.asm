; retrocore: style=strict
;; The Text Tools' functions that write and read characters ($A9A8-$AB6E).

;; WriteChar: writes a character to the output.
;; Out: A = 0, carry = clear
;; Entry:
;;   ErrWriteChar = writes to the error output
.proc WriteChar
    clv
    bvc WriteIt

    ;; ErrWriteChar: writes a character to the error output.
    ErrWriteChar:
    sep #%01000000

    ;; Writes it. Overflow says which device.
    WriteIt:
    lda 7,s
    jsr PutCharacter
.if ROM_VERSION = 0
    bcs Fail
    jmp Return2

    ;; Ends with the error in X.
    Fail:
    jmp Return2::WithError
.else
    jml FIRMWARE_BANK + Return2::WithError
.endif
.endproc

;; Writes a character, with the device's masks.
;;
;; A bug of Apple's: getting overflow back for the caller changes the carry, which is clear then. So an error of the
;; driver is lost. Without firmware in the slot, overflow comes back clear, and in ROM 00 the carry is bit 0 of the
;; count of comparisons that <CallDriver> had left: when it is set, the caller stops there, without an error.
;; In: A = the character, overflow = set for the error output
;; Out: X = 0, or in ROM 00 what <CallDriver> gives, Y = the driver's <flags at DRIVER_PASCAL> if there is firmware,
;;   carry = clear, but in ROM 00 either way without firmware, overflow = as it was if there is firmware
.proc PutCharacter
    bvs ToErrorOutput
    and TextMasks + 2
    ora TextMasks + 3
    ldy #TEXT_OUTPUT
    bra CallIt

    ;; Takes the error output's masks.
    ToErrorOutput:
    and TextMasks + 4
    ora TextMasks + 5
    ldy #TEXT_ERROR_OUTPUT

    ;; Calls the device.
    CallIt:
    pha
    phy
    lda #COMMAND_WRITE
    sep #%00110000
    .a8
    .i8
    jsr GetDriverFlags
    rep #%00110000
    .a16
    .i16
    ply
    jsr CallDriver

    ; Bit 7 of the flags is the error output's, and goes back to overflow.
    sep #%00100000
    .a8
    tya
    lsr a
    and #STATUS_OVERFLOW
    clv
    php
    ora 1,s
    sta 1,s
    plp
    rep #%00100000
    .a16
.if ROM_VERSION != 0
    bcs Fail
    ldx #0
    bra Finish

    ;; Makes the driver's error one of the Text Tools'. Nothing comes here.
    Fail:
    txa
    ora #TEXT_ERRORS
    tax
.endif

    ;; Returns.
    Finish:
    pla
    rts
.endproc

;; WriteLine: writes a string with its length in its first byte, and a return. A device with Pascal entries gets a
;; line feed too.
;; Out: A = 0, carry = clear
;; Entry:
;;   ErrWriteLine = writes to the error output
;;   Finish = ends the function, after ROM 00 with the error in X
.proc WriteLine
    clv
    bvc WriteIt

    ;; ErrWriteLine: writes the line to the error output.
    ErrWriteLine:
    sep #%01000000

    ;; Writes the string and the return.
    WriteIt:
    jsr PutString
.if ROM_VERSION = 0
    bcs Fail
.else
    bcs Finish
.endif
    lda #RETURN
    jsr PutCharacter
.if ROM_VERSION = 0
    bcs Fail
.else
    bcs Finish
.endif
    tya
    and #DRIVER_PASCAL
    beq Finish
    lda #LINE_FEED
    jsr PutCharacter

.if ROM_VERSION = 0
    bcs Fail

    ;; Ends the function.
    Finish:
    jmp Return4

    ;; Ends the function with the error in X.
    Fail:
    jmp Return4::WithError
.else
    ;; Ends the function.
    Finish:
    jml FIRMWARE_BANK + Return4::WithError
.endif
.endproc

;; WriteString: writes a string with its length in its first byte. A bug of Apple's after ROM 00: for an empty string X
;; still has the function's number, which the program then gets as an error.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteString = writes to the error output
.proc WriteString
    clv
    bvc WriteIt

    ;; ErrWriteString: writes the string to the error output.
    ErrWriteString:
    sep #%01000000

    ;; Writes it.
    WriteIt:
    jsr PutString
.if ROM_VERSION = 0
    bcs WriteLine::Fail
    jmp Return4
.else
    jmp WriteLine::Finish
.endif
.endproc

;; Writes the string that the calling function has as its parameter.
;; In: overflow = set for the error output
;; Out: X = as after <PutCharacter>, but unchanged for an empty string, carry = clear, but in ROM 00 either way without
;;   firmware
.proc PutString
    ;; The string's length and one.
    End = $03

    ;; The string's address.
    String = $0D

    pha
    phd
    tsc
    tcd
    lda [String]
    and #$00FF
    inc a
    sta End
    ldy #1

    ;; Writes the next character.
    WriteNext:
    cpy End
    beq Written
    lda [String],y
    phy
    jsr PutCharacter
    ply
    iny
    bcs Return
    bra WriteNext

    ;; The string is out.
    Written:
    clc

    ;; Returns.
    Return:
    pld
    pla
    rts
.endproc

;; TextWriteBlock: writes characters from memory. With a count of 0 it has, after ROM 00, the bug of <WriteString>.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteBlock = writes to the error output
.proc TextWriteBlock
    ;; The count of characters.
    Count = $09

    ;; How far from the address they start, and then the count that is out.
    Offset = $0B

    ;; The address.
    TextAddress = $0D

    clv
    bvc WriteIt

    ;; ErrWriteBlock: writes the characters to the error output.
    ErrWriteBlock:
    sep #%01000000

    ;; Adds the offset to the address.
    WriteIt:
    phd
    tsc
    tcd
    php
    clc
    lda TextAddress
    adc Offset
    sta TextAddress
.if ROM_VERSION = 0

    ; A bug of Apple's: the carry is not added to the address's high word.
.else
    lda TextAddress + 2
    adc #0
    sta TextAddress + 2
.endif
    plp
    stz Offset

    ;; Writes the next character.
    WriteNext:
    ldy Offset
    cpy Count
    beq Finish
    lda [TextAddress],y
    jsr PutCharacter
.if ROM_VERSION = 0
    bcs Fail
.else
    bcs Finish
.endif
    inc Offset
    bra WriteNext

.if ROM_VERSION = 0
    ;; Ends without an error.
    Finish:
    jmp Return8::PullPage

    ;; Ends with the error in X.
    Fail:
    jmp Return8::PullPageWithError
.else
    ;; Ends with the error in X.
    Finish:
    jml FIRMWARE_BANK + Return8::PullPageWithError
.endif
.endproc

;; WriteCString: writes a string that a 0 ends. In ROM 01, with an empty one it has the bug of
;; <WriteString>.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteCString = writes to the error output
.proc WriteCString
    ;; The string's address.
    String = $09

    clv
    bvc WriteIt

    ;; ErrWriteCString: writes the string to the error output.
    ErrWriteCString:
    sep #%01000000

    ;; Writes it.
    WriteIt:
    phd
    tsc
    tcd
.if ROM_VERSION = 3
    ldx #0
.endif
    ldy #0

    ;; Writes the next character.
    WriteNext:
    lda [String],y
    and #$00FF
    beq Finish
    phy
    jsr PutCharacter
    ply
    iny
.if ROM_VERSION = 0
    bcs Fail
.else
    bcs Finish
.endif
    bra WriteNext

.if ROM_VERSION = 0
    ;; Ends without an error.
    Finish:
    jmp Return4::PullPage

    ;; Ends with the error in X.
    Fail:
    jmp Return4::PullPageWithError
.else
    ;; Ends with the error in X.
    Finish:
    jml FIRMWARE_BANK + Return4::PullPageWithError
.endif
.endproc

;; ReadChar: reads a character from the input, with its masks, and puts it in the caller's result.
;; Out: A = 0, carry = clear
.proc ReadChar
    ;; Not 0 to write the character to the output too.
    Echo = $09

    ;; The caller's result.
    Result = $0B

    phd
    tsc
    tcd
    jsr GetCharacter
    bcs Fail
    and TextMasks
    ora TextMasks + 1
    sta Result
    ldy Echo
    beq Good
    clv
    pha
    ldx #TOOL_WRITE_CHAR
    jsl ToolDispatcher

    ;; Ends without an error, also after one in the echo.
    Good:
    jmp Return2::PullPage

    ;; Ends with the error in X.
    Fail:
    jmp Return2::PullPageWithError
.endproc

;; Reads a character from the input.
;;
;; A bug of Apple's: the shift of the driver's flags changes the carry, which is always clear then. So an error of the
;; driver is lost.
;; Out: A = the character, X = the low byte of <CallDriver>'s error, carry = clear
.proc GetCharacter
    ldy #TEXT_INPUT
    pea 0
    sep #%00110000
    .a8
    .i8
    lda #COMMAND_READ
    jsr GetDriverFlags
    rep #%00110000
    .a16
    .i16
    jsr CallDriver
    sep #%00110000
    .a8
    .i8
    tya
    asl a
    and #STATUS_OVERFLOW
    clv
    php
    ora 1,s
    sta 1,s
    plp
    rep #%00110000
    .a16
    .i16
    pla
    rts
.endproc

;; TextReadBlock: reads characters to memory. It reads one before it compares the count, so that a count of 0 is
;; 65,536.
;; Out: A = 0, carry = clear
.proc TextReadBlock
    ;; Not 0 to write the characters to the output too.
    Echo = $09

    ;; The count of characters.
    Count = $0B

    ;; How far from the address they go, and then the count that came.
    Offset = $0D

    ;; The address for the next one.
    Buffer = $0F

    phd
    tsc
    tcd
    php
    clc
    lda Offset
    adc Buffer
    sta Buffer
    lda #0
    adc Buffer + 2
    sta Buffer + 2
    plp
    stz Offset

    ;; Reads the next character. The result's room and the echo go on the stack.
    ReadNext:
    pha
    lda Echo
    pha
    jsl FIRMWARE_BANK + CallReadChar
    bcs Fail
    phb
    clc
    inc Offset
    ldx Buffer
    sep #%00100000
    .a8
    lda Buffer + 2
    pha
    plb
    lda 2,s
    sta a:0,x
    rep #%00100000
    .a16
    plb
    pla
    inc Buffer
    bne CheckCount
    inc Buffer + 2

    ;; Looks whether that was the last.
    CheckCount:
    lda Offset
    cmp Count
    bne ReadNext
    jmp Return10::PullPage

    ;; Ends with the error in X.
    Fail:
    pla
    jmp Return10::PullPageWithError
.endproc

;; Calls <ReadChar> as the dispatcher does, with two return addresses on the stack. Far: a jsl calls it.
;; Out: A = 0, carry = clear
.proc CallReadChar
    jsl FIRMWARE_BANK + ReadChar
    rtl
.endproc

;; ReadLine: reads characters to memory up to the one that ends the line, or up to a count, and puts how many came in
;; the caller's result.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadLine
    ;; Not 0 to write the characters to the output too.
    Echo = $09

    ;; The character that ends the line, which is not kept.
    EndCharacter = $0B

    ;; The most characters.
    Count = $0D

    ;; The address for the next one.
    Buffer = $0F

    ;; The caller's result.
    Result = $13

    phd
    tsc
    tcd
    stz Result

    ;; Reads the next character. The result's room and the echo go on the stack.
    ReadNext:
    pha
    lda Echo
    pha
    jsl FIRMWARE_BANK + CallReadChar
    pla
    bcs Fail
    sep #%00100000
    .a8
    cmp EndCharacter
    rep #%00100000
    .a16
    beq Good
    xba
    ldx Buffer
    sep #%00100000
    .a8
    phb
    lda Buffer + 2
    pha
    plb
    xba
    sta a:0,x
    plb
    rep #%00100000
    .a16
    inc Buffer
    bne CountIt
    inc Buffer + 2

    ;; Counts it, and looks whether that was the last.
    CountIt:
    inc Result
    beq Fail
    lda Result
    cmp Count
    bne ReadNext

    ;; Ends without an error.
    Good:
    jmp Return10::PullPage

    ;; Ends with the error in X.
    Fail:
    jmp Return10::PullPageWithError
.endproc
