; retrocore: style=strict

;; The picture `HELLO THERE I'M A +3`, which `COPY RANDOMIZE` shows. The manual doesn't mention it.

;; Shows <HiddenPicture> in colors that change, for ever, if C, J and L are held down.
;; Errors: Nonsense in BASIC, if they aren't
.proc ShowHiddenPicture
    LD C,64                             ; how often it looks, in 256s
    NextRound:
    LD B,0
    Look:
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    BIT 3,A                             ; C
    JR NZ,NotHeld
    LD A,ENTER_ROW
    IN A,[UlaPort]
    BIT 3,A                             ; J
    JR NZ,NotHeld
    BIT 1,A                             ; L
    JR Z,Held
    NotHeld:
    DJNZ Look
    DEC C
    JR NZ,NextRound
    CALL RaiseError
    .byte ErrorCode::NONSENSE
    Held:
    XOR A
    OUT [UlaPort],A
    LD HL,Colors                        ; black on black
    LD DE,Colors+1
    LD BC,24*COLUMNS-1
    LD [HL],0
    LDIR
    LD HL,Screen                        ; every dot in the ink's color
    LD DE,Screen+1
    LD BC,SCREEN_SIZE-1-24*COLUMNS
    LD [HL],$FF
    LDIR
    LD C,WHITE
    NextColor:
    LD A,C
    AND WHITE
    JR NZ,HaveColor
    INC C
    JR NextColor
    HaveColor:
    LD D,>Colors
    LD HL,HiddenPicture
    NextSquare:
    LD E,[HL]
    PUSH AF
    LD A,E
    OR A
    JR NZ,Square
    INC D                               ; the next third of the screen
    LD A,D
    CP >Colors+3
    JR NZ,SameColor
    POP AF
    INC C                               ; the next color for the first square
    JR NextColor
    SameColor:
    POP AF
    JR Done
    Square:
    POP AF
    AND WHITE
    OR A
    JR NZ,ColorSquare
    LD A,WHITE                          ; no square is black
    ColorSquare:
    LD [DE],A
    DEC A
    Done:
    INC HL
    JR NextSquare
.endproc

;; The squares of the picture that are colored, each as the low byte of its address in <Colors>, with a 0 after each
;; third of the screen.
HiddenPicture:
    .byte $21,$41,$61,$81,$A1,$C1,$E1,$82,$83,$84,$25,$45,$65,$85,$A5,$C5
    .byte $E5,$27,$47,$67,$87,$A7,$C7,$E7,$28,$29,$2A,$2B,$88,$89,$8A,$E8
    .byte $E9,$EA,$EB,$2D,$4D,$6D,$8D,$AD,$CD,$ED,$EE,$EF,$F0,$F1,$33,$53
    .byte $73,$93,$B3,$D3,$F3,$F4,$F5,$F6,$F7,$59,$79,$99,$B9,$D9,$3A,$3B
    .byte $3C,$3D,$FA,$FB,$FC,$FD,$5E,$7E,$9E,$BE,$DE
    .byte 0

    .byte $21,$22,$23,$24,$25,$43,$63,$83,$A3,$C3,$E3,$27,$47,$67,$87,$A7
    .byte $C7,$E7,$88,$89,$8A,$2B,$4B,$6B,$8B,$AB,$CB,$EB,$2D,$4D,$6D,$8D
    .byte $AD,$CD,$ED,$2E,$2F,$30,$31,$8E,$8F,$90,$EE,$EF,$F0,$F1,$33,$53
    .byte $73,$93,$B3,$D3,$F3,$34,$35,$36,$94,$95,$96,$57,$77,$B5,$D6,$F7
    .byte $39,$59,$79,$99,$B9,$D9,$F9,$3A,$3B,$3C,$3D,$9A,$9B,$9C,$FA,$FB
    .byte $FC,$FD
    .byte 0

    .byte $20,$40,$60,$80,$A0,$C0,$E0,$22,$24,$44,$64,$84,$A4,$C4,$E4,$45
    .byte $66,$47,$28,$48,$68,$88,$A8,$C8,$E8,$4C,$6C,$8C,$AC,$CC,$EC,$2D
    .byte $2E,$2F,$8D,$8E,$8F,$50,$70,$90,$B0,$D0,$F0,$94,$95,$96,$97,$98
    .byte $56,$76,$B6,$D6,$5A,$3B,$3C,$3D,$5E,$7E,$9D,$9C,$BE,$DE,$FD,$FC
    .byte $FB,$DA
    .byte 0
    .res $3A00 - *                      ; not used
