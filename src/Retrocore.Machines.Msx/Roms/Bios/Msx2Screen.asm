; retrocore: style=strict

; The screen's modes in an MSX2 and after. The extension ROM sets the modes up, and clears the screen; what this ROM
; keeps is what programs call most, for the first 16K of video RAM and for the whole of it.

;; Turns the picture on.
.proc ScreenOn
    LD A,[VdpRegister1]
    OR $40
    JR ScreenOff::Store
.endproc

;; Turns the picture off.
.proc ScreenOff
    LD A,[VdpRegister1]
    AND $BF
    Store:
    LD B,A
    LD C,1
.endproc

;; Writes a register of the video chip, and keeps what registers 0 to 7 hold from <VdpRegister0> on. Interrupts are on
;; when it returns. The extension ROM writes the registers past 7.
;; In: B = the byte; C = the register
;; Keeps: C, DE, HL, IX
.proc WriteVdp
    ; A change of register 0's bit 0, the external picture, also takes the extension ROM.
    LD A,C
    AND A
    JR NZ,NotFirst
    LD A,[VdpRegister0]
    XOR B
    RRCA
    JR NC,Write
    NotFirst:
    CP 8
    JR C,Write
    PUSH IX
    LD IX,Extension::WriteVdp
    JR StartScreen0::ToExtension
    Write:
    LD A,B
    DI
    OUT [VdpControl],A
    LD A,C
    OR $80
    EI
    OUT [VdpControl],A
    PUSH HL
    LD A,B
    LD B,0
    LD HL,VdpRegister0
    ADD HL,BC
    .if MODEL >= MODEL_FSA1WX
    JP MirrorVdpMode
    .else
    LD [HL],A
    POP HL
    RET
    .endif
.endproc

;; Sets screen 0 up: 40 characters to a line, or 80, two colors, no sprites.
;; Keeps: IX
.proc StartScreen0
    PUSH IX
    LD IX,Extension::StartScreen0

    ;; Goes to the extension ROM's routine IX.
    ToExtension:
    JP GoToExtension
.endproc

;; Sets screen 1 up: 32 characters to a line, a color for each 8 characters, and sprites.
;; Keeps: IX
.proc StartScreen1
    PUSH IX
    LD IX,Extension::StartScreen1
    JR StartScreen0::ToExtension
.endproc

;; Sets screen 2 up: 256 by 192 pixels, two colors to each eight of them, and sprites.
;; Keeps: IX
.proc StartScreen2
    PUSH IX
    LD IX,Extension::StartScreen2
    JR StartScreen0::ToExtension
.endproc

;; Sets screen 3 up: 64 by 48 blocks, each of its own color, and sprites.
;; Keeps: IX
.proc StartScreen3
    PUSH IX
    LD IX,Extension::StartScreen3
    JR StartScreen0::ToExtension
.endproc

;; Sets only the video chip to screen 0, with the tables at the addresses from <Screen0Names> on.
;; Keeps: IX
.proc SetScreen0
    PUSH IX
    LD IX,Extension::SetScreen0
    JR StartScreen0::ToExtension
.endproc

;; Sets only the video chip to screen 1, with the tables at the addresses from <Screen1Names> on.
;; Keeps: IX
.proc SetScreen1
    PUSH IX
    LD IX,Extension::SetScreen1
    JR StartScreen0::ToExtension
.endproc

;; Sets only the video chip to screen 2, with the tables at the addresses from <Screen2Names> on.
;; Keeps: IX
.proc SetScreen2
    PUSH IX
    LD IX,Extension::SetScreen2
    JR StartScreen0::ToExtension
.endproc

;; Sets only the video chip to screen 3, with the tables at the addresses from <Screen3Names> on.
;; Keeps: IX
.proc SetScreen3
    PUSH IX
    LD IX,Extension::SetScreen3
    JR StartScreen0::ToExtension
.endproc

;; Clears all the sprites, with their patterns.
;; Keeps: IX
.proc ClearSprites
    PUSH IX
    LD IX,Extension::ClearSprites
    JR StartScreen0::ToExtension
.endproc

;; Readies a copy to or from video RAM with a block instruction, which counts its bytes in B: the low byte of the count
;; comes first, and then 256 at a time.
;; In: HL = the first address; DE = the second; BC = the count
;; Out: HL, DE = the other way around; B = the bytes of the first block; A = the blocks
.proc SplitCount
    EX DE,HL
    LD A,C
    OR A
    LD A,B
    LD B,C
    RET Z
    INC A
    RET
.endproc

;; Finds an address of the page that BASIC draws on, in screens 5 up.
;; In: HL = the address in the page; A, D = <ActivePage>, not 0
;; Out: HL = the address's low 16 bits, whose top two go to the video chip's register 14; D = its bit 16. On screens 0
;;   to 4, HL is wrong: <ActivePage> in H and the caller's E in L
.proc AddActivePage
    EX DE,HL
    LD A,[ScreenMode]
    SUB 5
    JR C,NoPages

    ; A page has 32K in screens 5 and 6, and 64K in 7 and 8.
    AND $02
    LD A,H
    JR NZ,Large
    RRA
    Large:
    RRA
    LD H,A
    LD A,0
    LD L,A
    ADC A,A
    ADD HL,DE
    LD D,A
    RET
    NoPages:
    LD D,0
    RET
.endproc

;; Asks whether the screen's mode is one that an MSX2 added its bitmaps with.
;; Out: carry = clear for 5 and up
;; Keeps: A, BC, DE, HL
.proc CheckBitmapScreen
    PUSH BC
    LD B,A
    LD A,[ScreenMode]
    CP 5
    LD A,B
    POP BC
    RET
.endproc

;; Readies the video chip for writing from an address of the whole of video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address, in <ActivePage> for the bitmap screens
;; Keeps: BC, DE, HL
.proc SetFullVramWrite
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,[ActivePage]
    AND A
    LD D,A
    CALL NZ,AddActivePage
    LD A,H
    AND $3F
    OR $40
    JR SetFullVramRead::Set
.endproc

;; Readies the video chip for reading from an address of the whole of video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address, in <ActivePage> for the bitmap screens
;; Keeps: BC, DE, HL
.proc SetFullVramRead
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,[ActivePage]
    AND A
    LD D,A
    CALL NZ,AddActivePage
    LD A,H
    AND $3F

    ; Register 14 gets the address's bits 14 to 16.
    Set:
    PUSH AF
    LD A,H
    AND $C0
    OR D
    RLCA
    RLCA
    DI
    OUT [VdpControl],A
    LD A,$80 | 14
    OUT [VdpControl],A
    LD A,L
    OUT [VdpControl],A
    POP AF
    EI
    OUT [VdpControl],A
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Finds a sprite's pattern in video RAM.
;; In: A = the pattern's number
;; Out: HL = its address
.proc SpritePatternAddress
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    CALL SpriteSize
    CP 8
    JR Z,AddBase
    ADD HL,HL
    ADD HL,HL
    AddBase:
    EX DE,HL
    LD HL,[SpritePatterns]
    ADD HL,DE
    RET
.endproc

;; Finds a sprite's entry in the sprite table.
;; In: A = the sprite, 0 to 31
;; Out: HL = the entry's address in video RAM
.proc SpriteAddress
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD HL,[SpriteTable]
    ADD HL,DE
    RET
.endproc

;; Gets the bytes in a sprite's pattern.
;; Out: A = 8, or 32 with 16 by 16 sprites; carry = set for 32
;; Keeps: BC, DE, HL
.proc SpriteSize
    LD A,[VdpRegister1]
    RRCA
    RRCA
    LD A,8
    RET NC
    LD A,$20
    RET
.endproc

;; Copies the character font to the pattern table.
;; Also: INIPAT (MSXTDB)
.proc LoadFont
    CALL HookLoadFont
    LD HL,[PatternTable]
    CALL SetVramWrite
    LD A,[FontSlot]
    LD HL,[FontAddress]
    LD BC,$0800
    PUSH AF
    NextByte:
    POP AF
    PUSH AF
    PUSH BC
    DI
    CALL ReadSlot
    EI
    POP BC
    OUT [VdpData],A
    INC HL
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    POP AF
    RET
.endproc

;; Copies video RAM to memory.
;;
;; Screens 0 to 3 keep to the first 16K unless <ScreenFlags>' bit 3 is set; the others have the whole of it.
;; In: HL = the address in video RAM; DE = the address in memory; BC = the count
.proc CopyFromVram
    LD A,[ScreenMode]
    CP 4
    JR NC,Whole
    LD A,[ScreenFlags]
    AND $08
    JR NZ,Whole
    CALL SetVramRead
    EX [SP],HL                          ; the video chip needs the time
    EX [SP],HL
    NextByte:
    IN A,[VdpData]
    LD [DE],A
    INC DE
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    RET
    Whole:
    CALL SetFullVramRead
    CALL SplitCount
    LD C,VdpData
    NextBlock:
    INIR
    DEC A
    JR NZ,NextBlock
    EX DE,HL
    RET
.endproc

;; Writes a byte anywhere in video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address; A = the byte
;; Keeps: A, BC, DE, HL
.proc WriteFullVram
    PUSH AF
    CALL SetFullVramWrite
    EX [SP],HL
    EX [SP],HL
    POP AF
    OUT [VdpData],A
    RET
.endproc

;; Unused.
Unused773:
    .res 4, $00

;; Clears the screen in any mode.
;; Keeps: IX
.proc ClearAnyScreen
    PUSH IX
    LD IX,Extension::ClearScreen
    JP GoToExtension
.endproc

;; Copies memory to video RAM.
;; In: HL = the address in memory; DE = the address in video RAM; BC = the count
.proc CopyToVram
    EX DE,HL
    LD A,[ScreenMode]
    CP 4
    JR NC,Whole
    LD A,[ScreenFlags]
    AND $08
    JR NZ,Whole
    CALL SetVramWrite
    NextByte:
    LD A,[DE]
    OUT [VdpData],A
    INC DE
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    RET
    Whole:
    CALL SetFullVramWrite
    CALL SplitCount
    LD C,VdpData
    NextBlock:
    OTIR
    DEC A
    JR NZ,NextBlock
    EX DE,HL
    RET
.endproc

;; Copies a character's pattern from the font to <PatternWork>.
;; In: A = the character
.proc GetCharacterPattern
    LD H,0
    LD L,A
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD HL,[FontAddress]
    ADD HL,DE
    LD DE,PatternWork
    LD B,8
    NextByte:
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,[FontSlot]
    CALL ReadSlot
    EI
    POP BC
    POP DE
    POP HL
    LD [DE],A
    INC DE
    INC HL
    DJNZ NextByte
    RET
.endproc

;; Clears a text screen, puts the cursor at its top left, and shows the function keys again.
;; Keeps: IX
.proc ClearTextScreen
    PUSH IX
    LD IX,Extension::ClearTextScreen
    JP GoToExtension
.endproc

;; Writes a byte of video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address; A = the byte
;; Keeps: A, BC, DE, HL
.proc WriteVram
    PUSH AF
    CALL SetVramWrite
    EX [SP],HL
    EX [SP],HL
    POP AF
    OUT [VdpData],A
    RET
.endproc

;; Reads a byte of video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadVram
    CALL SetVramRead
    EX [SP],HL
    EX [SP],HL
    IN A,[VdpData]
    RET
.endproc

;; Reads a byte anywhere in video RAM.
;; Interrupts are on when it returns.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadFullVram
    CALL SetFullVramRead
    EX [SP],HL
    EX [SP],HL
    IN A,[VdpData]
    RET
.endproc

;; Readies the video chip for writing at a character's place, as <SetVramWrite> does.
;; In: H = the column; L = the row
;; Out: HL = the address
.proc SetScreenWrite
    CALL FindScreenAddress
.endproc

;; Readies the video chip for writing from an address in its first 16K on.
;; Interrupts are on when it returns.
;; In: HL = the address
;; Keeps: BC, DE, HL
.proc SetVramWrite
    XOR A
    DI
    OUT [VdpControl],A
    LD A,$80 | 14                       ; the address's bits 14 to 16
    OUT [VdpControl],A
    LD A,L
    OUT [VdpControl],A
    LD A,H
    AND $3F
    OR $40
    OUT [VdpControl],A
    EI
    RET
.endproc

;; Readies the video chip for reading from an address in its first 16K on.
;; Interrupts are on when it returns.
;; In: HL = the address
;; Keeps: BC, DE, HL
.proc SetVramRead
    XOR A
    DI
    OUT [VdpControl],A
    LD A,$80 | 14                       ; the address's bits 14 to 16
    OUT [VdpControl],A
    LD A,L
    OUT [VdpControl],A
    LD A,H
    AND $3F
    OUT [VdpControl],A
    EI
    RET
.endproc

;; Puts the colors on the screen: the border's, and a text screen's too.
.proc SetColors
    LD A,[ScreenMode]
    DEC A
    JP M,SetScreen0Colors
    PUSH AF
    CALL SetBorderColor
    POP AF
    RET NZ
    LD A,[ForegroundColor]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD HL,BackgroundColor
    OR [HL]
    LD HL,[Screen1Colors]
    LD BC,32
.endproc

;; Fills video RAM with a byte, anywhere in it.
;; Interrupts are on when it returns.
;; In: HL = the address; BC = the count; A = the byte
;; Keeps: DE, HL
;; Entry: First16K = on screens 0 to 4 keeps to the first 16K, and goes on from its start after its end
.proc FillVram
    PUSH AF
    JR Whole
    First16K:
    PUSH AF
    CALL CheckBitmapScreen
    JR C,Wrap
    Whole:
    CALL SetFullVramWrite
    LD A,C
    OR A
    JR Z,Even
    INC B
    Even:
    POP AF
    NextByte:
    OUT [VdpData],A
    DEC C
    JP NZ,NextByte
    DJNZ NextByte
    RET
    Wrap:
    POP AF
    PUSH HL
    PUSH DE
    LD E,A
    LD A,H
    AND $3F
    LD H,A
    PUSH HL
    ADD HL,BC
    DEC HL
    LD A,H
    CP $40
    POP HL
    JR C,Last

    ; Up to the end first.
    PUSH BC
    XOR A
    SUB L
    LD C,A
    LD A,$40
    SBC A,H
    LD B,A
    LD A,E
    CALL FillVram
    POP BC
    ADD HL,BC
    LD C,L
    LD A,H
    SUB $40
    LD B,A
    LD HL,0
    Last:
    LD A,E
    CALL FillVram
    POP DE
    POP HL
    RET
.endproc

;; Sets the foreground's and background's colors of screen 0, which has no other border.
.proc SetScreen0Colors
    LD A,[ForegroundColor]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD HL,BackgroundColor
    OR [HL]
    JR SetBorderColor::FromA
.endproc

;; Sets the border's color.
.proc SetBorderColor
    LD A,[BorderColor]
    FromA:
    LD B,A
    LD C,7
    JP WriteVdp
.endproc

;; Clears the screen, for a statement at its end.
;; In: zero = set
;; Keeps: HL
.proc ClearScreen
    RET NZ
    PUSH HL
    CALL ClearAnyScreen
    POP HL
    RET
.endproc

;; Goes back to the last text screen, if a graphic one is shown.
.proc TextScreen
    CALL CheckTextScreen
    IfGraphic:
    RET C
    LD A,[TextMode]
    CALL HookTextScreen
    PUSH IX
    LD IX,Extension::ChangeScreenMode
    JP GoToExtension
.endproc

;; Changes the screen's mode.
;; In: A = the mode, 0 to 8
;; Keeps: IX
.proc SetScreenMode
    PUSH IX
    LD IX,Extension::SetScreenMode
    JP GoToExtension
.endproc
