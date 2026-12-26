; retrocore: style=strict

;; Colors: INK, PAPER, FLASH, BRIGHT, INVERSE and OVER in the statements that print and draw, and BORDER.

;; Goes past a character, and does what <NextTemporaryColor::TakeTemporaryColors> does.
;; Also: CO_TEMP_1 (SPECROM)
.proc NextTemporaryColor
    RST $20
    ;; Takes colors, each with a `,` or `;` after it, and sends them to the current channel.
    ;; Errors: Nonsense in BASIC, Invalid colour
    ;; Also: CO_TEMP_2 (SPECROM)
    TakeTemporaryColors:
    CALL TakeTemporaryColor
    RET C
    RST $18
    CP ','
    JR Z,NextTemporaryColor
    CP ';'
    JR Z,NextTemporaryColor
    JP GetNumber::Nonsense
.endproc

;; Takes a color, if there is one here, and sends it to the current channel.
;; In: A = the character
;; Out: carry = set if there is none
;; Also: CO_TEMP_3 (SPECROM)
.proc TakeTemporaryColor
    CP Token::INK
    RET C
    CP Token::OVER+1
    CCF
    RET C
    PUSH AF
    RST $20
    POP AF
    ;; Does it for the keyword in A, with the text at the number after it.
    ;; Also: CO_TEMP_4 (SPECROM)
    Send:
    SUB Token::INK-Control::INK
    PUSH AF
    CALL GetNumber
    POP AF
    AND A
    CALL ReturnUnlessRunning
    PUSH AF
    CALL GetByte
    LD D,A
    POP AF
    RST $10
    LD A,D
    RST $10
    RET
.endproc

;; Sets a temporary color, as a control character asks for.
;;
;; 8 leaves what is on the screen, and 9, for INK and PAPER, is black or white, whichever shows better.
;; In: A = the control character, from <Control::INK> to <Control::OVER>; D = the number
;; Errors: Invalid colour
;; Also: CO_TEMP_5 (SPECROM)
.proc SetTemporaryColor
    SUB Control::PAPER
    ADC A,0                             ; INK goes to 0 with carry set, PAPER to 0 with it clear
    JR Z,InkOrPaper
    SUB Control::FLASH-Control::PAPER+1 ; so do FLASH and BRIGHT
    ADC A,0
    JR Z,FlashOrBright
    CP 1                                ; OVER is 2 here, INVERSE 1
    LD A,D
    LD B,1<<OVER_TEMPORARY
    JR NZ,InverseOrOver
    RLCA
    RLCA
    LD B,1<<INVERSE_TEMPORARY
    ;; Also: CO_TEMP_6 (SPECROM)
    InverseOrOver:
    LD C,A
    LD A,D
    CP 2
    JR NC,InvalidColor
    LD A,C
    LD HL,PrintFlags
    JR ChangeBits
    ;; Also: CO_TEMP_7 (SPECROM)
    InkOrPaper:
    LD A,D
    LD B,INK_BITS
    JR C,TestInkOrPaper
    RLCA
    RLCA
    RLCA
    LD B,PAPER_BITS
    ;; Also: CO_TEMP_8 (SPECROM)
    TestInkOrPaper:
    LD C,A
    LD A,D
    CP 10
    JR C,SetInkOrPaper
    ;; Also: REPORT_K (SPECROM)
    InvalidColor:
    RST $08
    .byte ErrorCode::INVALID_COLOR
    ;; Also: CO_TEMP_9 (SPECROM)
    SetInkOrPaper:
    LD HL,TemporaryColors
    CP 8
    JR C,Change
    LD A,[HL]
    JR Z,HaveContrast                   ; 8: the color stays, and the mask will hide it

    ; 9: white, or black if the other color is green or lighter.
    OR B
    CPL
    AND %100100                         ; only the other's bit isn't 0 already
    JR Z,HaveContrast
    LD A,B
    ;; Also: CO_TEMP_A (SPECROM)
    HaveContrast:
    LD C,A
    ;; Also: CO_TEMP_B (SPECROM)
    Change:
    LD A,C
    CALL ChangeBits
    LD A,7
    CP D
    SBC A,A                             ; $FF for 8 and 9
    CALL ChangeBits                     ; the mask
    RLCA
    RLCA
    AND %01010000                       ; the 9 flags' places
    LD B,A
    LD A,8
    CP D
    SBC A,A                             ; $FF for 9
    ;; Changes the bits in B of the byte at HL to those of A, and goes on to the next byte.
    ;; Out: A = B; HL is one more
    ;; Also: CO_CHANGE (SPECROM)
    ChangeBits:
    XOR [HL]
    AND B
    XOR [HL]
    LD [HL],A
    INC HL
    LD A,B
    RET
    ;; Also: CO_TEMP_C (SPECROM)
    FlashOrBright:
    SBC A,A                             ; $FF for FLASH, 0 for BRIGHT
    LD A,D
    RRCA
    LD B,FLASH_BIT
    JR NZ,TestFlashOrBright
    RRCA
    LD B,BRIGHT_BIT
    ;; Also: CO_TEMP_D (SPECROM)
    TestFlashOrBright:
    LD C,A
    LD A,D
    CP 8
    JR Z,SetFlashOrBright
    CP 2
    JR NC,InvalidColor
    ;; Also: CO_TEMP_E (SPECROM)
    SetFlashOrBright:
    LD A,C
    LD HL,TemporaryColors
    CALL ChangeBits
    LD A,C
    RRCA                                ; the 8's bit goes to the mask's
    RRCA
    RRCA
    JR ChangeBits
.endproc

;; The statement BORDER: also the paper of the lower screen, with black or white ink.
;; Errors: Invalid colour
;; Also: BORDER (SPECROM)
.proc BorderStatement
    CALL GetByte
    CP 8
    JR NC,SetTemporaryColor::InvalidColor
    OUT [UlaPort],A
    RLCA
    RLCA
    RLCA
    BIT 5,A                             ; green or lighter
    JR NZ,Store
    XOR INK_BITS                        ; white
    ;; Also: BORDER_1 (SPECROM)
    Store:
    LD [BorderColor],A
    RET
.endproc
