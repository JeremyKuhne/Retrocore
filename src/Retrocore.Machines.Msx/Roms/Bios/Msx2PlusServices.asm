; retrocore: style=strict

; What an MSX2+ and after add to the screen.

;; Gets the last line that a point may have in screens 5 and up, plus 1, for <ClipPoint>.
;; In: D = 0
;; Out: DE = 212, or 256 with <ScreenFlags>' bit 4 set
;; Keeps: BC, HL
.proc GetScreenLines
    LD A,[ScreenFlags]
    AND $10
    LD E,212
    RET Z
    LD DE,256
    RET
.endproc

;; Gets the current pixel for <SetPixel>, and in screen 10 has the extension ROM draw it.
;; Out: HL = the pixel's address, on a return
.proc GetPixelAddress
    LD HL,[PixelAddress]
    LD A,[VdpRegister25]
    AND $18                             ; both bits are set for screens 10 and 11, which have colors for four pixels
    CP $18
    RET NZ
    LD A,[ScreenFlags]
    AND $20
    RET NZ                              ; screen 11 is drawn on as screen 8
    LD [LogicalOperation],A
    POP HL
    JP SetPixel::InExtension
.endproc

;; Keeps a video chip register's byte, and tells <VdpModeMirror> the mode, for <WriteVdp>.
;; In: HL = the register's place from <VdpRegister0> on; A = the byte; HL before on the stack
.proc MirrorVdpMode
    LD [HL],A
    LD H,A

    ; Register 0's bits 1 to 3 go to bits 0 to 2, register 1's 3 and 4 stay, register 8's 5 stays, and register 25's
    ; 3 and 4 go to 6 and 7.
    LD A,[VdpRegister0]
    AND $0E
    RRCA
    LD L,A
    LD A,[VdpRegister1]
    AND $18
    OR L
    LD L,A
    LD A,[VdpRegister8]
    AND $20
    OR L
    LD L,A
    LD A,[VdpRegister25]
    AND $18
    RLCA
    RLCA
    RLCA
    OR L
    OUT [VdpModeMirror],A
    LD A,H
    POP HL
    RET
.endproc

;; Unused.
Unused1465:
    .res 5, $00

;; Reads whether the computer had started before this reset.
;; Out: A = the status: bit 7 is set if it had
;; Keeps: BC, DE, HL
.proc ReadResetStatus
    IN A,[ResetStatus]
    .if MODEL < MODEL_FSA1ST
    CPL                                 ; the port has it the other way around
    .else
    .byte 0
    .endif
    RET
.endproc

;; Notes that the computer has started.
;; In: A = the status, with bit 7 set
;; Keeps: BC, DE, HL
.proc WriteResetStatus
    .if MODEL < MODEL_FSA1ST
    CPL
    .else
    .byte 0
    .endif
    OUT [ResetStatus],A
    RET
.endproc

;; Goes on from <StartExtensions> to the cartridges.
.proc StartCartridgesAfterExtensions
    .byte 0, 0, 0, 0                                       ; four NOPs
    JP StartCartridges
.endproc
