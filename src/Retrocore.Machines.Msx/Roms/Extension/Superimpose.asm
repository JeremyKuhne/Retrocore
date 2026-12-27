; retrocore: style=strict

;; `SET VIDEO` and `COPY SCREEN`, for the picture of a television or a video recorder with the computer's.

;; Runs `SET VIDEO`.
;; In: HL = the text at A
.proc SetVideoStatement
    CP ','
    JR Z,GetHalfBrightness
    RST $28
    CP 3 + 1
    JR NC,CheckVoice
    AND A
    JR Z,HaveMode
    CP 1
    JR Z,HaveMode
    LD E,0
    DEC A

    ; Mode 1 is the computer's picture synchronized from outside; 2 mixes both and 3 shows the other one, and color 0 is
    ; seen through except in mode 1.
    HaveMode:
    PUSH DE
    RRCA
    RRCA
    LD D,A
    RRCA
    RRCA
    LD E,A
    LD A,[VdpRegister8 + 1]
    AND %11001111
    OR E
    LD C,9
    CALL WriteRegister7::WriteRegister
    LD A,D
    XOR %11000000
    LD E,A
    LD A,%00111111
    CALL ChangePictureControl
    POP DE
    LD A,E
    RRCA
    RRCA
    RRCA
    LD E,A
    LD A,[VdpRegister8]
    AND %11011111
    OR E
    CALL WriteRegister7::WriteRegister8
    DEC HL
    RST $10
    RET Z
    GetHalfBrightness:
    RST $08
    .byte ','
    CP ','
    JR Z,GetColorBus
    CALL EvaluateSwitch
    LD A,%11011111
    CALL ChangePictureControl
    DEC HL
    RST $10
    RET Z
    GetColorBus:
    RST $08
    .byte ','
    CP ','
    JR Z,GetSync
    CALL EvaluateSwitch
    RRC E
    LD A,[VdpRegister8]
    AND %11101111
    OR E
    CALL WriteRegister7::WriteRegister8
    DEC HL
    RST $10
    RET Z
    GetSync:
    RST $08
    .byte ','
    CP ','
    JR Z,GetVoice
    CALL EvaluateSwitch
    RLCA
    RLCA
    RLCA
    LD E,A
    LD A,%11110111
    CALL ChangePictureControl
    DEC HL
    RST $10
    RET Z
    GetVoice:
    RST $08
    .byte ','
    CP ','
    JR Z,GetVideoInput
    .if MODEL < MODEL_FSA1WX
    CALL EvaluateVoice
    .else
    RST $28
    CP 4
    .endif
    CheckVoice:
    JP NC,IllegalFunctionCall
    CPL
    AND %11
    LD E,A
    LD A,%11111100
    CALL ChangePictureControl
    DEC HL
    RST $10
    RET Z
    GetVideoInput:
    RST $08
    .byte ','
    CP ','
    JR Z,GetAvControl
    CALL EvaluateSwitch
    RLCA
    RLCA
    LD E,A
    LD A,%11111011
    CALL ChangePictureControl
    DEC HL
    RST $10
    RET Z
    GetAvControl:
    RST $08
    .byte ','
    CALL EvaluateSwitch
    RRC E
    LD A,%11101111
    ;; Changes <PictureControl> and what it stands for.
    ;; In: A = the bits that stay, E = the ones to set
    ;; Keeps: BC, DE, HL
    ChangePictureControl:
    PUSH HL
    LD HL,PictureControl
    AND [HL]
    OR E
    LD [HL],A
    OUT [PictureOut],A
    POP HL
    RET
.endproc

;; Evaluates 0 or 1.
;; Out: A = the number, E = 0 or $20, zero = set for 0, HL = the text after it
;; Errors: another number: illegal function call
.proc EvaluateSwitch
    RST $28
    CP 2
    JR NC,SetVideoStatement::CheckVoice
    AND A
    RET Z
    LD E,$20
    RET
.endproc

;; Runs `COPY SCREEN`: the video chip stores the outside picture. Mode 1 stores both halves of an interlaced one.
;; In: HL = the text at `SCREEN`
.proc CopyScreenStatement
    RST $10
    JR Z,Frame
    CP ','
    JR Z,Frame
    CALL EvaluateSwitch
    DEC A
    JR NZ,Frame
    LD E,0
    .byte $01                           ; LD BC,nn: skips the next two bytes
    Frame:
    LD E,%10                            ; any half will do
    DEC HL
    RST $10
    LD A,$FF                            ; all colors, if no mask follows
    JR Z,HaveMask
    PUSH DE
    RST $08
    .byte ','
    RST $28
    POP DE

    ; Register 7 has a mask for the colors meanwhile.
    HaveMask:
    LD D,A
    LD A,[VdpRegister7]
    PUSH AF
    LD A,D
    CALL WriteRegister7
    CALL WaitPicture
    OR %01000000                        ; digitize, for a frame
    CALL WriteRegister7::WriteRegister
    CALL WaitPicture
    EI
    AND %10111111
    CALL WriteRegister7::WriteRegister
    POP AF
.endproc

;; In: A = the value
.proc WriteRegister7
    LD C,7
    JR WriteRegister
    ;; In: A = the value
    WriteRegister8:
    LD C,8
    ;; In: C = the video chip's register, A = the value
    WriteRegister:
    LD B,A
    JP WriteVdp
.endproc

;; Waits for the end of the bottom border, before a picture's first or second half.
;; In: E = 0 to wait for the second half, 2 for any
;; Out: A = <VdpRegister0>, C = 0
;; Keeps: B, DE, HL
.proc WaitPicture
    LD A,2
    CALL ReadVdpStatus
    AND %01000000
    JR Z,WaitPicture
    WaitEnd:
    LD A,2
    CALL ReadVdpStatus
    BIT 6,A
    JR NZ,WaitEnd

    ; Status bit 1 tells the halves apart.
    OR E
    AND %10
    JR Z,WaitPicture
    LD A,[VdpRegister0]
    LD C,0
    RET
.endproc

.if MODEL < MODEL_FSA1WX
;; Lets the clock run again, and brings a date into the order "MM/DD/YY". A time stays.
;; In: HL = the address after the 8 characters, "YY/MM/DD"
.proc ArrangeDate
    CALL StartClock
    LD BC,-8 & $FFFF
    ADD HL,BC
    LD D,H
    LD E,L
    LD B,[HL]
    INC HL
    LD C,[HL]
    INC HL
    BIT 4,[HL]
    RET NZ
    INC HL
    PUSH BC
    LD BC,5
    LDIR
    POP BC
    INC DE
    EX DE,HL
    LD [HL],B
    INC HL
    LD [HL],C
    RET
.endproc

;; Sets the picture's and the sounds' switches at the start.
;; In: A = what <PictureOut> gets
.proc SetPictureOut
    LD [PictureControl],A
    XOR A
    OUT [PictureMix],A
    LD [PictureMixValue],A
    RET
.endproc

;; Evaluates `SET VIDEO`'s voice: 0 to 3 for the sounds that are mixed in, and 4 times 0 to 3 for a switch that only
;; Philips's computers have.
;; Out: carry = set if it is below 16, A = its low two bits, HL = the text after it
.proc EvaluateVoice
    RST $28
    CP 15 + 1
    RET NC
    PUSH AF
    RRCA
    RRCA
    AND %11
    LD E,A
    LD A,%11111100
    CALL ChangePictureMix
    POP AF
    AND %11
    SCF
    RET
    ;; Changes Philips's own switches.
    ;; In: A = the bits that stay, E = the ones to set
    ;; Keeps: BC, DE, HL
    ChangePictureMix:
    PUSH HL
    LD HL,PictureMixValue
    AND [HL]
    OR E
    LD [HL],A
    OUT [PictureMix],A
    POP HL
    RET
.endproc

;; The registers 0 to 12 of the clock's block 2 for a clock whose contents aren't valid. $FF makes all of block 3 zero.
ClockDefaults:
    .byte $0A, $00, $00, $00, $05, $02, $0F, $04, $04, $03, $01, $00, $02, $FF
.endif
