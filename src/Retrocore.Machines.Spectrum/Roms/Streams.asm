; retrocore: style=strict

;; OPEN # and CLOSE #, and the statements of Microdrives, which this ROM only has the words of.

;; The statement CLOSE #: closes a stream. Those from 0 to 3 go back to their first channels.
;;
;; It doesn't look whether a stream from 4 is open. For one that isn't, <CloseChannel> finds no channel's letter.
;; Errors: Integer out of range, Invalid stream
;; Also: CLOSE (SPECROM)
.proc CloseStatement
    CALL GetStream
    CALL CloseChannel                   ; BC = the stream's channel
    LD BC,0
    LD DE,-(Streams+14) & $FFFF
    EX DE,HL
    ADD HL,DE
    JR C,Store                          ; it is one from 4 on
    LD BC,InitialStreams+14
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    ;; Also: CLOSE_1 (SPECROM)
    Store:
    EX DE,HL
    LD [HL],C
    INC HL
    LD [HL],B
    RET
.endproc

;; Goes to the routine that closes a channel.
;; In: BC = the stream's data; HL = its address
;; Out: HL = the address
;; Also: CLOSE_2 (SPECROM)
.proc CloseChannel
    PUSH HL
    LD HL,[ChannelsStart]
    ADD HL,BC
    INC HL
    INC HL
    INC HL
    LD C,[HL]                           ; the letter
    EX DE,HL
    LD HL,CloseOffsets
    CALL FindInTable::Start
    LD C,[HL]
    LD B,0
    ADD HL,BC
    JP [HL]
.endproc

;; The routines that close the channels, each as the distance to it from here. The 0 that <FindInTable> stops at is
;; missing: a letter that isn't here is looked for in the code that follows.
CloseOffsets:
    .byte 'K', NothingToClose - *
    .byte 'S', NothingToClose - *
    .byte 'P', NothingToClose - *

;; Closes a channel, for which there is nothing to do.
;; Out: HL = the stream's data's address
;; Also: CLOSE_STR (SPECROM)
.proc NothingToClose
    POP HL
    RET
.endproc

;; Gets a stream's data.
;; In: CalculatorStack = the stream's number
;; Out: HL = the data's address; BC = the data, 0 if it isn't open
;; Errors: Integer out of range, Invalid stream
;; Also: STR_DATA (SPECROM)
.proc GetStream
    CALL GetByte
    Check:
    CP 16
    JR C,Get
    InvalidStream:
    RST $08
    .byte ErrorCode::INVALID_STREAM
    ;; Also: STR_DATA1 (SPECROM)
    Get:
    ADD A,3                             ; the first stream is -3
    RLCA
    LD HL,Streams
    LD C,A
    LD B,0
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    DEC HL
    RET
.endproc

;; The statement OPEN #: opens a stream to channel K, S or P.
;; Errors: Integer out of range, Invalid stream, Invalid file name
;; Also: OPEN (SPECROM)
.proc OpenStatement
    RST $28                             ; stream, name
    .byte CalcOp::EXCHANGE              ; name, stream
    .byte CalcOp::END
    CALL GetStream
    LD A,B
    OR C
    JR Z,Open                           ; it isn't open
    EX DE,HL
    LD HL,[ChannelsStart]
    ADD HL,BC
    INC HL                              ; on to the letter
    INC HL
    INC HL
    LD A,[HL]
    EX DE,HL
    CP 'K'
    JR Z,Open
    CP 'S'
    JR Z,Open
    CP 'P'
    JR NZ,GetStream::InvalidStream      ; one of another kind has to be closed first
    ;; Also: OPEN_1 (SPECROM)
    Open:
    CALL GetNewChannel
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; Gets the channel that a name means: `K`, `S` or `P`.
;; In: CalculatorStack = the name; HL = the stream's data's address
;; Out: DE = the stream's new data; HL = the address
;; Errors: Invalid file name
;; Also: OPEN_2 (SPECROM)
.proc GetNewChannel
    PUSH HL
    CALL PopFive
    LD A,B
    OR C
    JR NZ,Find
    InvalidName:
    RST $08
    .byte ErrorCode::INVALID_FILE_NAME
    ;; Also: OPEN_3 (SPECROM)
    Find:
    PUSH BC
    LD A,[DE]
    AND $FF-('a'-'A')                   ; as a capital
    LD C,A
    LD HL,OpenOffsets
    CALL FindInTable::Start
    JR NC,InvalidName
    LD C,[HL]
    LD B,0
    ADD HL,BC
    POP BC
    JP [HL]
.endproc

;; The routines for the channels' names, each as the distance to it from here.
OpenOffsets:
    .byte 'K', OpenKeyboard - *
    .byte 'S', OpenScreen - *
    .byte 'P', OpenPrinter - *
    .byte 0

;; Gives the data of channel K, as <InitialStreams> has it.
;; Also: OPEN_K (SPECROM)
.proc OpenKeyboard
    LD E,1
    JR OpenPrinter::End
.endproc

;; Gives the data of channel S.
;; Also: OPEN_S (SPECROM)
.proc OpenScreen
    LD E,6
    JR OpenPrinter::End
.endproc

;; Gives the data of channel P.
;; Also: OPEN_P (SPECROM)
.proc OpenPrinter
    LD E,16
    ;; Also: OPEN_END (SPECROM)
    End:
    DEC BC
    LD A,B
    OR C
    JR NZ,GetNewChannel::InvalidName    ; the name has more letters
    LD D,A
    POP HL
    RET
.endproc

;; The statements CAT, ERASE, FORMAT and MOVE, which need an Interface 1: reports Invalid stream.
;; Also: CAT_ETC (SPECROM)
.proc MicrodriveStatement
    JR GetStream::InvalidStream
.endproc
