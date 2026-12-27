; retrocore: style=strict

;; The statements and functions for the MSX's hardware: time, joysticks, the screen, sprites and video memory. After
;; them are those that only a disk's ROM has.

;; The TIME function: gives the count of the screen's interrupts.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the count, HL = the text after the token
.proc TimeFunction
    RST $10                             ; GetNextCharacter
    PUSH HL
    LD HL,[TickCount]
    CALL UnsignedToSingle
    POP HL
    RET
.endproc

;; The CSRLIN function: gives the cursor's row, from 0.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the row, HL = the text after the token
.proc CsrlinFunction
    RST $10                             ; GetNextCharacter
    PUSH HL
    LD A,[CursorRow]
    JR PlayFunction::LessOne
.endproc

;; The TIME statement: sets the count of the screen's interrupts.
;; In: HL = the text after TIME
.proc TimeStatement
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    CALL EvaluateAddress
    LD [TickCount],DE
    RET
.endproc

;; The PLAY function: tells whether a voice, 1 to 3, or any, 0, is playing.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = -1 or 0, HL = the text after the ")"
;; Entry: LessOne = for <CsrlinFunction>, gives A less 1, with the text on the stack
;; Errors: Illegal function call for a voice over 3
.proc PlayFunction
    RST $10                             ; GetNextCharacter
    LD A,3
    CALL ReadNumberInParentheses
    PUSH HL
    LD A,[MusicPlaying]
    DEC E
    JP M,AnyVoice
    NextVoice:
    RRCA
    DEC E
    JP P,NextVoice
    LD A,0
    JR NC,Finish
    LessOne:
    DEC A
    Finish:
    CALL ByteToInteger
    POP HL
    RET
    AnyVoice:
    AND %111
    JR Z,Finish
    LD A,$FF
    JR Finish
.endproc

;; The STICK function: gives the direction of the cursor keys or a joystick.
;;
;; In: Accumulator = 0 for the keys, 1 or 2 for a joystick
;; Out: Accumulator = 1 for up to 8 for up and left, or 0
;; Errors: Illegal function call for any other
.proc StickFunction
    CALL ConvertToByte
    CP 3
    JR NC,StrigFunction::Check
    CALL Bios::JoystickDirection
    JR PdlFunction::ByteResult
.endproc

;; The STRIG function: tells whether the space bar or a joystick's trigger is pressed.
;;
;; In: Accumulator = 0 for the space bar, 1 to 4 for a trigger
;; Out: Accumulator = -1 or 0
;; Entry: Check = reports an error with carry clear, else reads the trigger, SignedResult = gives A as a signed number
;; Errors: Illegal function call for any other
.proc StrigFunction
    CALL ConvertToByte
    CP 5
    Check:
    JP NC,IllegalFunctionCall
    CALL Bios::JoystickButton
    SignedResult:
    JP ByteToInteger
.endproc

;; The PDL function: gives a paddle's place, 0 to 255.
;;
;; In: Accumulator = the paddle, 1 to 12
;; Entry: ByteResult = gives A as the result
;; Errors: Illegal function call for any other
.proc PdlFunction
    CALL ConvertToByte
    DEC A
    CP 12
    JR NC,StrigFunction::Check
    INC A
    CALL Bios::Paddle
    ByteResult:
    JP ReturnByte
.endproc

;; The PAD function: gives the state of a touch pad, and in an MSX2 and after of the light pen or a mouse.
;;
;; In: Accumulator = 0 to 3 for the first pad, 4 to 7 for the second: whether it is touched, X, Y, or its switch; in an
;;   MSX2 and after also 8 to 11 for the light pen, which gives 0 in a turbo R, and 12 to 19 for the mice
;; Out: Accumulator = X or Y, 0 to 255, or for a mouse with a sign; or -1 or 0
;; Errors: Illegal function call for any other
.proc PadFunction
    CALL ConvertToByte
    .if MODEL < MODEL_NMS8250
    CP 8
    .else
    CP 20
    .endif
    JR NC,StrigFunction::Check
    PUSH AF
    CALL Bios::TouchPad
    LD B,A
    POP AF
    .if MODEL < MODEL_NMS8250
    AND $03
    DEC A
    .else
    CALL ClassifyPad
    .endif
    CP 2
    LD A,B
    JR C,PdlFunction::ByteResult        ; X or Y
    JR StrigFunction::SignedResult
.endproc

.if MODEL < MODEL_NMS8250
;; The COLOR statement: sets the colors of the text, the background and the border.
;;
;; In: HL = the text after COLOR, A = its character
;; Errors: Syntax error, Illegal function call for a color over 15
.proc ColorStatement
    LD BC,IllegalFunctionCall           ; where a color over 15 returns
    PUSH BC
    LD DE,[ForegroundColor]             ; E = the text's, D = the background's
    PUSH DE
    CP ','
    JR Z,ReadBackground
    CALL EvaluateByte
    POP DE
    CP 16
    RET NC
    LD E,A
    PUSH DE
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,SetColors
    ReadBackground:
    RST $08                             ; CheckNextCharacter
    .byte ','
    JR Z,SetColors
    CP ','
    JR Z,ReadBorder
    CALL EvaluateByte
    POP DE
    CP 16
    RET NC
    LD D,A
    PUSH DE
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,SetColors
    ReadBorder:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    POP DE
    CP 16
    RET NC
    LD [BorderColor],A
    PUSH DE
    SetColors:
    POP DE
    POP AF
    PUSH HL
    EX DE,HL
    LD [ForegroundColor],HL
    LD A,L
    LD [DrawColor],A
    CALL Bios::SetColors
    POP HL
    RET
.endproc

;; The SCREEN statement: sets the mode, the sprites' size, the keys' click, the cassette's speed and the kind of
;; printer.
;;
;; In: HL = the text after SCREEN, A = its character
;; Errors: Syntax error, Illegal function call
.proc ScreenStatement
    CALL HookScreenStatement
    CP ','
    JR Z,ReadSpriteSize
    CALL EvaluateByte
    CP 4
    JP NC,IllegalFunctionCall
    PUSH HL
    CALL Bios::SetScreenMode
    LD A,[LineLength]
    LD E,A
    CALL FindLastZone
    POP HL
    DEC HL
    RST $10                             ; GetNextCharacter
    RET Z
    ReadSpriteSize:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','
    JR Z,ReadKeyClick
    CALL EvaluateByte
    CP 4
    JP NC,IllegalFunctionCall
    LD A,[VdpRegister1]
    AND %11111100
    OR E
    LD [VdpRegister1],A
    PUSH HL
    CALL Bios::ClearSprites
    POP HL
    DEC HL
    RST $10                             ; GetNextCharacter
    RET Z
    ReadKeyClick:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','
    JR Z,ReadSpeed
    CALL EvaluateByte
    LD [KeyClickEnabled],A
    DEC HL
    RST $10                             ; GetNextCharacter
    RET Z
    ReadSpeed:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','
    JR Z,ReadPrinter
    CALL ReadTapeSpeed
    DEC HL
    RST $10                             ; GetNextCharacter
    RET Z
    ReadPrinter:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte                   ; not 0 for a printer that isn't an MSX one
    LD [PlainPrinter],A
    RET
.endproc
.else
.include "Msx2Statements.asm"
.endif

;; Reads the cassette's speed and sets it.
;;
;; In: HL = the text: 1 for 1200 baud, 2 for 2400
;; Out: HL = the text after it
;; Errors: Illegal function call for any other
.proc ReadTapeSpeed
    CALL EvaluateByte
    DEC A
    CP 2
    JP NC,IllegalFunctionCall
    PUSH HL
    LD BC,5
    AND A
    LD HL,Baud1200
    JR Z,CopyTimes
    ADD HL,BC
    CopyTimes:
    LD DE,CassetteZero
    LDIR
    POP HL
    RET
.endproc

;; The SPRITE$ statement, which sets a sprite's pattern, and SPRITE ON, OFF and STOP.
;;
;; In: HL = the text after SPRITE, A = its character
;; Errors: Syntax error, Type mismatch, Illegal function call on screen 0
.proc SpriteStatement
    CP '$'
    JP NZ,SpriteTrapStatement
    LD A,[ScreenMode]
    AND A
    JP Z,IllegalFunctionCall
    CALL ReadSpriteNumber::AfterToken
    PUSH DE
    CALL EvaluateAfterEqual
    EX [SP],HL
    PUSH HL
    CALL FreeStringOperand
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]

    ; A string shorter than the pattern: clear the pattern first.
    CALL Bios::SpriteSize
    LD C,A
    LD B,0
    DEC HL
    DEC HL
    DEC A
    CP [HL]
    LD A,[HL]
    JR C,CopyPattern
    POP HL
    PUSH HL
    PUSH AF
    XOR A
    .if MODEL < MODEL_NMS8250
    CALL Bios::FillVram
    .else
    CALL Bios::FillFullVram
    .endif
    POP AF
    AND A
    LD C,A
    LD B,0
    CopyPattern:
    EX DE,HL
    POP DE
    CALL NZ,Bios::CopyToVram
    POP HL
    RET
.endproc

;; The SPRITE$ function: gives a sprite's pattern.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the string, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call
.proc SpriteStringFunction
    CALL ReadSpriteNumber
    PUSH HL
    PUSH DE
    CALL Bios::SpriteSize
    LD C,A
    LD B,0
    PUSH BC
    CALL ReserveString
    LD HL,[NewDescriptor+1]
    EX DE,HL
    POP BC
    POP HL
    CALL Bios::CopyFromVram
    JP MakeTemporary
.endproc

;; Reads the number of a sprite's pattern, and finds it.
;;
;; In: HL = the text, at SPRITE's token
;; Out: DE = the pattern's address in video memory, HL = the text after the ")"
;; Entry: AfterToken = for the text after the token
;; Errors: Syntax error, Illegal function call
.proc ReadSpriteNumber
    RST $10                             ; GetNextCharacter
    AfterToken:
    RST $08                             ; CheckNextCharacter
    .byte '$'
    LD A,$FF
    CALL ReadNumberInParentheses
    PUSH HL
    LD A,E
    CALL Bios::SpritePatternAddress
    EX DE,HL
    POP HL
    RET
.endproc

;; The PUT SPRITE statement: sets a sprite's place, color and pattern.
;;
;; In: HL = the text, at SPRITE's token, B = $80 for PUT, 0 for GET
;; Errors: Syntax error, Illegal function call for GET, screen 0, a sprite over 31, a color over 15, or over 127 on the
;;   screens from 4 up, or a pattern that isn't there
.proc PutSpriteStatement
    DEC B
    JP M,IllegalFunctionCall            ; GET
    .if MODEL < MODEL_NMS8250
    LD A,[ScreenMode]
    .else
    JP CheckSpriteScreen
    HaveScreen:
    .endif
    AND A
    JP Z,IllegalFunctionCall
    RST $10                             ; GetNextCharacter
    CALL EvaluateByte
    CP 32
    JP NC,IllegalFunctionCall
    PUSH HL
    CALL Bios::SpriteAddress
    EX [SP],HL
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','
    JR Z,ReadColor
    CALL ReadFirstPoint
    EX [SP],HL
    LD A,E
    CALL Bios::WriteVram
    LD A,B                              ; a negative X?
    ADD A,A
    LD A,C
    LD B,0
    JR NC,StoreX

    ; Add 32, and set the bit that shows the sprite 32 to the left.
    ADD A,32
    LD B,$80
    StoreX:
    INC HL
    CALL Bios::WriteVram
    INC HL
    INC HL
    CALL Bios::ReadVram
    AND $0F
    OR B
    CALL Bios::WriteVram
    DEC HL
    DEC HL
    DEC HL
    EX [SP],HL
    DEC HL
    RST $10                             ; GetNextCharacter
    POP BC
    RET Z
    PUSH BC
    ReadColor:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP ','
    JR Z,ReadPattern
    CALL EvaluateByte
    CP 16
    JP NC,IllegalFunctionCall
    EX [SP],HL
    INC HL
    INC HL
    INC HL
    CALL Bios::ReadVram
    AND $80
    OR E
    CALL Bios::WriteVram
    DEC HL
    DEC HL
    DEC HL
    EX [SP],HL
    DEC HL
    RST $10                             ; GetNextCharacter
    POP BC
    RET Z
    PUSH BC
    ReadPattern:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    CALL Bios::SpriteSize
    LD A,E
    JR NC,StorePattern                  ; a small sprite
    CP 64
    JP NC,IllegalFunctionCall
    ADD A,A
    ADD A,A
    StorePattern:
    EX [SP],HL
    INC HL
    INC HL
    CALL Bios::WriteVram
    POP HL
    RET
.endproc

.if MODEL < MODEL_NMS8250
;; The VDP statement: writes to a register of the video chip.
;;
;; In: HL = the text, at the "("
;; Errors: Syntax error, Illegal function call for a register over 7
.proc VdpStatement
    LD A,7
    CALL ReadNumberInParentheses
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    CALL EvaluateByte
    POP BC
    LD B,A
    JP Bios::WriteVdp
.endproc

;; The VDP function: gives what was written to a register of the video chip, or for 8 its status.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the value, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call for a register over 8
.proc VdpFunction
    RST $10                             ; GetNextCharacter
    LD A,8
    CALL ReadNumberInParentheses
    PUSH HL
    LD D,0
    LD HL,VdpRegister0
    ADD HL,DE
    LD A,[HL]
    CALL ReturnByte
    POP HL
    RET
.endproc

;; The BASE statement: sets where a table of the video chip is.
;;
;; In: HL = the text, at the "("
;; Errors: Syntax error, Illegal function call for a table over 19 or an address the chip can't use for it
.proc BaseStatement
    LD A,19
    CALL ReadNumberInParentheses
    LD D,0
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    CALL EvaluateExpression
    EX [SP],HL
    PUSH HL
    CALL GetVramAddress
    LD C,L
    LD B,H
    POP HL
    LD A,L
    PUSH AF
    ADD HL,HL
    EX DE,HL
    LD HL,BaseMasks
    ADD HL,DE
    LD A,C
    AND [HL]
    JR NZ,CheckBits
    INC HL
    LD A,B
    AND [HL]
    CheckBits:
    JP NZ,IllegalFunctionCall
    LD HL,Screen0Names
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B

    ; Is it a table of the screen that is shown?
    POP AF
    LD E,$FF
    NextMode:
    INC E
    SUB 5
    JR NC,NextMode
    LD A,[ScreenMode]
    CP E
    CALL Z,SetScreenAgain
    POP HL
    RET
.endproc

;; Sets the video chip up again for the screen's mode, after a change of its tables.
;;
;; The BIOS's routine is one too far for modes 1 and 2: mode 1 is set up as mode 2, and mode 2 as mode 3.
;;
;; In: A = the mode
.proc SetScreenAgain
    DEC A
    JP M,Bios::SetScreen0
    JP Z,Bios::SetScreen2
    JP Bios::SetScreen3
.endproc

;; For each of the four modes, the bits that must be 0 in the addresses of the names, colors, patterns, sprites and
;; sprites' patterns.
BaseMasks:
    .word $03FF, $003F, $07FF, $007F, $07FF ; screen 0
    .word $03FF, $003F, $07FF, $007F, $07FF ; screen 1
    .word $03FF, $1FFF, $1FFF, $007F, $07FF ; screen 2
    .word $03FF, $003F, $07FF, $007F, $07FF ; screen 3

;; The BASE function: gives where a table of the video chip is.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the address, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call for a table over 19
.proc BaseFunction
    RST $10                             ; GetNextCharacter
    LD A,19
    CALL ReadNumberInParentheses
    PUSH HL
    LD D,0
    LD HL,Screen0Names
    ADD HL,DE
    ADD HL,DE
    LD A,[HL]                           ; HL = the address
    INC HL
    LD H,[HL]
    LD L,A
    CALL UnsignedToSingle
    POP HL
    RET
.endproc

;; The VPOKE statement: writes a byte to video memory.
;;
;; In: HL = the text after VPOKE
;; Errors: Syntax error, Illegal function call
.proc VpokeStatement
    CALL EvaluateExpression
    PUSH HL
    CALL GetVramAddress
    EX [SP],HL
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    EX [SP],HL
    CALL Bios::WriteVram
    POP HL
    RET
.endproc

;; The VPEEK function: gives a byte of video memory.
;;
;; In: Accumulator = the address
;; Out: Accumulator = the byte
;; Errors: Illegal function call
.proc VpeekFunction
    CALL GetVramAddress
    CALL Bios::ReadVram
    JP ReturnByte
.endproc
.else
.include "Msx2Video.asm"
.endif

;; Gives the number in the <Accumulator> as an address in video memory.
;;
;; Out: HL = the address
;; Errors: Illegal function call for $4000 or more
.proc GetVramAddress
    CALL CintFunction
    LD DE,$4000
    RST $20                             ; CompareHlDe
    RET C
    JR RejectCall
.endproc

;; Reads a number in parentheses.
;;
;; In: HL = the text, A = the largest number allowed
;; Out: A, E = the number, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call
.proc ReadNumberInParentheses
    PUSH AF
    RST $08                             ; CheckNextCharacter
    .byte '('
    CALL EvaluateByte
    POP AF
    CP E
    JR C,RejectCall
    RST $08                             ; CheckNextCharacter
    .byte ')'
    LD A,E
    RET
.endproc

;; The DSKO$ statement, for a disk's ROM. This and those after it are an Illegal function call without one, but for
;; <SetStatement> and <CopyStatement> in an MSX2 and after.
.proc DskoStatement
    CALL HookDskoStatement
    JR RejectCall
.endproc

;; The SET statement, for a disk's ROM, or in an MSX2 and after for the extension ROM.
.proc SetStatement
    .if MODEL < MODEL_NMS8250
    CALL HookSetStatement
    .else
    JP CallSetStatement
    .endif
    JR RejectCall
.endproc

;; The NAME statement, for a disk's ROM.
.proc NameStatement
    CALL HookNameStatement
    JR RejectCall
.endproc

;; The KILL statement, for a disk's ROM.
.proc KillStatement
    CALL HookKillStatement
    JR RejectCall
.endproc

;; The IPL statement, for a disk's ROM.
.proc IplStatement
    CALL HookIplStatement
    JR RejectCall
.endproc

;; The COPY statement, for a disk's ROM, or in an MSX2 and after for the extension ROM too.
.proc CopyStatement
    .if MODEL < MODEL_NMS8250
    CALL HookCopyStatement
    .else
    JP CallCopyStatement
    .endif
    JR RejectCall
.endproc

;; The CMD statement, for a disk's ROM.
.proc CmdStatement
    CALL HookCmdStatement
    JR RejectCall
.endproc

;; The DSKF function, for a disk's ROM.
.proc DskfFunction
    CALL HookDskfFunction
    JR RejectCall
.endproc

;; The DSKI$ function, for a disk's ROM.
.proc DskiFunction
    CALL HookDskiFunction
    JR RejectCall
.endproc

;; The ATTR$ function, for a disk's ROM.
.proc AttributeFunction
    CALL HookAttrFunction
    JR RejectCall
.endproc

;; The LSET statement, for a disk's ROM.
.proc LsetStatement
    CALL HookLsetStatement
    JR RejectCall
.endproc

;; The RSET statement, for a disk's ROM.
.proc RsetStatement
    CALL HookRsetStatement
    JR RejectCall
.endproc

;; The FIELD statement, for a disk's ROM.
.proc FieldStatement
    CALL HookFieldStatement
    JR RejectCall
.endproc

;; The MKI$ function, for a disk's ROM.
.proc MkiFunction
    CALL HookMkiFunction
    JR RejectCall
.endproc

;; The MKS$ function, for a disk's ROM.
.proc MksFunction
    CALL HookMksFunction
    JR RejectCall
.endproc

;; The MKD$ function, for a disk's ROM.
.proc MkdFunction
    CALL HookMkdFunction
    JR RejectCall
.endproc

;; The CVI function, for a disk's ROM.
.proc CviFunction
    CALL HookCviFunction
    JR RejectCall
.endproc

;; The CVS function, for a disk's ROM.
.proc CvsFunction
    CALL HookCvsFunction
    JR RejectCall
.endproc

;; The CVD function, for a disk's ROM.
.proc CvdFunction
    CALL HookCvdFunction
.endproc

;; Reports Illegal function call.
.proc RejectCall
    JP IllegalFunctionCall
.endproc
