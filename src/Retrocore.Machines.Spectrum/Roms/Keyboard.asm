; retrocore: style=strict

;; The keyboard: finding the keys that are down, and their characters.

;; Finds the keys that are down.
;;
;; A key's number is from 0 to $27, its place in <KeyCharacters>. CAPS SHIFT is <CAPS_SHIFT_KEY> and SYMBOL SHIFT is
;; <SYMBOL_SHIFT_KEY>.
;;
;; Out: E = the key's number, or $FF for none; D = the shift key's with it, or $FF for none; zero = clear if there
;; are more than two keys, or two and neither of them a shift key
;; Keeps: IX
;; Also: KEY_SCAN (SPECROM)
.proc ScanKeys
    LD L,$2F                            ; the first half row's number, plus 8 for each of its keys
    LD DE,$FFFF
    LD BC,$FE00|UlaPort                 ; B selects the half row with CAPS SHIFT
    ;; Also: KEY_LINE (SPECROM)
    NextRow:
    IN A,[C]
    CPL                                 ; a key that is down is a 1 now
    AND KEYS_IN_ROW
    JR Z,RowDone
    LD H,A
    LD A,L
    ;; Also: KEY_3KEYS (SPECROM)
    NextKey:
    INC D                               ; D is not $FF if there were two already
    RET NZ                              ; three keys
    ;; Also: KEY_BITS (SPECROM)
    FindKey:
    SUB 8
    SRL H
    JR NC,FindKey
    LD D,E                              ; the one before
    LD E,A
    JR NZ,NextKey                       ; there are more in this half row
    ;; Also: KEY_DONE (SPECROM)
    RowDone:
    DEC L
    RLC B                               ; B comes to its start after eight
    JR C,NextRow

    ; One key, or CAPS SHIFT with another. CAPS SHIFT has the highest number, but its half row comes first.
    LD A,D
    INC A
    RET Z
    CP CAPS_SHIFT_KEY+1
    RET Z                               ; CAPS SHIFT with another
    CP SYMBOL_SHIFT_KEY+1
    RET Z                               ; SYMBOL SHIFT with another

    ; The later key can be SYMBOL SHIFT.
    LD A,E
    LD E,D
    LD D,A
    CP SYMBOL_SHIFT_KEY
    RET
.endproc

;; Reads the keyboard, for the interrupt: a new key's character, or one that repeats, goes to <LastKey>, and
;; <NEW_KEY> of <Flags> says so.
;;
;; There are two <KeySlots>, so that a key can go down before the last one is up. A slot is free with $FF in it, and
;; becomes so when its key has been up for five interrupts.
;; Also: KEYBOARD (SPECROM)
.proc ReadKeyboard
    CALL ScanKeys
    RET NZ                              ; too many keys
    LD HL,KeySlots
    ;; Also: K_ST_LOOP (SPECROM)
    NextSlot:
    BIT 7,[HL]
    JR NZ,SlotDone                      ; it is free
    INC HL
    DEC [HL]
    DEC HL
    JR NZ,SlotDone
    LD [HL],$FF
    ;; Also: K_CH_SET (SPECROM)
    SlotDone:
    LD A,L
    LD HL,KeySlots+.sizeof(KeySlot)
    CP L
    JR NZ,NextSlot
    CALL GetKeyCharacter                ; A = the key's character
    RET NC                              ; there is none

    ; The key can be in a slot already.
    LD HL,KeySlots
    CP [HL]
    JR Z,Repeat
    EX DE,HL
    LD HL,KeySlots+4
    CP [HL]
    JR Z,Repeat

    ; It goes in a free one, if there is one.
    BIT 7,[HL]
    JR NZ,NewKey
    EX DE,HL
    BIT 7,[HL]
    RET Z
    ;; Also: K_NEW (SPECROM)
    NewKey:
    LD E,A
    LD [HL],A
    INC HL
    LD [HL],KEY_UP_TIME
    INC HL
    LD A,[RepeatDelay]
    LD [HL],A
    INC HL
    LD C,[IY+KeyboardMode-ErrorNumber]
    LD D,[IY+Flags-ErrorNumber]
    PUSH HL
    CALL DecodeKey                      ; E = the main character, B = the shift key
    POP HL
    LD [HL],A
    ;; Also: K_END (SPECROM)
    Store:
    LD [LastKey],A
    SET NEW_KEY,[IY+Flags-ErrorNumber]
    RET
    ;; Also: K_REPEAT (SPECROM)
    Repeat:
    INC HL
    LD [HL],KEY_UP_TIME                 ; it is still down
    INC HL
    DEC [HL]
    RET NZ                              ; not yet
    LD A,[RepeatInterval]
    LD [HL],A
    INC HL
    LD A,[HL]
    JR Store
.endproc

;; Gets the main character of the keys that <ScanKeys> found.
;; In: DE = what it gives
;; Out: A = the character; B = the shift key, or $FF; carry = set if there is a character
;; Also: K_TEST (SPECROM)
.proc GetKeyCharacter
    LD B,D
    LD D,0
    LD A,E
    CP CAPS_SHIFT_KEY
    RET NC                              ; nothing, or CAPS SHIFT alone
    CP SYMBOL_SHIFT_KEY
    JR NZ,Look
    BIT 7,B
    RET NZ                              ; SYMBOL SHIFT alone
    ;; Also: K_MAIN (SPECROM)
    Look:
    LD HL,KeyCharacters
    ADD HL,DE
    LD A,[HL]
    SCF
    RET
.endproc

;; Gets the character that a key gives in the keyboard's mode, with a shift key or without.
;; In: E = the key's main character; B = the shift key, or $FF; C = <KeyboardMode>; D = <Flags>
;; Out: A = the character
;; Also: K_DECODE (SPECROM)
.proc DecodeKey
    LD A,E
    CP '9'+1
    JR C,Digit
    DEC C                               ; 1 is the extended mode, 2 graphics
    JP M,Letter
    JR Z,ExtendedLetter

    ; Graphics: the letters are the user's characters.
    ADD A,FIRST_USER_GRAPHIC-'A'
    RET
    ;; Also: K_E_LET (SPECROM)
    ExtendedLetter:
    LD HL,ExtendedLetters-'A'
    INC B                               ; $FF is no shift key
    JR Z,LookUp
    LD HL,ExtendedShiftLetters-'A'
    ;; Also: K_LOOK_UP (SPECROM)
    LookUp:
    LD D,0
    ADD HL,DE
    LD A,[HL]
    RET
    ;; Also: K_KLC_LET (SPECROM)
    Letter:
    LD HL,SymbolLetters-'A'
    BIT 0,B                             ; CAPS SHIFT's number is odd, as is $FF
    JR Z,LookUp
    BIT KEY_L_MODE,D
    JR Z,Command
    BIT CAPS_LOCK,[IY+MoreFlags-ErrorNumber]
    RET NZ
    INC B
    RET NZ
    ADD A,'a'-'A'
    RET
    ;; Also: K_TOKENS (SPECROM)
    Command:
    ADD A,Token::NEW-'A'                ; the commands are in the order of the letters
    RET
    ;; Also: K_DIGIT (SPECROM)
    Digit:
    CP '0'
    RET C                               ; ENTER, a space, or the two shift keys
    DEC C
    JP M,PlainDigit
    JR NZ,GraphicDigit

    ; The extended mode: a color, or with SYMBOL SHIFT a word.
    LD HL,ExtendedSymbolDigits-'0'
    BIT 5,B                             ; SYMBOL SHIFT's number has bit 5 clear
    JR Z,LookUp
    CP '8'
    JR NC,BrightOrFlash
    SUB '0'-$10                         ; $10 to $17 for the paper
    INC B
    RET Z
    ADD A,8                             ; $18 to $1F for the ink, with CAPS SHIFT
    RET
    ;; Also: K_8___9 (SPECROM)
    BrightOrFlash:
    SUB '8'-2                           ; 2 for 8, BRIGHT 0, and 3 for 9, BRIGHT 1
    INC B
    RET Z
    ADD A,$FE                           ; 0 and 1 with CAPS SHIFT: FLASH 0 and FLASH 1
    RET
    ;; Also: K_GRA_DGT (SPECROM)
    GraphicDigit:
    LD HL,ShiftDigits-'0'
    CP '9'
    JR Z,LookUp
    CP '0'
    JR Z,LookUp
    AND 7
    ADD A,$80                           ; the blocks, of four squares
    INC B
    RET Z
    XOR $0F                             ; with CAPS SHIFT, the other squares
    RET
    ;; Also: K_KLC_DGT (SPECROM)
    PlainDigit:
    INC B
    RET Z
    BIT 5,B                             ; CAPS SHIFT's has it set
    LD HL,ShiftDigits-'0'
    JR NZ,LookUp

    ; SYMBOL SHIFT: most are $10 below the digit, as on a typewriter.
    SUB $10
    CP '"'
    JR Z,AtSign
    CP ' '
    RET NZ
    LD A,'_'
    RET
    ;; Also: K_AT_CHAR (SPECROM)
    AtSign:
    LD A,'@'
    RET
.endproc
