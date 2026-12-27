; retrocore: style=strict

;; The start screen's memory size, and its title or password, which the clock's memory has.

.if MODEL >= MODEL_FSA1WX
;; Shows the machine's logo, and the size of the RAM. After a pause the title or the question for the password follows,
;; as the clock's memory has it.
;;
;; The logo's program is at $7A00 in this ROM's slot, after the kanji driver, or in the FS-A1ST at $7900 in slot 0-2,
;; after the FM music's BASIC. To call it, the main ROM must be in page 0: its interrupt that can't be masked calls a
;; hook, which has a jump to <CallLogo>'s copy in RAM meanwhile.
;; In: HL = the memory mappers' segments of 16K
.proc ShowLogo
    PUSH HL
    LD A,OPCODE_JP
    LD [HookNmi],A
    LD HL,LineBuffer
    LD [HookNmi + 1],HL
    LD DE,LineBuffer
    LD HL,CallLogo
    LD BC,ShowMemory - CallLogo
    LDIR
    .if MODEL < MODEL_FSA1ST
    LD A,[ExtensionSlot]
    LD [LineBuffer + 3],A               ; the high byte of IY's value
    .endif
    LD IX,Bios::Nmi
    CALL CheckBreakRunning::Go
    LD HL,OPCODE_RET<<8 | OPCODE_RET
    LD [HookNmi],HL
    LD [HookNmi + 2],HL
    LD A,2
    LD [ScreenMode],A
    POP HL
    CALL ShowMemory

    ; The pause is twice 65,536 turns, or three times.
    .if MODEL < MODEL_FSA1ST
    LD B,2
    .else
    LD B,3
    .endif
    LD HL,0
    Wait:
    DEC HL
    LD A,L
    OR H
    JR NZ,Wait
    DJNZ Wait
    RET
.endproc

;; What runs in <LineBuffer>. In the FS-A1WX the slot is written into it there.
CallLogo:
    .if MODEL < MODEL_FSA1ST
    LD IY,0
    LD IX,$7A00
    .else
    LD IY,$88 << 8                      ; slot 0-2
    LD IX,$7900
    .endif
    JP Bios::CallSlot
.endif

;; Shows the size of the RAM below the logo, and in an MSX2 of the video RAM, which <ScreenFlags> gets. Then it shows
;; the title, or asks for the password, that the clock's memory has.
;; In: HL = in an MSX2+ and after, the memory mappers' segments of 16K, or 0 for the 64K without one
.proc ShowMemory
    .if MODEL < MODEL_FSA1WX
    ; Is there a last byte of 128K? It is put back.
    CALL ReadLastVideoByte
    LD C,A
    CPL
    CALL WriteLastVideoByte
    CALL ReadLastVideoByte
    CPL
    CP C
    LD A,C
    CALL WriteLastVideoByte
    LD HL,Text128
    LD C,4
    JR Z,HaveSize
    LD HL,Text64
    LD C,2
    .else
    LD A,L
    OR H
    JR NZ,HaveSize
    LD L,4
    .endif
    HaveSize:
    PUSH HL
    .if MODEL < MODEL_FSA1WX
    LD A,[ScreenFlags]
    AND %11111001
    OR C
    LD [ScreenFlags],A
    LD HL,104
    LD A,180
    CALL SetPosition
    LD HL,VideoRamText
    CALL DrawText
    POP HL
    CALL DrawText
    LD HL,KilobytesText
    CALL ShowMainMemory

    ; The video RAM's address goes back to 0.
    XOR A
    .else
    LD HL,112
    LD A,116
    CALL SetPosition
    LD HL,MainRamText
    CALL DrawText
    POP HL
    ADD HL,HL                           ; times 16
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    CALL NumberToText
    CALL DrawText
    LD HL,KilobytesText
    CALL DrawText
    ; The video RAM's address goes back to 0.
    XOR A
    .endif
    OUT [VdpControl],A
    OUT [VdpControl],A
    OUT [VdpControl],A
    LD A,$80 | 14
    OUT [VdpControl],A

    ; A password has 1, 2 and 3 in the registers after its mark.
    CALL SelectTextBlock
    CALL ReadFirstClock
    JR Z,ShowTitleText
    DEC A
    RET NZ
    CALL ReadNextClock
    CP 1
    RET NZ
    CALL ReadNextClock
    CP 2
    RET NZ
    CALL ReadNextClock
    CP 3
    RET NZ
    LD B,8
    CALL ReadNextClock
    JR Z,CheckKeys                      ; no key when the password was set
    XOR A
    OUT [KeyCartridge],A
    IN A,[KeyCartridge]
    CP KEY_CARTRIDGE_HERE
    JR NZ,CheckKeys

    ; The right key opens the machine.
    PUSH BC
    CALL ReadKeyCartridge
    POP BC
    CALL ReadClockWord
    RST $20
    RET Z
    JR AskPassword

    ; So do the GRAPH and STOP keys together.
    CheckKeys:
    LD A,6
    CALL ReadKeyRow
    AND %100
    JR NZ,AskPassword
    LD A,7
    CALL ReadKeyRow
    AND %10000
    RET Z
    AskPassword:
    LD HL,50
    .if MODEL < MODEL_FSA1WX
    LD A,208
    .else
    LD A,144
    .endif
    CALL SetPosition
    LD HL,PasswordText
    CALL DrawText
    LD B,8
    CALL ReadNextClock
    DEC A
    Locked:
    JR Z,Locked                         ; only the key opens it
    ReadPassword:
    LD HL,LineBuffer
    LD B,$FF
    NextKey:
    CALL CharacterIn
    CP CHAR_RETURN
    JR Z,CheckPassword
    LD [HL],A
    INC HL
    DJNZ NextKey
    CheckPassword:
    LD A,$FF
    SUB B
    CALL SumLineBuffer
    LD B,4
    CALL ReadClockWord
    RST $20
    RET Z
    JR ReadPassword
    ShowTitleText:
    LD HL,200
    .if MODEL < MODEL_FSA1WX
    LD A,L
    .else
    LD A,136
    .endif
    CALL SetPosition
    NextTitleCharacter:
    CALL ReadNextClockByte
    RET Z
    CALL DrawWideCharacter
    LD A,B
    CP 13
    JR C,NextTitleCharacter
    JP CharacterIn                      ; a full title waits for a key
.endproc

.if MODEL >= MODEL_FSA1WX
;; Sets where <DrawText> goes on.
;; In: HL = X, A = Y
;; Keeps: AF, BC, DE, HL
.proc SetPosition
    LD [PixelAddress],HL
    LD [PixelMask],A
    RET
.endproc
.endif

;; Draws a text on screen 6 with <DrawWideCharacter>.
;; In: HL = the text, ending in 0
;; Out: HL = the address after it, A = 0
;; Keeps: BC, DE
.proc DrawText
    LD A,[HL]
    INC HL
    OR A
    RET Z
    CALL DrawWideCharacter
    JR DrawText
.endproc

;; What asks for the password.
PasswordText:
    .byte "Password:", 0

.if MODEL < MODEL_FSA1WX
;; Nothing uses this one.
UnusedVideoText:
    .byte "VRAM:", 0

;; The size of a video RAM of 128K.
Text128:
    .byte "128", 0

;; The size of a video RAM of 64K.
Text64:
    .byte " 64", 0
.else
;; Before the size of the RAM.
MainRamText:
    .byte "Main RAM:", 0
.endif

;; After a size.
KilobytesText:
    .byte "Kbytes", 0

.if MODEL < MODEL_FSA1WX
;; Reads the last byte of 128K of video RAM.
;; Out: A = the byte
.proc ReadLastVideoByte
    .byte $F6                           ; OR n: clears carry and skips the next byte
.endproc

;; Writes the last byte of 128K of video RAM.
;; In: A = the byte
;; Out: A = the byte
.proc WriteLastVideoByte
    SCF
    PUSH AF
    LD A,7
    OUT [VdpControl],A
    LD A,$80 | 14
    OUT [VdpControl],A
    LD A,$FF
    OUT [VdpControl],A
    POP AF
    PUSH AF
    LD A,$7F
    JR C,SetHighByte
    LD A,$3F
    SetHighByte:
    OUT [VdpControl],A
    EX [SP],HL
    EX [SP],HL
    POP AF
    JR C,Write
    IN A,[VdpData]
    RET
    Write:
    OUT [VdpData],A
    RET
.endproc
.else
;; Writes a number in decimal digits, without zeros at its left, to <LineBuffer>.
;; In: HL = the number
;; Out: HL = <LineBuffer>, whose text ends in 0
.proc NumberToText
    LD IX,LineBuffer

    ; Bit 0 of C is set after the first digit that isn't 0.
    LD C,0
    LD DE,-10000 & $FFFF                ; the ten thousands
    CALL AddDigit
    LD DE,-1000 & $FFFF
    CALL AddDigit
    LD DE,-100 & $FFFF
    CALL AddDigit
    LD DE,-10 & $FFFF
    CALL AddDigit
    LD A,L
    ADD A,'0'
    LD [IX],A
    LD [IX+1],0
    LD HL,LineBuffer
    RET
    ;; Writes a digit unless it is a 0 at the left.
    ;; In: HL = the number, DE = the digit's value, below 0, IX = where to, C = as above
    ;; Out: HL = the number without it, IX = the place after it
    AddDigit:
    LD A,$FF
    Subtract:
    ADD HL,DE
    INC A
    JR C,Subtract
    SBC HL,DE
    BIT 0,C
    JR NZ,Store
    AND A
    RET Z
    SET 0,C
    Store:
    ADD A,'0'
    LD [IX],A
    INC IX
    RET
.endproc
.endif

;; Gets the key cartridge's number, as a checksum.
;; Out: DE = the checksum
.proc ReadKeyCartridge
    IN A,[KeyCartridge]
    LD L,A
    IN A,[KeyCartridge]
    LD H,A
    LD [LineBuffer],HL
    LD A,2
.endproc

;; Works out the checksum of a password in <LineBuffer>.
;; In: A = its length
;; Out: DE = the checksum
.proc SumLineBuffer
    LD HL,LineBuffer
.endproc

;; Works out a text's checksum: the remainder of its bits, with 16 zeros after them, by x^16 + x^15 + x^2 + 1.
;; In: HL = the text, A = its length
;; Out: DE = the checksum, 0 for no text
.proc GetChecksum
    LD DE,0
    LD C,A
    OR A
    RET Z
    SCF
    NextPart:
    PUSH AF
    NextByte:
    LD B,8
    NextBit:
    POP AF
    PUSH AF
    JR NC,Shift

    ; The text's bits come in at DE's right end; HL's byte turns around whole.
    RLC [HL]
    Shift:
    RL E
    RL D
    JR NC,BitDone
    LD A,D
    XOR >$8005
    LD D,A
    LD A,E
    XOR <$8005
    LD E,A
    BitDone:
    DJNZ NextBit
    INC HL
    DEC C
    JR NZ,NextByte
    POP AF
    RET NC
    OR A
    LD C,2                              ; the 16 zeros
    JR NextPart
.endproc
