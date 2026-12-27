; retrocore: style=strict

;; Scrolling the list of the settings, and the sprites.
;;
;; The list has 16 lines of 27 places, two for each setting. A scroll moves the names and not the patterns, except that
;; a line that crosses from one third of the screen to the next takes its patterns with it: a line has the same names as
;; the one 8 lines below, so the line that leaves the screen, or the third, makes room for them.

;; Scrolls the list up by a line of places. The new last line is in <PatternBuffer>.
;; Keeps: AF, BC, DE, HL
.proc ScrollUp
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD BC,0<<8|3
    LD DE,15<<8|29
    LD A,E
    SUB C
    INC A
    LD [Width],A

    ; Save the names of the first line.
    LD D,B
    LD E,C
    CALL FindName
    CALL ReadNames
    PUSH HL

    ; Copy the patterns of line 8, the first of the second third, over those of line 0, whose names line 7 gets.
    LD D,0
    LD HL,VIDEO_PATTERNS
    CALL FindCell
    PUSH HL
    LD D,8
    LD HL,VIDEO_PATTERNS
    CALL FindCell
    POP DE
    LD A,[Width]
    LD B,A
    EX [SP],HL
    SCF
    CALL MoveNames
    EX [SP],HL
    CALL CopyCells

    ; Move the other names. Then HL is the last line's.
    EX DE,HL
    POP HL
    LD B,14
    NextLine:
    SCF
    CALL MoveNames
    DJNZ NextLine

    ; Draw the last line with the patterns that line 8 had, and give it the names of the first.
    EX DE,HL
    PUSH DE
    CALL WriteRowBuffer
    POP HL
    CALL WriteNames
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Reads the names of a line of the list to <ValueText>.
;; In: HL = the first name's address in video RAM
;; Keeps: DE, HL
.proc ReadNames
    PUSH DE
    CALL GetNameBuffer
    CALL ReadVideoBlock
    POP DE
    RET
.endproc

;; Writes <PatternBuffer> to a line of the list.
;; In: HL = the first pattern's address in video RAM
.proc WriteRowBuffer
    LD A,[Width]
    RLCA
    RLCA
    RLCA
    LD B,A
    LD DE,[PatternBuffer]
    CALL WriteVideoBlock
    CALL FindColors
    LD DE,[PatternBuffer]
    INC D                               ; the colors
    JP WriteVideoBlock
.endproc

;; Writes the names in <ValueText> to a line of the list.
;; In: HL = the first name's address in video RAM
.proc WriteNames
    CALL GetNameBuffer
    JP WriteVideoBlock
.endproc

;; Gives what the block routines take for the names of a line.
;; Out: B = how many; DE = their address
.proc GetNameBuffer
    LD A,[Width]
    LD B,A
    LD DE,[ValueText]
    RET
.endproc

;; Scrolls the list down by a line of places. The new first line is in <PatternBuffer>.
;; Keeps: AF, BC, DE, HL
.proc ScrollDown
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD BC,15<<8|3
    LD DE,0<<8|29
    LD A,E
    SUB C
    INC A
    LD [Width],A

    ; Save the names of the last line.
    LD D,B
    LD E,C
    CALL FindName
    CALL ReadNames
    PUSH HL

    ; Copy the patterns of line 7, the last of the first third, over those of line 15, whose names line 8 gets.
    LD D,7
    LD HL,VIDEO_PATTERNS
    CALL FindCell
    PUSH HL
    LD D,15
    LD HL,VIDEO_PATTERNS
    CALL FindCell
    EX DE,HL
    POP HL
    LD A,[Width]
    LD B,A
    EX [SP],HL
    OR A
    CALL MoveNames
    EX [SP],HL
    CALL CopyCells

    ; Move the other names. Then HL is the first line's.
    EX DE,HL
    POP HL
    LD B,14
    NextLine:
    OR A
    CALL MoveNames
    DJNZ NextLine

    ; Draw the first line with the patterns that line 7 had, and give it the names of the last.
    EX DE,HL
    PUSH DE
    CALL WriteRowBuffer
    POP HL
    CALL WriteNames
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Scrolls the list up to show the setting after the last one shown, if there is one: a line of places that is clear and
;; one with the setting.
;; Keeps: AF
.proc ShowNextRow
    PUSH AF
    OR A
    CALL StepRows
    JR C,Return
    LD A,$15                            ; black on light blue
    CALL ClearRowBuffer
    CALL ScrollUp
    CALL DrawRow
    PUSH AF
    LD B,0                              ; shows the value without a change
    CALL ChangeValue
    POP AF
    CALL ScrollUp
    Return:
    POP AF
    RET
.endproc

;; Scrolls the list down to show the setting before the first one shown, if there is one.
;; Keeps: AF
.proc ShowPreviousRow
    PUSH AF
    SCF
    CALL StepRows
    JR C,Return
    LD A,$15
    CALL ClearRowBuffer
    CALL DrawRow
    PUSH AF
    LD B,0                              ; shows the value without a change
    CALL ChangeValue
    CALL ScrollDown
    LD A,$15
    CALL ClearRowBuffer
    CALL ScrollDown
    POP AF
    Return:
    POP AF
    RET
.endproc

;; Clears the list and draws its lower edge.
;; Keeps: AF
.proc ClearRows
    PUSH AF
    LD A,0
    CALL ClearRowBuffer
    LD B,15
    NextLine:
    CALL ScrollDown
    DJNZ NextLine
    LD DE,ListLayout
    CALL RunDrawing
    POP AF
    RET
.endproc

;; Shows the first 8 settings of the list, or fewer.
;; Keeps: RowPointer, PointerY
.proc FillRows
    LD HL,[RowPointer]
    PUSH HL
    LD HL,[PointerY]
    PUSH HL

    ; Put the pointer's place at the line above the list's last. Nothing that <ShowNextRow> calls reads it.
    LD HL,$2070
    LD [PointerY],HL
    LD B,8
    NextRow:
    PUSH BC
    CALL ShowNextRow
    POP BC
    DJNZ NextRow
    POP HL
    LD [PointerY],HL
    POP HL
    LD [RowPointer],HL
    RET
.endproc

;; Moves a sprite to its first place.
;; In: A = the sprite
;; Keeps: A, BC, DE, HL
.proc PlaceSprite
    PUSH HL
    PUSH BC
    CP SPRITES
    JR NC,Return
    LD HL,SpritePlaces
    CALL ReadTableWord
    CALL MoveSprite
    Return:
    POP BC
    POP HL
    RET
.endproc

;; The first places of the sprites: the X and the Y.
SpritePlaces:
    .byte $20, 8                        ; the pointer
    .byte $18, 0                        ; the voice screen's pointer
    .byte $70, $8B                      ; the beat
    .repeat 8
    .byte $10, $B9                  ; a key
    .endrepeat
    .byte $3C, $20                      ; the cursor in the file's name

;; Shows a sprite in its color.
;; In: A = the sprite
;; Keeps: AF, BC, DE, HL
.proc ShowSprite
    PUSH AF
    PUSH BC
    PUSH HL
    CP SPRITE_VOICE_POINTER
    JR Z,HideSprite::VoicePointer
    CP SPRITES
    JR NC,HideSprite::Return
    LD HL,SpriteLooks
    CALL ReadTableWord
    JR HideSprite::SetLook
.endproc

;; Makes a sprite transparent.
;; In: A = the sprite
;; Keeps: AF, BC, DE, HL
.proc HideSprite
    PUSH AF
    PUSH BC
    PUSH HL
    CP SPRITES
    JR NC,Return
    LD HL,SpriteLooks
    CALL ReadTableWord
    LD C,0
    SetLook:
    CALL SetSpriteLook
    Return:
    POP HL
    POP BC
    POP AF
    RET
    ;; The voice screen's pointer: white for the first voice, light yellow for the second.
    VoicePointer:
    PUSH AF
    LD A,[VoicePlace]
    LD C,$0F
    BIT 0,A
    JR Z,GotColor
    LD C,$0B
    GotColor:
    LD A,[SpriteLooks+2*SPRITE_VOICE_POINTER+1]
    LD B,A
    POP AF
    JR SetLook
.endproc

;; The sprites' colors and patterns.
SpriteLooks:
    .byte $0B, 0                        ; the pointer
    .byte $0F, 0                        ; the voice screen's pointer
    .byte $09, 1                        ; the beat
    .repeat 8
    .byte $0D, 2                    ; a key
    .endrepeat
    .byte $0B, 3                        ; the cursor in the file's name

;; Shows the pointer, and starts its blinking.
;; Keeps: AF, BC, DE, HL
.proc ShowPointer
    PUSH AF
    PUSH HL
    LD A,[Modes]
    SET MODE_CURSOR_BIT,A
    LD [Modes],A
    XOR A
    LD [BlinkClock],A
    LD A,[PointerSprite]
    CALL ShowSprite
    JR HidePointer::Return
.endproc

;; Hides the pointer.
;; Keeps: AF, BC, DE, HL
.proc HidePointer
    PUSH AF
    PUSH HL
    LD A,[Modes]
    RES MODE_CURSOR_BIT,A
    LD [Modes],A
    LD A,[PointerSprite]
    CALL HideSprite
    Return:
    POP HL
    POP AF
    RET
.endproc

;; Finds a line's <Row>.
;; In: A = the line
;; Out: RowPointer = HL = its address
;; Keeps: A, BC
.proc FindRow
    PUSH AF
    LD H,.sizeof(Row)
    CALL MultiplyByte
    LD DE,[RowTable]
    ADD HL,DE
    LD [RowPointer],HL
    POP AF
    RET
.endproc

;; Moves the pointer to the setting above, and scrolls the list if it isn't on the screen.
.proc MovePointerUp
    LD A,[ChosenRow]
    OR A
    RET Z
    DEC A
    LD C,A
    LD [ChosenRow],A
    LD A,[FirstShown]
    LD B,A
    LD A,C
    CP B
    JR NC,FindPlace
    CALL ShowPreviousRow
    FindPlace:
    CALL FindRow
    PUSH IX
    LD IX,[RowPointer]
    LD A,[IX+Row::VALUE_KIND]
    POP IX
    PUSH AF
    LD A,$80
    LD [BlinkClock],A
    LD A,SPRITE_POINTER
    LD DE,PointerY
    CALL ReadSprite

    ; Move the sprite, unless it is at the top.
    LD A,[DE]
    SUB 16
    JR C,CheckDivider
    LD [DE],A
    LD B,A
    INC DE
    LD A,[DE]
    LD C,A
    XOR A
    CALL MoveSprite
    CheckDivider:
    POP AF
    CP ValueKind::NONE
    JR Z,MovePointerUp
    RET
.endproc

;; Moves the pointer to the setting below, and scrolls the list if it isn't on the screen.
.proc MovePointerDown
    LD A,[ChosenRow]
    INC A
    LD C,A
    LD A,[LastRow]
    CP C
    RET C
    LD A,C
    LD [ChosenRow],A
    LD A,[LastShown]
    CP C
    JR NC,FindPlace
    PUSH BC
    CALL ShowNextRow
    POP BC
    FindPlace:
    LD A,C
    CALL FindRow
    PUSH IX
    LD IX,[RowPointer]
    LD A,[IX+Row::VALUE_KIND]
    POP IX
    PUSH AF
    LD A,$80
    LD [BlinkClock],A
    LD A,SPRITE_POINTER
    LD DE,PointerY
    CALL ReadSprite

    ; Move the sprite, unless it is at the bottom.
    LD A,[DE]
    ADD A,16
    CP $80
    JR NC,CheckDivider
    LD [DE],A
    LD B,A
    INC DE
    LD A,[DE]
    LD C,A
    XOR A
    CALL MoveSprite
    CheckDivider:
    POP AF
    CP ValueKind::NONE
    JR Z,MovePointerDown
    RET
.endproc

;; Marks a key that goes down on the picture of the keyboard, or takes its mark away.
;; In: D = the key, with bit 7 set for one that goes down
;; Keeps: HL
.proc MarkKey
    LD A,D
    PUSH AF
    AND $7F
    LD D,A
    POP AF
    RLCA
    JR NC,UnmarkKey
    PUSH HL
    CALL TakeKeyMark
    JR C,Return

    ; C = 56 points for each octave, less those of the keyboard's first.
    PUSH AF
    LD A,D
    AND %11110000
    SUB $10
    RRCA
    LD C,A
    SLA A
    SLA A
    SLA A
    SUB C
    LD C,A
    LD A,D
    AND $0F
    RLCA
    LD HL,KeyPlaces
    ADD A,L
    LD L,A
    JR NC,GotEntry
    INC H                               ; retrocore: ignore=unreachable -- never: the table is in one page
    GotEntry:
    LD A,[HL]
    ADD A,C
    LD C,A
    INC HL
    LD B,[HL]

    ; Put the last four marks higher, as the video chip shows only four sprites beside each other.
    POP AF
    CP 4
    JR C,Show
    PUSH AF
    LD A,B
    SUB 6
    LD B,A
    POP AF
    Show:
    CALL ShowKeyMark
    Return:
    POP HL
    RET
.endproc

;; Takes a free mark for a key.
;; In: D = the key
;; Out: carry = set if it has one or none is free; otherwise A = the mark, 0 to 7
;; Keeps: DE
.proc TakeKeyMark
    LD HL,ShownKeys
    LD BC,8<<8|0
    NextMark:
    LD A,[HL]
    CP D
    JR Z,None
    OR A
    JR NZ,NotFree
    LD C,B
    LD [FreeMark],HL
    NotFree:
    INC HL
    DJNZ NextMark
    LD A,C
    OR A
    JR Z,None
    LD HL,[FreeMark]
    LD [HL],D
    DEC A
    OR A
    RET
    None:
    SCF
    RET
.endproc

;; The place of each key of an octave on the picture: its X in the keyboard's first octave, and its Y, which is higher
;; for a black key. An X can be less than 0.
KeyPlaces:
    .byte $DB, $AC, $E0, $B9, $E5, $AC, $00, $00
    .byte $E8, $B9, $F0, $B9, $F3, $AC, $00, $00
    .byte $F8, $B9, $FC, $AC, $00, $B9, $00, $00
    .byte $05, $AC, $08, $B9, $10, $B9, $00, $00

;; Takes the mark of a key away.
;; In: D = the key
;; Keeps: HL
.proc UnmarkKey
    PUSH HL
    LD HL,ShownKeys
    LD B,8
    NextMark:
    LD A,[HL]
    XOR D
    JR Z,Found
    INC HL
    DJNZ NextMark
    JR Return
    Found:
    LD [HL],A
    DEC B
    LD A,B
    CALL HideKeyMark
    Return:
    POP HL
    RET
.endproc

;; Shows a mark of a key.
;; In: A = the mark, 0 to 7; B, C = its Y and X
;; Keeps: AF, BC, DE, HL
.proc ShowKeyMark
    PUSH AF
    PUSH BC
    ADD A,SPRITE_KEYS
    CALL MoveSprite
    LD BC,2<<8|$0D
    CALL SetSpriteLook
    POP BC
    POP AF
    RET
.endproc

;; Hides a mark of a key.
;; In: A = the mark, 0 to 7
;; Keeps: AF, BC, DE, HL
.proc HideKeyMark
    PUSH AF
    PUSH BC
    ADD A,SPRITE_KEYS
    LD BC,SPRITE_OFF_Y<<8|0
    CALL MoveSprite
    LD BC,2<<8|0
    CALL SetSpriteLook
    POP BC
    POP AF
    RET
.endproc

;; Hides the marks of all keys.
;; Keeps: AF, HL
.proc HideKeyMarks
    PUSH AF
    PUSH HL
    LD HL,ShownKeys
    LD A,8
    NextMark:
    DEC A
    CALL HideKeyMark
    LD [HL],0
    INC HL
    OR A
    JR NZ,NextMark
    POP HL
    POP AF
    RET
.endproc
