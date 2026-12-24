; retrocore: style=strict
;; The functions that send commands to the microcontroller and the devices ($829E-$839A).

;; SendInfo: sends a command to the microcontroller, and the bytes that go with it.
;; The stack has the count of bytes, their address, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Succeed = ends the command, and returns without an error
;;   Fail = ends the command, and returns with <ADB_ERROR_INCOMPLETE>
.proc SendMicroCommand
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs
    jsr StartCommand
    bcs Fail

    ; The bytes.
    jsr SendArguments
    bcs Fail

    ;; Ends the command.
    Succeed:
    jsr EndCommand
    ldx #8
.if ROM_VERSION = 0
    jmp ReturnGood

    ;; Ends the command that failed.
    Fail:
    jsr EndCommand
    ldy #<ADB_ERROR_INCOMPLETE
    ldx #8
    jmp ReturnGood::ReturnError
.else
    bra ReadMicroMemory::Return

    ;; Ends the command that failed.
    Fail:
    jsr EndCommand
    ldx #8
    bra ReadMicroMemory::ReturnIncomplete
.endif
.endproc
.i8

;; ReadKeyMicroData: sends a command, and reads the bytes that the microcontroller answers.
;; The stack has the count of bytes, the address for them, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
.proc ReadMicroData
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs
    jsr StartCommand
    bcs SendMicroCommand::Fail
    ldy #0

    ;; The next byte.
    NextByte:
    cpy ArgumentCount
    bcs SendMicroCommand::Succeed
    jsr ReadByte
    bcs SendMicroCommand::Fail
    sta [ArgumentPointer],y
    iny
    bra NextByte
.endproc
.i8

;; ReadKeyMicroMem: reads a byte of the microcontroller's memory.
;; The stack has the address for the byte, the address of the two bytes with its place, then the command,
;; <ADB_COMMAND_READ_MEMORY>.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Return = returns without an error, for a function with X bytes of arguments; ROM 01 and ROM 03 have
;;     `ReturnIncomplete` too, which returns with <ADB_ERROR_INCOMPLETE>
.proc ReadMicroMemory
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs
    jsr StartCommand
    bcs Busy

    ; The byte's place, the low byte first.
    lda [ArgumentPointer]
    jsr SendByte
    bcs Busy
    ldy #1
    lda [ArgumentPointer],y
    jsr SendByte
    bcs Busy

    ; The byte.
    jsr ReadByte
    bcs Busy
    sta [ArgumentCount]
    jsr EndCommand
    ldx #10

    ;; Returns without an error.
    ;; In: X = the count of bytes of the arguments
    Return:
    jmp ReturnGood

    ;; The microcontroller does not answer.
    Busy:
    jsr EndCommand
.if ROM_VERSION = 0
    ldy #<ADB_ERROR_INCOMPLETE
.endif
    ldx #10

.if ROM_VERSION != 0
    ;; Returns with the error.
    ;; In: X = the count of bytes of the arguments
    ReturnIncomplete:
    ldy #<ADB_ERROR_INCOMPLETE
.endif
    jmp ReturnGood::ReturnError
.endproc
.i8

;; AsyncADBReceive: sends a command to a device, and returns. The completion routine gets the answer from
;; <ResponseHandler>.
;; The stack has the completion routine's address, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
.proc StartReceive
    .a16
    .i16
    php
    sep #%00100000
    .a8
    phb
    lda #.bankbyte(AdbState)
    pha
    plb

    ; The completion routine's address has 24 bits.
    lda 14,s
    beq CheckWaiting
.if ROM_VERSION = 0

    ; The errors come without <ADB_ERRORS>.
    ldy #<ADB_ERROR_INCOMPLETE
.else
    ldy #ADB_ERROR_INCOMPLETE
.endif
    bra Return

    ;; Only one command can wait.
    CheckWaiting:
    lda #ADB_WAITS
    tsb a:AdbState
    beq Send
.if ROM_VERSION = 0
    ldy #<ADB_ERROR_BUSY
.else
    ldy #ADB_ERROR_BUSY
.endif
    bra Return

    ;; Keeps the completion routine, and sends the command.
    Send:
    lda 11,s
    sta a:CompletionJump + 1
    lda 12,s
    sta a:CompletionJump + 2
    lda 13,s
    sta a:CompletionJump + 3
    lda 9,s
    sta AdbData
    ldy #0

    ;; Moves the return addresses over the 6 bytes of arguments. Y has the error.
    Return:
    plb
    plp
    .a16
    lda 5,s
    sta 11,s
    lda 3,s
    sta 9,s
    lda 1,s
    sta 7,s
    pla
    pla
    pla
    tya
    cmp #1
    rtl
.endproc
.a8
.i8

;; SyncADBReceive: sends a command and a byte. As with <StartReceive>, the completion routine would get the answer from
;; <ResponseHandler>.
;;
;; It cannot work: it says that a command waits before it sends its own, so <StartCommand> first waits for an answer
;; that no one sends, and gives up with <ADB_ERROR_INCOMPLETE>. With a completion routine's address that is not valid,
;; it returns to the wrong place. ROM 03's sends the command.
;; The stack has the byte, the completion routine's address, then the command.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
.proc Receive
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs

    ; The completion routine's address has 24 bits.
    lda ArgumentPointer + 3
    bne StartCommand::Return

    ; Only one command can wait.
    lda #ADB_WAITS
    tsb a:AdbState
    bne Waiting
    ldy ArgumentPointer
    sty a:CompletionJump + 1
    lda ArgumentPointer + 2
    sta a:CompletionJump + 3
.if ROM_VERSION = 3
    jsr StartCommand::SendCommand
.else
    jsr StartCommand
.endif
    bcs Fail

    ; The byte after the command.
    lda ArgumentCount
    jsr SendByte
    bcs Fail
    jmp SendMicroCommand::Succeed

    ;; A command waits already.
    Waiting:
    ldx #8
    ldy #<ADB_ERROR_BUSY
    jmp ReturnGood::ReturnError

    ;; The command that did not go out does not wait.
    Fail:
    lda #ADB_WAITS
    trb a:AdbState
    jmp SendMicroCommand::Fail
.endproc
.i8
