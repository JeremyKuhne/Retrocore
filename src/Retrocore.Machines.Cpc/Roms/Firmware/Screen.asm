; retrocore: style=strict

;; The screen pack: where things are on the screen, the inks, and filling, moving and drawing there.
;;
;; The screen is 16K, at <Screen::ScreenBase>, with 80 bytes to a line. Its eight blocks of 2K have the first to the
;; eighth line of all the characters, and the first <Screen::ScreenOffset> bytes of each are shown after the last ones.
;; So the byte to the right of a block's last one is the block's first, which <Screen::NextByte> and the others here see
;; to. 48 bytes of each block aren't shown.
;;
;; A byte has the pixels' bits mixed: each pixel's first bit is next to the next pixel's first bit. An encoded ink is
;; the byte that has all of its pixels in that ink. A mask has all the bits of the pixels that it stands for.

.scope Screen continued

;; Sets the screen up: the first colors, the screen at $C000, and mode 1, empty.
;; Keeps: IX, IY
;; Also: SCR_INITIALISE (SOFT968)
.proc Initialize
    LD DE,DefaultColors
    CALL Machine::ClearInks
    LD A,>SCREEN_START
    LD [ScreenBase],A
    CALL Reset
    JP InitializeMode
.endproc

;; Sets the indirections, the write mode and the colors to their start. The mode and what is on the screen stay.
;; Keeps: IX, IY
;; Also: SCR_RESET (SOFT968)
.proc Reset
    XOR A                               ; the ink replaces what is there
    CALL SetAccess
    LD HL,ScreenJumps
    CALL Machine::CopyJumps
    JP ResetColors
.endproc

;; The screen pack's indirections, for <Machine::CopyJumps>.
ScreenJumps:
    .byte 9
    .word ReadJump
    JP ReadPixel
    JP WritePixels
    JP Clear

;; Sets the mode, and clears the screen. The text streams and the graphics get their first windows, and keep their inks
;; as far as the new mode has them.
;; In: A = the mode, 0 to 2; with 3 nothing happens
;; Keeps: IX, IY
;; Also: SCR_SET_MODE (SOFT968)
.proc SetMode
    AND 3
    CP 3
    RET NC
    PUSH AF
    CALL StopFlashing
.if MODEL = 464
    POP AF
    LD E,A
.else
    POP DE
.endif
    CALL Text::SaveInks                 ; A = the stream
    PUSH AF
    CALL Graphics::GetInks
    PUSH HL
.if MODEL = 464
    LD A,E
.else
    LD A,D
.endif
    CALL StoreMode
    CALL ClearJump
    POP HL
    CALL Graphics::SetInks
    POP AF
.if MODEL = 464
    JP Text::RestoreStreams
.else
    CALL Text::RestoreStreams
    JR Clear::ShowInks                  ; the colors come back, whatever <ClearJump> does
.endif
.endproc

;; Gets the mode.
;; Out: A = the mode; carry = set in mode 0; zero = set in mode 1
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_GET_MODE (SOFT968)
.proc GetMode
    LD A,[Mode]
    CP 1
    RET
.endproc

;; Sets mode 1, and clears the screen.
;; Keeps: IX, IY
.proc InitializeMode
    LD A,1
    CALL StoreMode
    ; Falls into Clear.
.endproc

;; Fills the screen with ink 0, and puts its start at offset 0. This is what <ClearJump> has at the start.
;; Keeps: IX, IY
;; Also: SCR_CLEAR (SOFT968)
.proc Clear
    CALL StopFlashing
    LD HL,0
    CALL SetOffset

    ; The 16K from the base are set to 0.
    LD HL,[ScreenBase-1]                ; H = the base
    LD L,0
    LD D,H
    LD E,1
    LD BC,SCREEN_SIZE-1
    LD [HL],L
    LDIR
.if MODEL != 464
    ShowInks:
.endif
    JP StartFlashing
.endproc

.if MODEL = 464

;; Sets the mode in the variables and in the gate array, and the masks of its pixels.
;; In: A = the mode
;; Keeps: IX, IY
.proc StoreMode
    LD HL,ModeZeroMasks
    CP 1
    JR C,CopyMasks
    LD HL,ModeOneMasks
    JR Z,CopyMasks
    LD HL,ModeTwoMasks
    CopyMasks:
    LD DE,PixelMasks
    LD BC,MODE_MASKS
    LDIR
    LD [Mode],A
    JP Machine::SetMode
.endproc

.else

;; Sets the mode in the variables and in the gate array.
;; In: A = the mode
;; Keeps: BC, DE, HL, IX, IY
.proc StoreMode
    LD [Mode],A
    JP Machine::SetMode
.endproc

.endif

.if MODEL = 464

;; The masks of a byte's pixels in mode 2, the leftmost first.
ModeTwoMasks:
    .byte $80, $40, $20, $10, 8, 4, 2, 1

;; The masks in mode 1. <StoreMode> copies four bytes too many.
ModeOneMasks:
    .byte $88, $44, $22, $11

;; The masks in mode 0.
ModeZeroMasks:
    .byte $AA, $55

;; Sets how far into its blocks the screen starts.
;; In: HL = the offset, of which bits 0 to 10 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_OFFSET (SOFT968)
.proc SetOffset
    LD A,H
    AND $07
    LD H,A
    LD [ScreenOffset],HL
    JR ShowPosition
.endproc

.else

;; Sets how far into its blocks the screen starts.
;; In: HL = the offset, of which bits 1 to 10 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_OFFSET (SOFT968)
.proc SetOffset
    LD A,[ScreenBase]
    JR SetBase::Set
.endproc

.endif

.if MODEL = 464

;; Sets which 16K of the memory the screen is in.
;; In: A = the base address's high byte, of which bits 6 and 7 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_BASE (SOFT968)
.proc SetBase
    AND $C0
    LD [ScreenBase],A
    ; Falls into ShowPosition.
.endproc

.else

;; Sets which 16K of the memory the screen is in.
;; In: A = the base address's high byte, of which bits 6 and 7 count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_BASE (SOFT968)
.proc SetBase
    LD HL,[ScreenOffset]
    Set:
    CALL SetPosition
    JP Machine::SetScreenOffset
.endproc

.endif

.if MODEL = 464

;; Tells the 6845 where the screen is.
;; Keeps: BC, DE, IX, IY
.proc ShowPosition
    CALL GetLocation
    JP Machine::SetScreenOffset
.endproc

.endif

.if MODEL != 464

;; Sets where the screen is, in the variables only.
;; In: A = the base address's high byte; HL = the offset
;; Out: A, HL = the same, without the bits that don't count
;; Keeps: BC, DE, IX, IY
;; Also: SCR_SET_POSITION (SOFT968)
.proc SetPosition
    AND $C0
    LD [ScreenBase],A
    PUSH AF
    LD A,H
    AND $07
    LD H,A
    RES 0,L                             ; the 6845 counts in words
    LD [ScreenOffset],HL
    POP AF
    RET
.endproc

.endif

;; Gets where the screen is.
;; Out: A = the base address's high byte; HL = the offset
;; Keeps: F, BC, DE, IX, IY
;; Also: SCR_GET_LOCATION (SOFT968)
.proc GetLocation
    LD HL,[ScreenOffset]
    LD A,[ScreenBase]
    RET
.endproc

;; Gets the last column and the last row of the screen, counted from 0.
;; Out: B = the column; C = the row
;; Keeps: DE, HL, IX, IY
;; Also: SCR_CHAR_LIMITS (SOFT968)
.proc GetCharacterLimits
    CALL GetMode
    LD BC,(20-1)<<8|LAST_ROW
    RET C
    LD B,40-1
    RET Z
    LD B,80-1
    RET
.endproc

;; Gets the address of a character's top left byte.
;; In: H = the column, from 0; L = the row, from 0
;; Out: HL = the address; B = the character's width in bytes, which is 4, 2 or 1 in modes 0, 1 and 2
;; Keeps: C, DE, IX, IY
;; Also: SCR_CHAR_POSITION (SOFT968)
.proc GetCharacterPosition
    PUSH DE
    CALL GetMode
    LD B,4
    JR C,GotWidth
    LD B,2
    JR Z,GotWidth
    DEC B
    GotWidth:
    PUSH BC

    ; HL = the row times 80, and then a width for each column.
    LD E,H
    LD D,0
    LD H,D
    PUSH DE                             ; DE = the column
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    POP DE
    AddColumns:
    ADD HL,DE
    DJNZ AddColumns
    LD DE,[ScreenOffset]
    ADD HL,DE
    LD A,H
    AND $07                             ; within the 2K block
    LD H,A
    LD A,[ScreenBase]
    ADD A,H
    LD H,A
    POP BC
    POP DE
    RET
.endproc

;; Gets the address and the size of a box of characters.
;; In: H = its left column; D = its right column; L = its top row; E = its bottom row
;; Out: HL = the address of its top left byte; D = its width in bytes; E = its height in lines
;; Keeps: C, IX, IY
.proc GetBoxPosition
    LD A,E
    SUB L
    INC A
    ADD A,A
    ADD A,A
    ADD A,A
    LD E,A
    LD A,D
    SUB H
    INC A
    LD D,A
    CALL GetCharacterPosition
    XOR A                               ; the columns times the width of one
    AddWidth:
    ADD A,D
    DJNZ AddWidth
    LD D,A
    RET
.endproc

.if MODEL = 464

;; Gets the address and the mask of a pixel.
;; In: DE = its x, in pixels from the left; HL = its y, in lines from the bottom
;; Out: HL = the address; C = the mask; B = the number of pixels in a byte, less 1; DE = where the mask is in
;;   <PixelMasks>
;; Keeps: IX, IY
;; Also: SCR_DOT_POSITION (SOFT968)
.proc GetDotPosition
    PUSH DE
    EX DE,HL
    LD HL,SCREEN_LINES-1
    OR A
    SBC HL,DE
    LD A,L                              ; the line within the row
    AND 7
    ADD A,A
    ADD A,A
    ADD A,A
    LD C,A                              ; C = 8 times that: the 2K block, in the address's high byte
    LD A,L
    AND $F8
    LD L,A
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL                           ; HL = 80 times the row
    POP DE

    ; B is 1, 3 or 7 in modes 0, 1 and 2.
    CALL GetMode
    LD B,1
    JR C,GotPixels
    LD B,3
    JR Z,GotPixels
    LD B,7

    ; The pixels that x has beyond a whole byte choose the mask.
    GotPixels:
    LD A,B
    AND E
    PUSH AF                             ; the pixel's number in the byte

    ; x divided by the pixels in a byte is the byte.
    LD A,B
    RRCA
    Halve:
    SRL D
    RR E
    RRCA
    JR C,Halve
    ADD HL,DE
    LD DE,[ScreenOffset]
    ADD HL,DE
    LD A,H
    AND 7
    LD H,A
    LD A,[ScreenBase]
    ADD A,H
    ADD A,C
    LD H,A
    POP AF
    PUSH HL
    LD D,0
    LD E,A
    LD HL,PixelMasks
    ADD HL,DE
    LD C,[HL]
    EX DE,HL
    POP HL
    RET
.endproc

.else

;; Gets the address and the mask of a pixel.
;; In: DE = its x, in pixels from the left; HL = its y, in lines from the bottom
;; Out: HL = the address; C = the mask; B = the number of pixels in a byte, less 1
;; Keeps: IX, IY
;; Also: SCR_DOT_POSITION (SOFT968)
.proc GetDotPosition
    PUSH DE
    EX DE,HL
    LD HL,SCREEN_LINES-1
    OR A
    SBC HL,DE
    LD A,L                              ; the line within the row
    AND 7
    ADD A,A
    ADD A,A
    ADD A,A
    LD C,A                              ; C = 8 times that: the 2K block, in the address's high byte
    LD A,L
    AND $F8
    LD L,A
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL                           ; HL = 80 times the row
    POP DE
    PUSH BC
    CALL GetPixelMask

    ; The mask moves to the right by the pixels that x has beyond a whole byte.
    LD A,B
    AND E
    JR Z,GotMask
    MoveMask:
    RRC C
    DEC A
    JR NZ,MoveMask
    GotMask:
    EX [SP],HL
    LD H,C
    LD C,L
    EX [SP],HL

    ; x divided by the pixels in a byte is the byte.
    LD A,B
    RRCA
    Halve:
    SRL D
    RR E
    RRCA
    JR C,Halve
    ADD HL,DE
    LD DE,[ScreenOffset]
    ADD HL,DE
    LD A,H
    AND 7
    LD H,A
    LD A,[ScreenBase]
    ADD A,H
    ADD A,C
    LD H,A
    POP DE
    LD C,D
    RET
.endproc

.endif

.if MODEL != 464

;; Gets how the mode has its pixels.
;; Out: C = the mask of a byte's leftmost pixel; B = the number of pixels in a byte, less 1; carry = set in mode 0;
;;   zero = set in mode 1
;; Keeps: DE, HL, IX, IY
.proc GetPixelMask
    CALL GetMode
    LD BC,(2-1)<<8|$AA
    RET C
    LD BC,(4-1)<<8|$88
    RET Z
    LD BC,(8-1)<<8|$80
    RET
.endproc

.endif

;; Goes to the byte to the right.
;; In: HL = an address on the screen
;; Out: HL = the address of the next byte
;; Keeps: BC, DE, IX, IY
;; Also: SCR_NEXT_BYTE (SOFT968)
.proc NextByte
    INC L
    RET NZ
    INC H
    LD A,H
    AND $07
    RET NZ
    LD A,H                              ; back to the start of the 2K block
    SUB 8
    LD H,A
    RET
.endproc

;; Goes to the byte to the left.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte before
;; Keeps: BC, DE, IX, IY
;; Also: SCR_PREV_BYTE (SOFT968)
.proc PreviousByte
    LD A,L
    DEC L
    OR A
    RET NZ
    LD A,H
    DEC H
    AND $07
    RET NZ
    LD A,H                              ; on to the end of the 2K block
    ADD A,8
    LD H,A
    RET
.endproc

;; Goes to the byte below.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte a line further down
;; Keeps: BC, DE, IX, IY
;; Also: SCR_NEXT_LINE (SOFT968)
.proc NextLine
    LD A,H
    ADD A,8
    LD H,A
    AND $38
    RET NZ
    LD A,H                              ; the character's last line: on to the row below
    SUB $40
    LD H,A
    LD A,L
    ADD A,80
    LD L,A
    RET NC
    INC H
    LD A,H
    AND $07
    RET NZ
    LD A,H
    SUB 8
    LD H,A
    RET
.endproc

;; Goes to the byte above.
;; In: HL = an address on the screen
;; Out: HL = the address of the byte a line further up
;; Keeps: BC, DE, IX, IY
;; Also: SCR_PREV_LINE (SOFT968)
.proc PreviousLine
    LD A,H
    SUB 8
    LD H,A
    AND $38
    CP $38
    RET NZ
    LD A,H                              ; the character's first line: on to the row above
    ADD A,$40
    LD H,A
    LD A,L
    SUB 80
    LD L,A
    RET NC
    LD A,H
    DEC H
    AND $07
    RET NZ
    LD A,H
    ADD A,8
    LD H,A
    RET
.endproc

;; Sets how <WritePixels> puts an ink on the screen.
;; In: A = the write mode: 0 the ink replaces what is there, 1 exclusive or, 2 and, 3 or
;; Keeps: BC, DE, IX, IY
;; Also: SCR_ACCESS (SOFT968)
.proc SetAccess
    AND 3
    LD HL,FillPixels
    JR Z,Set
    CP 2
.if MODEL = 464
    LD HL,XorPixels
    JR C,Set
    LD HL,AndPixels
    JR Z,Set
    LD HL,OrPixels
.else
    LD L,<XorPixels
    JR C,Set
    LD L,<AndPixels
    JR Z,Set
    LD L,<OrPixels
.endif
    Set:
    LD A,JP_OPCODE
    LD [PixelWriter],A
    LD [PixelWriter+1],HL
    RET
.endproc

;; Writes pixels in the write mode that <SetAccess> set. This is what <WriteJump> has at the start.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
.proc WritePixels
    JP PixelWriter
.endproc

.if MODEL = 464

;; Writes pixels in an ink, whatever the write mode is.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_PIXELS (SOFT968)
.proc FillPixels
    LD A,[HL]
    XOR B
    OR C
    XOR C
    XOR B
    LD [HL],A
    RET
.endproc

.else

;; Writes pixels in an ink, whatever the write mode is.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_PIXELS (SOFT968)
.proc FillPixels
    LD A,B
    XOR [HL]
    AND C
    XOR [HL]
    LD [HL],A
    RET
.endproc

.endif

;; Writes pixels with an exclusive or.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
.proc XorPixels
    LD A,B
    AND C
    XOR [HL]
    LD [HL],A
    RET
.endproc

;; Writes pixels with an and.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
.proc AndPixels
    LD A,C
    CPL
    OR B
    AND [HL]
    LD [HL],A
    RET
.endproc

;; Writes pixels with an or.
;; In: HL = the address; C = the pixels' mask; B = the encoded ink
;; Keeps: BC, DE, HL, IX, IY
.proc OrPixels
    LD A,B
    AND C
    OR [HL]
    LD [HL],A
    RET
.endproc

;; Gets a pixel's ink. This is what <ReadJump> has at the start.
;; In: HL = the address; C = the pixel's mask
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
.proc ReadPixel
    LD A,[HL]
    JP GetPixelInk
.endproc

;; Encodes an ink.
;; In: A = the ink
;; Out: A = the byte that has all pixels in the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_INK_ENCODE (SOFT968)
.proc EncodeInk
    PUSH BC
    PUSH DE
    CALL SwapInkBits
    LD E,A
.if MODEL != 464
    CALL GetPixelMask
.endif

    ; All the pixels' first bits get the ink's first bit, and so on: the mask tells where the next bits start.
    LD B,8
.if MODEL = 464
    LD A,[PixelMasks]
    LD C,A
.endif
    NextBit:
    RRC E
    RLA
    RRC C
    JR C,NextInkBit
    RLC E                               ; the same bit again
    NextInkBit:
    DJNZ NextBit
    POP DE
    POP BC
    RET
.endproc

;; Finds an encoded ink's number.
;; In: A = the encoded ink
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: SCR_INK_DECODE (SOFT968)
.proc DecodeInk
    PUSH BC
.if MODEL = 464
    LD B,A
    LD A,[PixelMasks]
    LD C,A
    LD A,B
.else
    PUSH AF
    CALL GetPixelMask
    POP AF
.endif
    CALL GetPixelInk
    POP BC
    RET
.endproc

; retrocore: ignore=keeps:BC -- C rotates eight times, which is once around
;; Takes a pixel's ink out of a byte.
;; In: A = the byte; C = the pixel's mask
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
.proc GetPixelInk
    PUSH DE
    LD DE,8
    NextBit:
    RRCA
    RL D
    RRC C
    JR C,Skip
    RR D                                ; not this pixel's bit
    Skip:
    DEC E
    JR NZ,NextBit
    LD A,D
    CALL SwapInkBits
    POP DE
    RET
.endproc

;; In mode 0 swaps bits 1 and 2 of an ink, as they are the other way around in a byte.
;; In: A = the ink
;; Out: A = the ink with the bits swapped, or as it was in modes 1 and 2
;; Keeps: BC, E, HL, IX, IY
.proc SwapInkBits
    LD D,A
    CALL GetMode
    LD A,D
    RET NC
    RRCA
    RRCA
    ADC A,0                             ; bit 0 = are the two bits different?
    RRCA
    SBC A,A
    AND $06
    XOR D
    RET
.endproc

;; Sets the inks' first colors and the times that they flash with.
;; Keeps: IX, IY
.proc ResetColors
    LD HL,DefaultColors
    LD DE,SecondColors
    LD BC,2*(INKS+1)
    LDIR
    XOR A
    LD [SecondAreNext],A
    LD HL,(10<<8)|10                    ; a fifth of a second for each
    ; Falls into SetFlashing.
.endproc

;; Sets how long the flashing inks show their colors.
;; In: H = the frames for the first color; L = the frames for the second
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: SCR_SET_FLASHING (SOFT968)
.proc SetFlashing
    LD [SecondColorTime],HL
    RET
.endproc

;; Gets how long the flashing inks show their colors.
;; Out: H = the frames for the first color; L = the frames for the second
;; Keeps: A, F, BC, DE, IX, IY
;; Also: SCR_GET_FLASHING (SOFT968)
.proc GetFlashing
    LD HL,[SecondColorTime]
    RET
.endproc

;; Sets an ink's colors.
;; In: A = the ink; B = the first color; C = the second color, the same if the ink isn't to flash
;; Keeps: IX, IY
;; Also: SCR_SET_INK (SOFT968)
.proc SetInk
    AND INKS-1
    INC A                               ; the border is before the inks
    JR SetColor
.endproc

;; Sets the border's colors.
;; In: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_SET_BORDER (SOFT968)
.proc SetBorder
    XOR A
    ; Falls into SetColor.
.endproc

;; Sets the colors of an ink or of the border.
;; In: A = the ink plus 1, or 0 for the border; B = the first color; C = the second color
;; Keeps: IX, IY
.proc SetColor
    LD E,A
    LD A,B
    CALL GetColorEntry
    LD B,[HL]
    LD A,C
    CALL GetColorEntry
    LD C,[HL]
    LD A,E
    CALL GetColorAddresses
    LD [HL],C                           ; the second color
    EX DE,HL
    LD [HL],B
    LD A,$FF
    LD [ColorsChanged],A                ; the next frame shows it
    RET
.endproc

;; Finds a color in <ColorNumbers>.
;; In: A = the color
;; Out: HL = the address of its number
;; Keeps: BC, DE, IX, IY
.proc GetColorEntry
    AND COLOR_MASK
    ADD A,<ColorNumbers
    LD L,A
    ADC A,>ColorNumbers
    SUB L
    LD H,A
    RET
.endproc

;; Gets an ink's colors.
;; In: A = the ink
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_GET_INK (SOFT968)
.proc GetInk
    AND INKS-1
    INC A
    JR GetColor
.endproc

;; Gets the border's colors.
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
;; Also: SCR_GET_BORDER (SOFT968)
.proc GetBorder
    XOR A
    ; Falls into GetColor.
.endproc

;; Gets the colors of an ink or of the border.
;; In: A = the ink plus 1, or 0 for the border
;; Out: B = the first color; C = the second color
;; Keeps: IX, IY
.proc GetColor
    CALL GetColorAddresses
    LD A,[DE]
    LD E,[HL]
    CALL FindColor
    LD B,C
    LD A,E                              ; the second color
    ; Falls into FindColor.
.endproc

;; Finds which color a number of the gate array is.
;; In: A = the number, which must be in <ColorNumbers>
;; Out: C = the color
;; Keeps: A, B, DE, IX, IY
.proc FindColor
    LD C,0
    LD HL,ColorNumbers
    Next:
    CP [HL]
    RET Z
    INC HL
    INC C
    JR Next
.endproc

;; Gets where the colors of an ink or of the border are.
;; In: A = the ink plus 1, or 0 for the border
;; Out: DE = the address of the first color; HL = the address of the second color
;; Keeps: A, BC, IX, IY
.proc GetColorAddresses
    LD E,A
    LD D,0
    LD HL,FirstColors
    ADD HL,DE
    EX DE,HL
    LD HL,SecondColors-FirstColors & $FFFF
    ADD HL,DE
    RET
.endproc

;; Shows the inks' colors, and starts the event that flashes them at each frame flyback.
;; Keeps: C, IX, IY
.proc StartFlashing
    LD HL,FlashEvent
    PUSH HL
    CALL Kernel::DeleteFrameFly
    CALL ShowNextColors
    LD DE,FlashInks
    LD B,CLASS_ASYNCHRONOUS|CLASS_NEAR
    POP HL
    JP Kernel::NewFrameFly
.endproc

;; Stops the flashing, and gives all inks the color of ink 0, so that nothing can be seen on the screen. The border
;; keeps its own.
;; Keeps: BC, IX, IY
.proc StopFlashing
    LD HL,FlashEvent
    CALL Kernel::DeleteFrameFly
    CALL GetNextColors
    JP Machine::ClearInks
.endproc

;; The frame flyback's event: changes the flashing inks when their time is up, and shows colors that have been set.
;;
;; Colors that have been set are shown with those whose turn is next, though their time isn't there yet.
;; Keeps: BC, IX, IY
.proc FlashInks
    LD HL,FlashCount
    DEC [HL]
    JR Z,ShowNextColors
    DEC HL                              ; HL = <ColorsChanged>
    LD A,[HL]
    OR A
    RET Z
    CALL GetNextColors
    CALL Machine::SetInks
    JR ShowNextColors::Shown
.endproc

;; Shows the colors whose turn it is, and starts their time.
;; Keeps: BC, IX, IY
.proc ShowNextColors
    CALL GetNextColors
    LD [FlashCount],A
    CALL Machine::SetInks
    LD HL,SecondAreNext
    LD A,[HL]
    CPL
    LD [HL],A
    Shown:
    XOR A
    LD [ColorsChanged],A
    RET
.endproc

;; Gets the colors whose turn is next.
;; Out: DE = the address of the 17 colors; A = the frames for them
;; Keeps: BC, HL, IX, IY
.proc GetNextColors
    LD DE,FirstColors
    LD A,[SecondAreNext]
    OR A
    LD A,[FirstColorTime]
    RET Z
    LD DE,SecondColors
    LD A,[SecondColorTime]
    RET
.endproc

;; The gate array's numbers of the firmware's 27 colors, from dark to bright. The 5 after them are the ones that no
;; color has.
ColorNumbers:
    .byte $14, 4, $15, $1C, $18, $1D, $0C, 5, $0D
    .byte $16, 6, $17, $1E, 0, $1F, $0E, 7, $0F
    .byte $12, 2, $13, $1A, $19, $1B, $0A, 3, $0B
    .byte 1, 8, 9, $10, $11

;; Fills a box of characters with an ink.
;; In: A = the encoded ink; H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
;; Also: SCR_FILL_BOX (SOFT968)
.proc FillBox
    LD C,A
    CALL GetBoxPosition
    ; Falls into FloodBox.
.endproc

;; Fills a box with an ink.
;; In: HL = the address of its top left byte; D = its width in bytes; E = its height in lines; C = the encoded ink
;; Keeps: C, D, IX, IY
;; Also: SCR_FLOOD_BOX (SOFT968)
.proc FloodBox
    PUSH HL
    LD A,D
    CALL CrossesBlock
    JR NC,InBlock

    ; The line goes over the end of the 2K block: byte by byte.
    LD B,D
    NextOne:
    LD [HL],C
    CALL NextByte
    DJNZ NextOne
    JR LineDone
    InBlock:
    PUSH BC
    PUSH DE
    LD [HL],C
    DEC D                               ; LDIR would copy 64K for a width of 1
    JR Z,BlockDone
    LD C,D
    LD B,0
    LD D,H
    LD E,L
    INC DE
    LDIR
    BlockDone:
    POP DE
    POP BC
    LineDone:
    POP HL
    CALL NextLine
    DEC E
    JR NZ,FloodBox
    RET
.endproc

;; Swaps two inks in a character. Done twice, the character is as before.
;; In: B, C = the encoded inks; H = the column; L = the row
;; Keeps: E, IX, IY
;; Also: SCR_CHAR_INVERT (SOFT968)
.proc InvertCharacter
    LD A,B
    XOR C
    LD C,A
    CALL GetCharacterPosition
    LD D,CHARACTER_LINES
    NextRow:
    PUSH HL
    PUSH BC
    NextOne:
    LD A,[HL]
    XOR C
    LD [HL],A
    CALL NextByte
    DJNZ NextOne
    POP BC
    POP HL
    CALL NextLine
    DEC D
    JR NZ,NextRow
    RET
.endproc

;; Rolls the whole screen by a row of characters, by where the 6845 starts it.
;;
;; 48 of the new row's 80 bytes come from those that weren't shown. They are cleared before, so that they are never seen
;; with something in them, and the other 32 after.
;; In: B = 0 to roll down, another number to roll up; A = the encoded ink for the new row
;; Keeps: IX, IY
;; Also: SCR_HW_ROLL (SOFT968)
.proc HardwareRoll
    LD C,A
    PUSH BC
    LD DE,-48 & $FFFF
    LD B,48
    CALL FillRowPart
    POP BC
    CALL Machine::WaitFlyback
    LD A,B
    OR A
    JR NZ,Up
    LD DE,-80 & $FFFF
    CALL MoveOffset
    LD DE,0
    LD B,32
    JR FillRowPart
    Up:
    LD DE,80
    CALL MoveOffset
    LD DE,-80 & $FFFF                   ; the last 32 of the 2000 bytes; the 48 before them are filled already
    LD B,32
    ; Falls into FillRowPart.
.endproc

;; Fills a part of a row of characters.
;; In: DE = where it starts, from the screen's start; B = its width in bytes; C = the encoded ink
;; Keeps: C, IX, IY
.proc FillRowPart
    LD HL,[ScreenOffset]
    ADD HL,DE
    LD A,H
    AND $07
    LD H,A
    LD A,[ScreenBase]
    ADD A,H
    LD H,A
    LD D,B
    LD E,CHARACTER_LINES
    JP FloodBox
.endproc

;; Moves the screen's start.
;; In: DE = by how many bytes
;; Keeps: BC, DE, IX, IY
.proc MoveOffset
    LD HL,[ScreenOffset]
    ADD HL,DE
    JP SetOffset
.endproc

;; Rolls a part of the screen by a row of characters, by copying it.
;; In: B = 0 to roll down, another number to roll up; A = the encoded ink for the new row; H = the left column; D = the
;;   right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
;; Also: SCR_SW_ROLL (SOFT968)
.proc SoftwareRoll
    PUSH AF
    LD A,B
    OR A
    JR Z,Down

    ; Up: from the second row on, each line goes to the row above.
    PUSH HL
    CALL GetBoxPosition
    EX [SP],HL                          ; HL = the corner again, and the first row's address on the stack
    INC L
    CALL GetCharacterPosition
    LD C,D
    LD A,E
    SUB CHARACTER_LINES
    LD B,A
    JR Z,ClearRow                       ; there is only one row
    POP DE
    CALL Machine::WaitFlyback
    NextLineUp:
    PUSH BC
    PUSH HL
    PUSH DE
    CALL CopyLine
    POP HL                              ; HL = where the line went
    CALL NextLine
    EX DE,HL
    POP HL
    CALL NextLine
    POP BC
    DJNZ NextLineUp
    PUSH DE
    ClearRow:
    POP HL
    LD D,C
    LD E,CHARACTER_LINES
    POP AF
    LD C,A
    JP FloodBox

    ; Down: from the last line on, each line goes to the row below.
    Down:
    PUSH HL
    PUSH DE
    CALL GetBoxPosition
    LD C,D
    LD A,E
    SUB CHARACTER_LINES
    LD B,A
    POP DE
    EX [SP],HL                          ; the first row's address on the stack
    JR Z,ClearRow
    PUSH BC
    LD L,E                              ; HL = the last row, and DE = the one after it
    LD D,H
    INC E
    CALL GetCharacterPosition
    EX DE,HL
    CALL GetCharacterPosition
    POP BC
    CALL Machine::WaitFlyback
    NextLineDown:
    CALL PreviousLine
    PUSH HL
    EX DE,HL
    CALL PreviousLine
    PUSH HL
    PUSH BC
    CALL CopyLine
    POP BC
    POP DE
    POP HL
    DJNZ NextLineDown
    JR ClearRow
.endproc

;; Copies a line of a box, where any of the two can go over the end of its 2K block.
;; In: HL = the address of the first byte; DE = where it goes; C = the width in bytes
;; Keeps: IX, IY
.proc CopyLine
    LD B,0
    CALL CrossesBlockSwapped
    JR C,TargetOver
    CALL CrossesBlockSwapped            ; the source; the two are swapped back
    JR NC,CopyRest

    ; The source goes over the end: two parts, the second from the block's start.
    PUSH BC
    XOR A
    SUB L
    LD C,A                              ; the bytes to the end of the block
    LDIR
    POP BC
    CPL
    INC A
    ADD A,C                             ; the rest
    LD C,A
    LD A,H
    SUB 8
    LD H,A
    JR CopyRest
    TargetOver:
    CALL CrossesBlockSwapped
    JR C,CopyBytes                      ; both do

    ; The target goes over the end.
    PUSH BC
    XOR A
    SUB E
    LD C,A
    LDIR
    POP BC
    CPL
    INC A
    ADD A,C
    LD C,A
    LD A,D
    SUB 8
    LD D,A
    CopyRest:
    LDIR
    RET
.endproc

;; Copies a line byte by byte.
;; In: HL = the address of the first byte; DE = where it goes; C = the width in bytes
;; Keeps: C, IX, IY
.proc CopyBytes
    LD B,C
    Next:
    LD A,[HL]
    LD [DE],A
    CALL NextByte
    EX DE,HL
    CALL NextByte
    EX DE,HL
    DJNZ Next
    RET
.endproc

;; Swaps DE and HL, and does <CrossesBlock> for the new HL.
;; In: DE = the address; C = the width in bytes
;; Out: carry = set if the line goes over the end of the block; HL, DE = swapped
;; Keeps: BC, IX, IY
.proc CrossesBlockSwapped
    LD A,C
    EX DE,HL
    ; Falls into CrossesBlock.
.endproc

;; Tells if a line on the screen goes over the end of its 2K block.
;; In: HL = the address; A = the width in bytes
;; Out: carry = set if it does
;; Keeps: BC, DE, HL, IX, IY
.proc CrossesBlock
    DEC A
    ADD A,L
    RET NC
    LD A,H
    AND $07
    XOR $07
    RET NZ
    SCF
    RET
.endproc

.if MODEL = 464

;; Turns a character's matrix into masks of its pixels for the mode.
;; In: HL = the 8 bytes of the matrix; DE = where the masks go, 32, 16 or 8 bytes in modes 0, 1 and 2
;; Keeps: IX, IY
;; Also: SCR_UNPACK (SOFT968)
.proc ExpandCharacter
    CALL GetMode
    LD B,CHARACTER_LINES
    JR C,ModeZero
    JR Z,ModeOne
    LD BC,CHARACTER_LINES               ; mode 2: a matrix has the masks
    LDIR
    RET
    ModeOne:
    LD C,[HL]
    INC HL
    PUSH HL
    PUSH BC

    ; Four of the matrix's bits are a byte.
    LD B,4
    LD HL,PixelMasks
    XOR A
    LeftPixel:
    RLC C
    JR NC,LeftSkip
    OR [HL]
    LeftSkip:
    INC HL
    DJNZ LeftPixel
    LD [DE],A
    INC DE
    LD B,4
    LD HL,PixelMasks
    XOR A
    RightPixel:
    RLC C
    JR NC,RightSkip
    OR [HL]
    RightSkip:
    INC HL
    DJNZ RightPixel
    LD [DE],A
    INC DE
    POP BC
    POP HL
    DJNZ ModeOne
    RET
    ModeZero:
    LD C,[HL]
    INC HL
    PUSH HL
    PUSH BC

    ; Two of the matrix's bits are a byte.
    LD B,4
    NextOne:
    XOR A
    LD HL,PixelMasks
    RLC C
    JR NC,SecondPixel
    LD A,[HL]
    SecondPixel:
    INC HL
    RLC C
    JR NC,Store
    OR [HL]
    Store:
    LD [DE],A
    INC DE
    DJNZ NextOne
    POP BC
    POP HL
    DJNZ ModeZero
    RET
.endproc

.else

;; Turns a character's matrix into masks of its pixels for the mode.
;; In: HL = the 8 bytes of the matrix; DE = where the masks go, 32, 16 or 8 bytes in modes 0, 1 and 2
;; Keeps: IX, IY
;; Also: SCR_UNPACK (SOFT968)
.proc ExpandCharacter
    CALL GetMode
    JR C,ModeZero
    JR Z,ModeOne
    LD BC,CHARACTER_LINES               ; mode 2: a matrix has the masks
    LDIR
    RET
    ModeOne:
    LD BC,2<<8|$88                      ; two bytes a line, and the leftmost pixel's mask
    JR Expand
    ModeZero:
    LD BC,4<<8|$AA                      ; four bytes a line
    Expand:
    LD A,CHARACTER_LINES
    NextRow:
    PUSH AF
    PUSH HL
    LD L,[HL]                           ; L = the matrix's bits, and H = the bytes a line
    LD H,B
    NextOne:
    XOR A
    NextPixel:
    RLC L
    JR NC,Skip
    OR C
    Skip:
    RRC C
    JR NC,NextPixel                     ; until the mask is at the leftmost pixel again
    LD [DE],A
    INC DE
    DJNZ NextOne
    LD B,H
    POP HL
    INC HL
    POP AF
    DEC A
    JR NZ,NextRow
    RET
.endproc

.endif

.if MODEL = 464

;; Makes a matrix from a character on the screen: a bit is 1 where the pixel has a certain ink.
;; In: A = the encoded ink; H = the column; L = the row; DE = where the 8 bytes go
;; Keeps: IX, IY
;; Also: SCR_REPACK (SOFT968)
.proc CompressCharacter
    LD C,A
    CALL GetCharacterPosition
    CALL GetMode
    LD B,CHARACTER_LINES
    JR C,NextLineOfZero
    JR Z,NextLineOfOne

    ; Mode 2: a pixel in the ink is 0 after the exclusive or.
    NextLineOfTwo:
    LD A,[HL]
    XOR C
    CPL
    LD [DE],A
    INC DE
    CALL NextLine
    DJNZ NextLineOfTwo
    RET
    NextLineOfOne:
    PUSH HL
    PUSH DE
    PUSH HL
    LD A,[HL]
    XOR C
    LD HL,PixelMasks
    LD D,4
    LeftPixel:
    PUSH AF
    AND [HL]
    JR NZ,LeftStore
    SCF
    LeftStore:
    RL E
    INC HL
    POP AF
    DEC D
    JR NZ,LeftPixel
    POP HL
    CALL NextByte
    LD A,[HL]
    XOR C
    LD HL,PixelMasks
    LD D,4
    RightPixel:
    PUSH AF
    AND [HL]
    JR NZ,RightStore
    SCF
    RightStore:
    RL E
    INC HL
    POP AF
    DEC D
    JR NZ,RightPixel
    POP HL
    LD [HL],E
    EX DE,HL
    INC DE
    POP HL
    CALL NextLine
    DJNZ NextLineOfOne
    RET
    NextLineOfZero:
    PUSH HL
    PUSH DE
    LD D,4
    NextOne:
    LD A,[HL]
    PUSH HL
    XOR C
    PUSH AF
    LD HL,PixelMasks
    AND [HL]
    JR NZ,SecondPixel
    SCF
    SecondPixel:
    RL E
    POP AF
    INC HL
    AND [HL]
    JR NZ,Store
    SCF
    Store:
    RL E
    POP HL
    CALL NextByte
    DEC D
    JR NZ,NextOne
    POP HL
    LD [HL],E
    EX DE,HL
    INC DE
    POP HL
    CALL NextLine
    DJNZ NextLineOfZero
    RET
.endproc

.else

;; Makes a matrix from a character on the screen: a bit is 1 where the pixel has a certain ink.
;; In: A = the encoded ink; H = the column; L = the row; DE = where the 8 bytes go
;; Keeps: IX, IY
;; Also: SCR_REPACK (SOFT968)
.proc CompressCharacter
    LD C,A
    CALL GetCharacterPosition
    CALL GetMode
    LD B,CHARACTER_LINES
    JR C,CompressModeZero
    JR Z,NextLineOfOne

    ; Mode 2: a pixel in the ink is 0 after the exclusive or.
    NextLineOfTwo:
    LD A,[HL]
    XOR C
    CPL
    LD [DE],A
    INC DE
    CALL NextLine
    DJNZ NextLineOfTwo
    RET
    NextLineOfOne:
    PUSH BC
    PUSH HL
    PUSH DE
    CALL CompressByte
    CALL NextByte
    CALL CompressByte
    LD A,E
    POP DE
    LD [DE],A
    INC DE
    POP HL
    CALL NextLine
    POP BC
    DJNZ NextLineOfOne
    RET
.endproc

.endif

.if MODEL != 464

;; Puts the four pixels of a byte in mode 1 into a matrix's line.
;; In: HL = the byte's address; C = the encoded ink; E = the line so far
;; Out: E = the line, with 1 in bits 0 to 3 for a pixel in the ink; B = 0
;; Keeps: C, HL, IX, IY
.proc CompressByte
    LD D,$88
    LD B,4
    Next:
    LD A,[HL]
    XOR C
    AND D
    JR NZ,Store
    SCF
    Store:
    RL E
    RRC D
    DJNZ Next
    RET
.endproc

;; Does the lines of <CompressCharacter> in mode 0, and returns for it.
;; In: HL = the address of the character's first byte; C = the encoded ink; DE = where the bytes go; B = the lines
;; Keeps: C, IX, IY
.proc CompressModeZero
    PUSH BC
    PUSH HL
    PUSH DE
    LD B,4
    NextOne:
    LD A,[HL]
    XOR C
    AND $AA                             ; the byte's left pixel
    JR NZ,RightPixel
    SCF
    RightPixel:
    RL E
    LD A,[HL]
    XOR C
    AND $55                             ; and the right one
    JR NZ,Store
    SCF
    Store:
    RL E
    CALL NextByte
    DJNZ NextOne
    LD A,E
    POP DE
    LD [DE],A
    INC DE
    POP HL
    CALL NextLine
    POP BC
    DJNZ CompressModeZero
    RET
.endproc

.endif

.if MODEL = 464

;; Draws a horizontal line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x of the left end; BC = the x of the right end; HL = the y
;; Keeps: IX, IY
;; Also: SCR_HORIZONTAL (SOFT968)
.proc HorizontalLine
    PUSH AF
    PUSH HL
    LD A,D
    CPL
    LD H,A
    LD A,E
    CPL
    LD L,A
    INC HL
    ADD HL,BC
    INC HL                              ; HL = the number of pixels
    EX [SP],HL
    XOR A
    SUB E
    PUSH AF
    CALL GetDotPosition                 ; B = the pixels in a byte, less 1
    PUSH HL
    LD A,B
    CPL
    LD L,A                              ; minus the pixels in a byte
    LD H,$FF
    LD [MinusPixels],HL

    ; The pixels up to the end of the first byte.
    POP HL
    POP AF
    AND B
    LD B,A
    JR Z,OnBoundary
    EX [SP],HL
    JR First
    NextFirst:
    LD A,[DE]
    OR C
    LD C,A
    First:
    DEC HL
    LD A,H
    OR L
    JR Z,DrawFirst                      ; the line ends in this byte
    INC DE
    DJNZ NextFirst
    EX DE,HL
    POP HL
    POP AF
    LD B,A
    CALL WriteJump
    CALL NextByte
    NextWhole:
    PUSH HL
    LD HL,[MinusPixels]
    ADD HL,DE
    JR NC,Last                          ; less than a byte is left
    EX DE,HL
    POP HL
    LD C,$FF
    CALL WriteJump
    CALL NextByte
    JR NextWhole
    Last:
    LD A,E
    OR A
    JR Z,Done
    XOR A
    LD HL,PixelMasks
    AddPixel:
    OR [HL]
    INC HL
    DEC E
    JR NZ,AddPixel
    LD C,A
    POP HL
    JP WriteJump
    Done:
    POP HL
    RET
    DrawFirst:
    POP HL
    POP AF
    LD B,A
    JP WriteJump
    OnBoundary:
    POP DE
    POP AF
    LD B,A
    JR NextWhole
.endproc

.else

;; Draws a horizontal line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x of the left end; BC = the x of the right end; HL = the y
;; Keeps: IX, IY
;; Also: SCR_HORIZONTAL (SOFT968)
.proc HorizontalLine
    CALL SetSolidLine
    CALL DrawHorizontal
    JR RestoreLineStyle
.endproc

.endif

.if MODEL = 464

;; Draws a vertical line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Keeps: IX, IY
;; Also: SCR_VERTICAL (SOFT968)
.proc VerticalLine
    PUSH AF
    PUSH HL
    LD A,H
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    INC HL
    ADD HL,BC
    INC HL                              ; the number of pixels
    EX [SP],HL
    CALL GetDotPosition
    POP DE
    POP AF
    LD B,A
    Next:
    CALL WriteJump
    CALL PreviousLine
    DEC DE
    LD A,D
    OR E
    JR NZ,Next
    RET
.endproc

.else

;; Draws a vertical line in an ink, and in the write mode.
;; In: A = the encoded ink; DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Keeps: IX, IY
;; Also: SCR_VERTICAL (SOFT968)
.proc VerticalLine
    CALL SetSolidLine
    CALL DrawVertical
    ; Falls into RestoreLineStyle.
.endproc

.endif

.if MODEL != 464

;; Sets the graphics pen and the line mask back to what <SetSolidLine> saved.
;; Keeps: F, BC, DE, IX, IY
.proc RestoreLineStyle
    LD HL,[SavedLineStyle]
    LD A,L
    LD [Graphics::Pen],A
    LD A,H
    LD [Graphics::LineMask],A
    RET
.endproc

;; Sets the graphics pen and a line mask without gaps, and saves the ones that were set.
;; In: A = the encoded ink
;; Keeps: F, BC, DE, HL, IX, IY
.proc SetSolidLine
    PUSH HL
    LD HL,[Graphics::Pen]
    LD [Graphics::Pen],A
    LD A,[Graphics::LineMask]
    LD H,A
    LD A,$FF
    LD [Graphics::LineMask],A
    LD [SavedLineStyle],HL
    POP HL
    RET
.endproc

;; Draws a horizontal line with the graphics pen, the paper and the line mask.
;; In: DE = the x of the left end; BC = the x of the right end; HL = the y
;; Keeps: IX, IY
.proc DrawHorizontal
    SCF                                 ; a horizontal one
    CALL GetLineStart

    ; The pixels of a byte that are next to each other and have the same bit in the line mask are drawn at once.
    NextPart:
    RLC B
    LD A,C                              ; A = the mask of all the pixels to draw at once
    JR NC,NextPaperPixel
    NextPenPixel:
    DEC E
    JR NZ,PenPixel
    DEC D
    JR Z,DrawPen                        ; the last pixel
    PenPixel:
    RRC C
    JR C,DrawPen                        ; on to the next byte
    BIT 7,B
    JR Z,DrawPen                        ; on to the paper
    OR C
    RLC B
    JR NextPenPixel
    NextPaperPixel:
    DEC E
    JR NZ,PaperPixel
    DEC D
    JR Z,DrawPaper
    PaperPixel:
    RRC C
    JR C,DrawPaper
    BIT 7,B
    JR NZ,DrawPaper
    OR C
    RLC B
    JR NextPaperPixel
    DrawPaper:
    PUSH BC
    LD C,A
    LD A,[Graphics::Paper]
    LD B,A
    LD A,[Graphics::KeepBackground]
    OR A                                ; with a transparent background there is nothing to draw
    JR Draw
    DrawPen:
    PUSH BC
    LD C,A
    LD A,[Graphics::Pen]
    LD B,A
    XOR A                               ; zero = set
    Draw:
    CALL Z,WriteJump
    POP BC
    BIT 7,C                             ; C is at the leftmost pixel after the byte's last one
    CALL NZ,NextByte
    LD A,D
    OR E
    JR NZ,NextPart

    ; The next line goes on where this one has stopped in the mask.
    StoreLineMask:
    LD A,B
    LD [Graphics::LineMask],A
    RET
.endproc

;; Draws a vertical line with the graphics pen, the paper and the line mask.
;; In: DE = the x; HL = the y of the lower end; BC = the y of the upper end
;; Keeps: IX, IY
.proc DrawVertical
    OR A                                ; carry = clear: a vertical one
    CALL GetLineStart
    Next:
    RLC B
    LD A,[Graphics::Pen]
    JR C,Draw
    LD A,[Graphics::KeepBackground]
    OR A
    JR NZ,Drawn                         ; with a transparent background there is nothing to draw
    LD A,[Graphics::Paper]
    Draw:
    PUSH BC
    LD B,A
    CALL WriteJump
    POP BC
    Drawn:
    CALL PreviousLine
    DEC E
    JR NZ,Next
    DEC D
    JR NZ,Next
    JR DrawHorizontal::StoreLineMask
.endproc

;; Gets a line's length and where it starts.
;; In: DE = the x; HL = the y; BC = the other end's x if carry = set, or its y; carry = set for a horizontal line
;; Out: HL = the first pixel's address; C = its mask; B = the line mask; D, E = the number of pixels less 1, with 1
;;   added to each byte, for counting down with E first; A = B
;; Keeps: IX, IY
.proc GetLineStart
    PUSH HL
    JR NC,GetLength
    LD H,D
    LD L,E
    GetLength:
    OR A
    SBC HL,BC
    CALL Graphics::NegateHl
    INC H                               ; so that E can be counted down to 0 before D
    INC L
    EX [SP],HL
    CALL GetDotPosition
    LD A,[Graphics::LineMask]
    LD B,A
    POP DE
    RET
.endproc

.endif

;; The colors that the border and the inks have at the start: first the second colors, and then the first ones.
DefaultColors:
    .byte 4, 4, $0A, $13, $0C, $0B, $14, $15, $0D, 6, $1E, $1F, 7, $12, $19, 4, $17
    .byte 4, 4, $0A, $13, $0C, $0B, $14, $15, $0D, 6, $1E, $1F, 7, $12, $19, $0A, 7

.if MODEL = 464

    .res 9, $C7                         ; not used

.endif

.endscope
