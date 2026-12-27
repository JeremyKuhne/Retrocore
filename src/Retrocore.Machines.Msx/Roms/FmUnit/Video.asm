; retrocore: style=strict

;; Reading and writing the video chip, its sprites, and the start of the screen.
;;
;; The screen is in the mode in which each of its 768 places has its own pattern, so that every point can be drawn. The
;; list of the settings scrolls by a change of the names.

;; Sets the address in video RAM of the next byte.
;; In: HL = the address; A = 0 to read, <VIDEO_WRITE> to write
;; Keeps: BC, DE, HL
.proc SetVideoAddress
    CALL SetAddressOnly
    EI
    RET
.endproc

;; The same, but leaves interrupts disabled.
;; In: HL = the address; A = 0 to read, <VIDEO_WRITE> to write
;; Keeps: BC, DE, HL
.proc SetAddressOnly
    DI
    PUSH BC
    LD B,A
    LD A,L
    OUT [VdpControl],A
    LD A,H
    AND $3F
    OR B
    OUT [VdpControl],A
    POP BC
    RET
.endproc

;; Reads a byte of video RAM.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc ReadVideoByte
    XOR A
    CALL SetVideoAddress
    IN A,[VdpData]
    RET
.endproc

;; Reads the 8 bytes of a place.
;; In: HL = the address in video RAM; DE = where they go
;; Out: B = 0
;; Keeps: C, DE, HL
.proc ReadVideoCell
    PUSH DE
    XOR A
    CALL SetVideoAddress
    LD B,8
    NextByte:
    IN A,[VdpData]
    LD [DE],A
    INC DE
    PUSH DE                             ; waits for the video chip
    POP DE
    NOP
    NOP
    DJNZ NextByte
    POP DE
    RET
.endproc

;; Reads the same row of points of several places, beside each other.
;; In: HL = the address in video RAM; DE = where they go; B = how many places
;; Keeps: A, BC, DE, HL
.proc ReadVideoLine
    PUSH AF
    PUSH DE
    PUSH HL
    PUSH BC
    LD C,8
    NextPlace:
    CALL ReadVideoByte
    LD [DE],A
    INC DE
    LD A,C
    ADD A,L
    LD L,A
    DJNZ NextPlace
    POP BC
    POP HL
    POP DE
    POP AF
    RET
.endproc

;; Reads rows of points below each other in one column.
;; In: HL = the address in video RAM of the first; C = its row on the screen; B = how many; DE = where they go
;; Keeps: BC, DE, HL
.proc ReadVideoColumn
    PUSH BC
    PUSH DE
    PUSH HL
    SetAddress:
    XOR A
    CALL SetVideoAddress
    NextByte:
    IN A,[VdpData]
    LD [DE],A
    INC DE
    INC C
    LD A,C
    CALL NextRowAddress
    JR Z,NextCell
    DJNZ NextByte
    JR Done
    NextCell:
    DJNZ SetAddress
    Done:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Reads bytes of video RAM.
;; In: HL = the address; B = how many; DE = where they go
;; Out: DE = the address after them
;; Keeps: A, BC, HL
.proc ReadVideoBlock
    PUSH AF
    PUSH BC
    XOR A
    CALL SetVideoAddress
    NextByte:
    IN A,[VdpData]
    LD [DE],A
    INC DE
    PUSH DE                             ; waits for the video chip
    POP DE
    NOP
    NOP
    DJNZ NextByte
    POP BC
    POP AF
    RET
.endproc

;; Writes a byte to video RAM.
;; In: HL = the address; A = the byte
;; Keeps: A, BC, DE, HL
.proc WriteVideoByte
    PUSH AF
    LD A,VIDEO_WRITE
    CALL SetVideoAddress
    POP AF
    OUT [VdpData],A
    RET
.endproc

;; Writes the 8 bytes of a place.
;; In: HL = the address in video RAM; DE = where they are
;; Out: B = 0
;; Keeps: C, DE, HL
.proc WriteVideoCell
    PUSH DE
    LD A,VIDEO_WRITE
    CALL SetVideoAddress
    LD B,8
    NextByte:
    LD A,[DE]
    INC DE
    OUT [VdpData],A
    PUSH DE                             ; waits for the video chip
    POP DE
    NOP
    NOP
    DJNZ NextByte
    POP DE
    RET
.endproc

;; Writes the same row of points of several places, beside each other.
;; In: HL = the address in video RAM; DE = where they are; B = how many places
;; Keeps: BC, DE, HL
.proc WriteVideoLine
    PUSH DE
    PUSH HL
    PUSH BC
    LD C,8
    NextPlace:
    LD A,[DE]
    INC DE
    CALL WriteVideoByte
    LD A,C
    ADD A,L
    LD L,A
    DJNZ NextPlace
    POP BC
    POP HL
    POP DE
    RET
.endproc

;; Writes rows of points below each other in one column.
;; In: HL = the address in video RAM of the first; C = its row on the screen; B = how many; DE = where they are
;; Keeps: BC, DE, HL
.proc WriteVideoColumn
    PUSH BC
    PUSH DE
    PUSH HL
    SetAddress:
    LD A,VIDEO_WRITE
    CALL SetVideoAddress
    NextByte:
    LD A,[DE]
    OUT [VdpData],A
    INC DE
    INC C
    LD A,C
    CALL NextRowAddress
    JR Z,NextCell
    DJNZ NextByte
    JR Done
    NextCell:
    DJNZ SetAddress
    Done:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Writes bytes to video RAM.
;; In: HL = the address; B = how many; DE = where they are
;; Out: DE = the address after them
;; Keeps: A, BC, HL
.proc WriteVideoBlock
    PUSH AF
    PUSH BC
    LD A,VIDEO_WRITE
    CALL SetVideoAddress
    NextByte:
    LD A,[DE]
    INC DE
    OUT [VdpData],A
    PUSH DE                             ; waits for the video chip
    POP DE
    NOP
    NOP
    DJNZ NextByte
    POP BC
    POP AF
    RET
.endproc

;; Writes a register of the video chip.
;; In: B = the register; A = its value
;; Keeps: BC, DE, HL
.proc SetVideoRegister
    DI
    PUSH AF
    IN A,[VdpControl]                   ; reads the status, so that the chip takes the first byte as one
    POP AF
    OUT [VdpControl],A
    LD A,B
    AND 7
    OR VIDEO_REGISTER
    OUT [VdpControl],A
    EI
    RET
.endproc

;; Sets the registers of the video chip, with the screen off.
.proc SetUpVideo
    LD A,[FirstVideoRegisters+1]
    LD [VideoMode],A
    LD DE,FirstVideoRegisters
    LD B,0
    NextRegister:
    LD A,[DE]
    CALL SetVideoRegister
    INC DE
    INC B
    LD A,B
    CP 8
    JR NZ,NextRegister
    RET
.endproc

;; The registers of the video chip: a pattern for each place, sprites of 8 by 8 points, and the addresses above.
FirstVideoRegisters:
    .byte 2, $A0                        ; the screen off, with its interrupts
    .byte VIDEO_NAMES / $400
    .byte VIDEO_COLORS / $40 | $7F
    .byte VIDEO_PATTERNS / $800 | 3
    .byte VIDEO_SPRITE_TABLE / $80
    .byte VIDEO_SPRITES / $800
    .byte $0E                           ; a gray border

;; Fills video RAM, 256 bytes at a time.
;; In: HL = the address; C = how many times 256; D = the byte
;; Out: B = 0; HL = the address after them; C = 0
;; Keeps: DE
.proc FillVideo
    LD B,0
    NextPage:
    PUSH BC
    LD A,VIDEO_WRITE
    CALL SetVideoAddress
    NextByte:
    LD A,D
    OUT [VdpData],A
    PUSH DE                             ; waits for the video chip
    POP DE
    INC HL
    DJNZ NextByte
    POP BC
    DEC C
    JR NZ,NextPage
    RET
.endproc

;; Writes to video RAM, 256 bytes at a time. Interrupts are off when it returns.
;; In: HL = the address; C = how many times 256; DE = where the bytes are
;; Out: B, C = 0; HL, DE = the addresses after them
.proc WriteVideoPages
    LD B,0
    LD A,VIDEO_WRITE
    CALL SetAddressOnly
    NextPage:
    PUSH BC
    NextByte:
    LD A,[DE]
    INC DE
    OUT [VdpData],A
    PUSH DE                             ; waits for the video chip
    POP DE
    INC HL
    NOP
    DJNZ NextByte
    POP BC
    DEC C
    JR NZ,NextPage
    RET
.endproc

;; Gives each place of the screen its own pattern: 0 to 255 in each third.
;; Out: BC = 0
.proc FillNames
    LD HL,VIDEO_NAMES
    LD BC,3                             ; B = 0, the pattern
    NextThird:
    PUSH BC
    LD A,VIDEO_WRITE
    CALL SetVideoAddress
    NextName:
    LD A,B
    OUT [VdpData],A
    PUSH DE                             ; waits for the video chip
    POP DE
    INC HL
    INC B
    JR NZ,NextName
    POP BC
    DEC C
    JR NZ,NextThird
    RET
.endproc

;; Clears all points.
.proc ClearPatterns
    LD C,24
    LD D,0
    LD HL,VIDEO_PATTERNS
    JP FillVideo
.endproc

;; Gives the whole screen a color.
;; In: D = the color
.proc FillColors
    LD C,24
    LD HL,VIDEO_COLORS
    JP FillVideo
.endproc

;; Clears the screen, and loads the sprites' patterns and the characters.
;; In: D = the screen's color
.proc SetUpScreen
    PUSH DE
    LD C,5                              ; the sprites' patterns and table
    LD D,0
    LD HL,VIDEO_SPRITES
    PUSH HL
    CALL FillVideo
    POP HL
    LD B,4*8
    LD DE,SpritePatterns
    CALL WriteVideoBlock
    POP DE
    CALL ClearScreen

    ; Put BASIC's ROM in page 0 to copy the characters. The last 96 are past the end of video RAM: they go
    ; on from address 0, into the patterns of the screen's top.
    CALL ShowBasicEntry
    PUSH BC
    PUSH DE
    LD C,8
    LD DE,[FONT_ADDRESS]
    LD HL,VIDEO_FONT
    CALL WriteVideoPages
    LD A,[KEYBOARD_TYPE]
    AND $0F
    LD [KeyboardType],A
    POP DE
    POP BC
    CALL HideBasicEntry

    ; Put the program's own characters in the place of the first 8.
    LD B,8*8
    LD DE,MonitorCharacters
    LD HL,VIDEO_FONT
    JP WriteVideoBlock
.endproc

;; The sprites' patterns.
SpritePatterns:
    ; 0: the pointer.
    .byte %00001000
    .byte %00001100
    .byte %11111110
    .byte %11111111
    .byte %11111110
    .byte %00001100
    .byte %00001000
    .byte %00000000
    ; 1: the beat.
    .byte %00000000
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %00000000
    ; 2: a key that is down.
    .byte %00000000
    .byte %00000000
    .byte %00011100
    .byte %00111110
    .byte %00111110
    .byte %00011100
    .byte %00000000
    .byte %00000000
    ; 3: the cursor in the file's name.
    .byte %00000000
    .byte %00010000
    .byte %00111000
    .byte %01111100
    .byte %11111110
    .byte %00000000
    .byte %00000000
    .byte %00000000

;; The program's own characters, 0 to 7.
MonitorCharacters:
    ; 0: a square.
    .byte %00000000
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %01111110
    .byte %00000000
    ; 1: a block of 5 points.
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    ; 2: a line at the left.
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    .byte %10000000
    ; 3: the left end of a bar.
    .byte %00000000
    .byte %01111111
    .byte %11111111
    .byte %11111111
    .byte %11111111
    .byte %11111111
    .byte %01111111
    .byte %00000000
    ; 4: the right end of a bar.
    .byte %00000000
    .byte %11111110
    .byte %11111111
    .byte %11111111
    .byte %11111111
    .byte %11111111
    .byte %11111110
    .byte %00000000
    ; 5: a block of 5 points again.
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    .byte %11111000
    ; 6: a flat.
    .byte %10000000
    .byte %10000000
    .byte %10110000
    .byte %11001000
    .byte %10001000
    .byte %10010000
    .byte %11100000
    .byte %00000000
    ; 7: a sharp.
    .byte %01010000
    .byte %01011000
    .byte %01110000
    .byte %11011000
    .byte %01110000
    .byte %11010000
    .byte %01010000
    .byte %00000000

;; Shows the screen.
;; Keeps: AF, BC, DE, HL
.proc ShowScreen
    PUSH AF
    PUSH BC
    LD B,1
    LD A,[VideoMode]
    OR VIDEO_SCREEN_ON
    JR HideScreen::Set
.endproc

;; Turns the screen off. Nothing in the ROM calls it.
;; Keeps: AF, BC, DE, HL
.proc HideScreen
    PUSH AF
    PUSH BC
    LD B,1
    LD A,[VideoMode]
    AND <~VIDEO_SCREEN_ON
    Set:
    LD [VideoMode],A
    CALL SetVideoRegister
    POP BC
    POP AF
    RET
.endproc

;; Clears the screen.
;; In: D = its color
.proc ClearScreen
    PUSH DE
    CALL FillNames
    CALL ClearPatterns
    POP DE
    JP FillColors
.endproc

;; Goes on to the row of points below.
;; In: HL = a row's address in video RAM; A = the next row on the screen
;; Out: HL = the next row's; A = its row in its place, 0 to 7; zero = set if it is in the next line of places
;; Keeps: BC, DE
.proc NextRowAddress
    AND 7
    JR Z,NextCell
    INC L
    RET
    NextCell:
    PUSH AF
    INC H
    LD A,L
    SUB 7
    LD L,A
    POP AF
    RET
.endproc

;; Finds the four bytes of a sprite.
;; In: A = the sprite
;; Out: HL = their address in video RAM
;; Keeps: BC, DE
.proc FindSprite
    LD HL,VIDEO_SPRITE_TABLE
    RLCA
    RLCA
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H                               ; retrocore: ignore=unreachable -- never: the table is in one page
    GotAddress:
    RET
.endproc

;; Moves a sprite.
;; In: A = the sprite; B = its place down the screen; C = its place across
;; Keeps: AF, BC, DE, HL
.proc MoveSprite
    PUSH AF
    PUSH HL
    CALL FindSprite
    LD A,B
    DEC A                               ; the video chip counts from -1
    CALL WriteVideoByte
    INC HL
    LD A,C
    CALL WriteVideoByte
    POP HL
    POP AF
    RET
.endproc

;; Gives a sprite its pattern and color.
;; In: A = the sprite; B = the pattern; C = the color
;; Keeps: AF, BC, DE, HL
.proc SetSpriteLook
    PUSH AF
    PUSH HL
    CALL FindSprite
    INC HL
    INC HL
    LD A,B
    CALL WriteVideoByte
    INC HL
    LD A,C
    AND $0F
    CALL WriteVideoByte
    POP HL
    POP AF
    RET
.endproc

;; Reads the four bytes of a sprite, with its place down the screen as <MoveSprite> takes it.
;; In: A = the sprite; DE = where they go
;; Keeps: AF, BC, DE, HL
.proc ReadSprite
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH DE
    CALL FindSprite
    LD B,4
    CALL ReadVideoBlock
    POP DE
    EX DE,HL
    INC [HL]
    EX DE,HL
    POP HL
    POP BC
    POP AF
    RET
.endproc

;; Writes the four bytes of a sprite. Nothing in the ROM calls it.
;; In: A = the sprite; DE = where they are, as <ReadSprite> gives them
;; Keeps: AF, BC, DE, HL
.proc WriteSprite
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH DE
    CALL FindSprite
    EX DE,HL
    DEC [HL]
    EX DE,HL
    LD B,4
    CALL WriteVideoBlock
    POP DE
    EX DE,HL
    INC [HL]
    EX DE,HL
    POP HL
    POP BC
    POP AF
    RET
.endproc
