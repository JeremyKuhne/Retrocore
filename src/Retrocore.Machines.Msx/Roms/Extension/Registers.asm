; retrocore: style=strict

;; The video chip's registers, with their copies in the work area, and what the screen's mode is.

;; Sets <FunctionKeysShown>, and asks what <CheckTextScreen> does.
;; In: A = $FF for shown, 0 for not
;; Out: carry = set for a text screen
;; Keeps: BC, DE, HL
.proc SetKeysShown
    LD [FunctionKeysShown],A
.endproc

;; Asks whether the screen is a text one.
;; Out: carry = set for screens 0 and 1, zero = set for screen 2, A = the mode
;; Keeps: BC, DE, HL
.proc CheckTextScreen
    LD A,[ScreenMode]
    CP 2
    RET
.endproc

;; Asks whether the screen's mode is one of the MSX2's, 4 and up.
;; Out: carry = set for screens 0 to 3, zero = set for screen 4, A = the mode
;; Keeps: BC, DE, HL
.proc CheckNewScreen
    LD A,[ScreenMode]
    CP 4
    RET
.endproc

;; Asks whether the screen's mode is one of the V9938's bitmaps, 5 and up.
;; Out: carry = set for screens 0 to 4, A = the mode
;; Keeps: BC, DE, HL
.proc CheckBitmapScreen
    LD A,[ScreenMode]
    CP 5
    RET
.endproc

;; Turns the picture and the video chip's interrupt on, at the start of the vertical blank.
.proc ScreenOn
    CALL WaitFrame
    LD A,[VdpRegister1]
    OR %01100000
    JR ScreenOff::WriteRegister1
.endproc

;; Turns the picture off, at the start of the vertical blank. The video chip's interrupt stays as it is.
.proc ScreenOff
    CALL WaitFrame
    LD A,[VdpRegister1]
    AND %00111111
    ;; Writes register 1.
    ;; In: A = the byte
    WriteRegister1:
    .if MODEL < MODEL_FSA1WX
    LD B,A
    LD C,1
    .else
    LD C,1
    ;; Writes a register, as <WriteVdp>.
    ;; In: A = the byte, C = the register
    WriteFromA:
    LD B,A
    .endif
.endproc

;; Writes a register of the video chip, and keeps what it holds from <VdpRegister0> or <VdpRegister8> on, or in an MSX2+
;; and after from <VdpRegister25> on.
;;
;; Bit 0 of register 0, the external picture, also sets the synchronizing in register 9 and the television's port.
;; In: B = the byte, C = the register
;; Keeps: BC, DE, HL
.proc WriteVdp
    LD A,I                              ; parity = set while interrupts are on
    PUSH AF
    PUSH HL
    LD A,C
    AND A
    JR NZ,Write
    LD A,B
    LD HL,VdpRegister0

    ; Is it a change of register 0's bit 0?
    XOR [HL]
    AND 1
    JR Z,Write

    ; Bits 4 and 5 of register 9 get %01 for an external picture, and %00 without it.
    LD HL,VdpRegister8+1
    LD A,[HL]
    AND %11001111
    LD [HL],A
    LD A,B
    AND 1
    RRCA
    RRCA
    RRCA
    RRCA
    OR [HL]
    PUSH BC
    LD B,A
    LD C,9

    ; Bits 6 and 7 of <PictureOut> are these two turned over.
    LD HL,PictureControl
    LD A,[HL]
    AND %00111111
    LD [HL],A
    LD A,B
    RLCA
    RLCA
    CPL
    AND %11000000
    OR [HL]
    OUT [PictureOut],A
    LD [HL],A
    CALL WriteVdp
    POP BC
    Write:
    LD A,B
    DI
    OUT [VdpControl],A
    LD A,C
    OR $80
    OUT [VdpControl],A
    PUSH BC
    PUSH DE
    LD D,B

    ; Keep the byte: registers 0 to 7, 8 to 23, and in an MSX2+ and after 25 to 27.
    LD A,C
    LD B,0
    CP 8
    .if MODEL < MODEL_FSA1WX
    JR NC,NewRegister
    LD HL,VdpRegister0
    JR Keep
    NewRegister:
    CP 24
    JR NC,Return
    LD HL,VdpRegister8 - 8
    Keep:
    ADD HL,BC
    LD [HL],D
    .else
    LD HL,VdpRegister0
    JR C,Keep
    CP 24
    LD HL,VdpRegister8 - 8
    JR C,Keep
    JR Z,Kept
    CP 28
    JR NC,Kept
    LD HL,VdpRegister25 - 25
    Keep:
    ADD HL,BC
    LD [HL],D
    Kept:
    CALL MirrorVdpMode
    .endif
    Return:
    POP DE
    POP BC
    POP HL
    POP AF
    RET PO                              ; interrupts were off
    EI
    RET
.endproc

.if MODEL >= MODEL_FSA1WX

;; Writes the video chip's mode to <VdpModeMirror>: bits 1 to 3 of register 0 in bits 0 to 2, bits 3 and 4 of register 1
;; and bit 5 of register 8 in their own places, and bits 3 and 4 of register 25 in bits 6 and 7.
;; Out: A = the byte; C is changed
;; Keeps: B, DE, HL
.proc MirrorVdpMode
    LD A,[VdpRegister0]
    AND %1110
    RRCA
    LD C,A
    LD A,[VdpRegister1]
    AND %11000
    OR C
    LD C,A
    LD A,[VdpRegister8]
    AND %100000
    OR C
    LD C,A
    LD A,[VdpRegister25]
    AND %11000
    RLCA
    RLCA
    RLCA
    OR C
    OUT [VdpModeMirror],A
    RET
.endproc
.endif

;; Shows the page <DisplayPage>, and draws on the page <ActivePage> from here on: sets the registers for the mode again.
;; Out: A = the screen mode
;; Keeps: BC, DE, HL
.proc SetPage
    LD A,[ScreenMode]
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    DI
    LD HL,SetScreenRoutines
    CALL GoByMode
    JR WriteAllRegisters::Return
.endproc

;; What sets the registers for each mode, 0 to 8.
SetScreenRoutines:
    .word SetScreen0, SetScreen1, SetScreen2, SetScreen3, SetScreen4
    .word SetScreen5, SetScreen6, SetScreen7, SetScreen8

;; Writes the registers 0 to 23, and the V9958's 25 to 27, from their copies, and waits for the start of the vertical
;; blank first. Interrupts are on when it returns.
;; Keeps: AF, BC, DE, HL
.proc WriteAllRegisters
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    DI

    ; Register 17 is where <VdpIndirect> writes, one register after the other from 0 on.
    XOR A
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    CALL WaitFrame
    .if MODEL < MODEL_FSA1WX
    LD HL,VdpRegister0
    LD B,8
    NextOldRegister:
    LD A,[HL]
    INC HL
    OUT [VdpIndirect],A
    DJNZ NextOldRegister
    LD HL,VdpRegister8
    LD B,16
    NextNewRegister:
    LD A,[HL]
    INC HL
    OUT [VdpIndirect],A
    DJNZ NextNewRegister
    EI
    .else
    LD C,VdpIndirect
    LD HL,VdpRegister0
    LD B,8
    OTIR
    LD HL,VdpRegister8
    LD B,16
    OTIR

    ; Registers 25 to 27.
    LD A,25
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    LD HL,VdpRegister25
    LD B,3
    OTIR
    EI
    CALL MirrorVdpMode
    .endif
    ;; Ends <SetPage> too.
    Return:
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc
