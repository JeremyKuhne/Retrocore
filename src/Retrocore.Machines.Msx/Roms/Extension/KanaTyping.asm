; retrocore: style=strict

;; Typing kana: the letters typed become kana, for the Japanese main ROMs' keyboard.
;;
;; Kana here are in hiragana, whose codes are $86 to $9F and $E0 to $FD, up to `PutKana`, which makes katakana of them,
;; $A6 to $BF and $C0 to $DD, while bit 7 of <ScreenFlags> is set. The marks for a voiced and a half voiced sound, $DE
;; and $DF, are characters of their own after the kana.

;; Puts a punctuation mark, for <TypeKana>. Some have another character in Japanese.
;; In: A = the character
.proc TypePunctuation
    ; The marks are on other keys in the layout that has the kana by their sound.
    LD HL,KeyboardLayout
    INC [HL]
    DEC [HL]
    LD B,8
    LD DE,KanaPunctuation
    LD HL,AsciiPunctuation
    JR Z,Compare
    LD HL,AsciiPunctuation2
    Compare:
    CP [HL]
    JR Z,Found
    INC HL
    INC DE
    DJNZ Compare
    ;; Puts the character in A, and starts a new kana.
    PutAndStart:
    CALL PutSyllable::PutCharacter
    JP TypeKana::Start
    Found:
    LD A,[DE]
    JR PutAndStart
.endproc

;; Puts a character typed into the keyboard's buffer. In the mode that <StartKana> sets, letters become kana: small ones
;; hiragana, and capitals katakana.
;; In: A = the character, zero = set to put it as it is, for a function key's text
.proc TypeKana
    PUSH AF
    CALL ClickKey
    POP AF
    JR Z,AsItIs

    ; Bit 0 of <ScreenFlags> is that mode.
    LD HL,ScreenFlags
    BIT 0,[HL]
    AsItIs:
    JP Z,PutSyllable::PutCharacter
    CP 'A'
    JR C,TypePunctuation
    CP 'Z' + 1
    JR C,Katakana
    CP 'a'
    JR C,TypePunctuation
    CP 'z' + 1
    JR NC,TypePunctuation
    RES 7,[HL]
    JR MakeCapital
    Katakana:
    SET 7,[HL]
    MakeCapital:
    CP 'a'
    JR C,Letter
    SUB 'a' - 'A'
    Letter:
    LD D,A
    CP 'X'
    JR Z,LongVowel
    LD A,[RomanCount]
    OR A
    JR NZ,HaveLetters

    ; No letters are waiting: a vowel is a kana, and a consonant waits.
    LD A,D
    CALL CheckVowel
    LD A,D
    JP NZ,PutSyllable::PutVowel
    CALL FindKana::GetLetterKind
    CP KIND_NONE
    RET NC                              ; Q does nothing
    LD A,D
    LD [RomanLetters],A
    LD A,1
    JR StoreCountJump
    LongVowel:
    LD A,$B0                            ; X is the mark for a long vowel
    JP TypePunctuation::PutAndStart
    HaveLetters:
    DEC A
    LD A,D
    JR NZ,ThirdLetter

    ; One letter is waiting: with a vowel they are a kana.
    SecondLetter:
    LD E,A
    CALL CheckVowel
    LD A,[RomanLetters]
    JR Z,NotVowel
    CALL PutSyllable
    JR Done
    NotVowel:
    CP E
    JR NZ,TwoConsonants
    CP 'N'
    JR NZ,DoubleLetter
    LD A,$FD                            ; NN is "n"
    CALL PutSyllable::PutKana
    Done:
    JP Start
    DoubleLetter:
    LD A,$8F                            ; a doubled consonant is the small "tsu", and one goes on waiting
    JR Put
    TwoConsonants:
    CP 'N'
    LD A,E
    JR NZ,KeepSecond
    CP 'Y'
    JR Z,KeepSecond
    LD [RomanLetters],A
    LD A,$FD                            ; N before another consonant is "n" too
    Put:
    JP PutSyllable::PutKana
    KeepSecond:
    LD [RomanLetters + 1],A
    LD A,2
    StoreCountJump:
    JR StoreCount

    ; Two letters are waiting. If this isn't a vowel, the first one is dropped.
    ThirdLetter:
    LD HL,RomanLetters
    LD D,[HL]
    INC HL
    LD B,[HL]
    LD C,A
    PUSH BC
    CALL CheckVowel
    POP BC
    JR NZ,ThreeLetters
    LD A,B
    LD [RomanLetters],A
    LD A,1
    LD [RomanCount],A
    LD A,C
    JP SecondLetter

    ; With Y between, most consonants give their "i" and a small "ya", "yu" or "yo".
    ThreeLetters:
    LD A,B
    CP 'Y'
    JR NZ,NotY
    LD A,D
    CP 'C'
    JR Z,Chi
    CP 'L'
    JR Z,PutSmallY
    CP 'F'
    JR Z,Fu
    CP 'W'
    JR Z,LastTwo
    LD E,'I'
    PUSH BC
    CALL PutSyllable
    JR SmallY
    Chi:
    LD A,$E1                            ; "chi"
    PutFirst:
    PUSH BC
    CALL PutSyllable::PutKana
    SmallY:
    POP BC
    JR PutSmallY
    Fu:
    LD A,$EC                            ; "fu"
    JR PutFirst
    NotY:
    LD A,B
    CP 'H'
    JR NZ,NotH
    LD A,D
    CP 'C'
    JR Z,ChiWithH
    CP 'D'
    JR Z,DoubleD
    CP 'T'
    JR Z,TeWithH
    CP 'S'
    JR NZ,LastTwo
    LD A,$9C                            ; "shi"
    JR PutThenVowel
    ChiWithH:
    LD A,$E1                            ; "chi"
    PutThenVowel:
    CALL PutSyllable::PutKana
    ;; Puts a small "ya" and so on, but for "i".
    ;; In: C = the vowel
    AfterFirst:
    LD A,C
    CP 'I'
    JR Z,Start
    ;; Puts the small "ya", "i", "yu", "e" or "yo".
    ;; In: C = the vowel
    PutSmallY:
    LD A,'J'
    LD E,C
    CALL PutSyllable::PutFromRow
    Start:
    XOR A
    StoreCount:
    LD [RomanCount],A
    RET
    DoubleD:
    LD A,$E3                            ; "te", and the mark for a voiced sound: "de"
    CALL PutSyllable::PutKana
    LD A,$DE
    JR PutThenSmallY
    TeWithH:
    LD A,$E3                            ; "te"
    PutThenSmallY:
    CALL PutSyllable::PutKana
    JR PutSmallY
    NotH:
    LD A,D
    CP 'T'
    JR NZ,LastTwo
    LD A,B
    CP 'S'
    JR NZ,LastTwo
    LD A,C
    CP 'U'
    JR NZ,LastTwo
    LD A,$E2                            ; "tsu"
    CALL PutSyllable::PutKana
    JR Start

    ; Others: the first letter is dropped.
    LastTwo:
    LD A,B
    LD E,C
    CALL PutSyllable
    JR Start
.endproc

;; Finds the kana of a consonant and a vowel.
;; In: A = the consonant's letter, whose low half in <LetterKinds> is a row of the kana, E = the vowel's letter
;; Out: A = the kana in hiragana
.proc FindKana
    CALL GetRow

    ; D = five times the row, and A its place there: 1 to 5.
    LD B,A
    ADD A,A
    ADD A,A
    ADD A,B
    LD D,A
    LD A,E
    CALL CheckVowel
    ADD A,D
    LD L,A
    LD A,D
    CP 3*5
    JR NC,Row3Up
    LD A,L
    SUB $90 - $20                       ; rows 0 to 2 are from $91 on
    RET
    Row3Up:
    CP 7*5
    JR NC,Row7Up
    LD A,L
    SUB $30                             ; and rows 3 to 6 from $E0 on
    RET
    Row7Up:
    LD A,L
    SUB 7*5
    LD BC,FarRows
    JR ReadTable
    ;; Reads a letter's byte of <LetterKinds>.
    ;; In: A = the letter
    ;; Out: A = the byte
    ;; Keeps: DE
    GetLetterKind:
    LD BC,LetterKinds - 'A'
    ReadTable:
    LD L,A
    LD H,0
    ADD HL,BC
    LD A,[HL]
    RET
    ;; Gets the row of the kana that a consonant has: 0 for "Q", which stands for no consonant.
    ;; In: A = the consonant's letter
    ;; Out: A = the row
    ;; Keeps: DE
    GetRow:
    CALL GetLetterKind
    AND %1111
    RET
.endproc

;; Asks whether a letter is a vowel.
;; In: A = the letter
;; Out: zero = clear if it is, A = its place, 1 to 5 for A, I, U, E and O, or 0
;; Keeps: DE
.proc CheckVowel
    CALL FindKana::GetLetterKind
    SUB KIND_VOWEL
    CP 1
    JR C,NoVowel
    CP 5 + 1
    RET C
    NoVowel:
    XOR A
    RET
.endproc

;; Puts the kana of a consonant and a vowel in the buffer.
;; In: A = the consonant's letter, E = the vowel's letter
.proc PutSyllable
    LD D,A
    CALL FindKana::GetLetterKind
    CP 10 + 1
    JR NC,Voiced

    ; Rows 1 to 10, without Y's and W's, have a kana for each vowel.
    LD A,D
    JR PutRow

    ; G, Z, D and B are K, S, T and H with a mark.
    Voiced:
    CP KIND_VOICED + 1
    JR C,CheckP
    CP KIND_VOICED + 5 + 1
    JR NC,CheckP
    LD A,D
    CALL PutFromRow
    PutVoicedMark:
    LD A,$DE
    JR PutKana
    CheckP:
    LD A,D
    CP 'P'
    JR NZ,CheckJ
    LD A,'H'                            ; P has another mark
    CALL PutFromRow
    LD A,$DF
    JP PutKana
    CheckJ:
    CP 'J'
    JR NZ,CheckF
    LD A,$9C                            ; J is "shi" with a mark and, but for "ji", a small kana
    PUSH DE
    CALL PutKana
    CALL PutVoicedMark
    POP DE
    LD C,E
    JP TypeKana::AfterFirst
    CheckF:
    CP 'F'
    JR NZ,CheckY
    LD A,$EC                            ; F is "fu" and, but for "fu", a small vowel
    PUSH DE
    CALL PutKana
    ;; Pops DE, and puts a small vowel after "fu" and "vu", but for "u".
    PutSmallVowel:
    POP DE
    LD A,E
    CP 'U'
    RET Z
    PutSmallE:
    LD A,'L'
    PutRow:
    JR PutFromRow
    CheckY:
    CP 'Y'                              ; YE has a small "e"
    JR NZ,CheckW
    CALL PutFromRow
    LD A,E
    JR CheckE
    CheckW:
    CP 'W'                              ; and so have WE, and WI a small "i"
    JR NZ,CheckV
    CALL PutFromRow
    LD A,E
    CP 'I'
    JR Z,PutSmallE
    CheckE:
    CP 'E'
    RET NZ
    JR PutSmallE
    CheckV:
    CP 'V'
    JR NZ,PutVowelInE
    LD A,'U'                            ; V is "u" with a mark
    PUSH DE
    CALL PutVowel
    CALL PutVoicedMark
    JR PutSmallVowel
    ;; Puts a vowel.
    ;; In: A = its letter
    PutVowel:
    LD E,A
    ;; Puts a vowel, also for the consonants that are left.
    ;; In: E = its letter
    PutVowelInE:
    LD A,'Q'
    ;; Puts a consonant's and a vowel's kana.
    ;; In: A = the consonant's letter, E = the vowel's letter
    PutFromRow:
    CALL FindKana
    ;; Puts a kana, in katakana if <ScreenFlags> has bit 7 set.
    ;; In: A = the kana in hiragana
    ;; Keeps: BC, DE
    PutKana:
    LD HL,ScreenFlags
    BIT 7,[HL]
    JR Z,PutCharacter
    CP $E0
    JR C,FirstHalf
    SUB $E0-$C0
    JR PutCharacter
    FirstHalf:
    CP $A0                              ; the marks stay
    JR NC,PutCharacter
    ADD A,$A6-$86
    ;; Puts a character in the keyboard's buffer, if there is room.
    ;; In: A = the character
    ;; Keeps: BC, DE
    PutCharacter:
    LD HL,[KeyBufferIn]
    LD [HL],A
    INC HL
    LD A,L
    CP <(KeyBuffer + 40)
    JR NZ,CheckRoom
    LD HL,KeyBuffer
    CheckRoom:
    LD A,[KeyBufferOut]
    CP L
    RET Z
    LD [KeyBufferIn],HL
    RET
.endproc

;; Clicks, once in an interrupt, if <KeyClickEnabled> says so.
;; Keeps: BC, DE, HL
.proc ClickKey
    LD A,[KeyClickEnabled]
    AND A
    RET Z
    LD A,[KeyClicked]
    AND A
    RET NZ
    LD A,SOUND_BIT*2 + 1
    LD [KeyClicked],A
    DI
    OUT [PpiControl],A
    LD A,10                             ; how long the sound output stays on
    Wait:
    DEC A
    JR NZ,Wait
    LD A,SOUND_BIT*2
    OUT [PpiControl],A
    EI
    RET
.endproc

;; Changes to the next alphabet, for the kana key: from Latin letters to the kana keys or, with SHIFT, to kana in Roman
;; letters; and from either back to Latin letters. The key's light is on for the kana keys.
;; Keeps: C, DE
.proc StartKana
    LD HL,ScreenFlags
    BIT 0,[HL]
    JR Z,CheckKanaKeys
    RES 0,[HL]
    XOR A
    JR SetLight
    CheckKanaKeys:
    LD A,[DeadKey]
    INC A
    JR Z,Store

    LD A,[NewKeys + 6]
    RRCA                                ; SHIFT, 0 if down
    JR C,KanaKeys
    XOR A
    LD [RomanCount],A
    SET 0,[HL]
    JR SetLight
    KanaKeys:
    LD A,$FF
    Store:
    LD [DeadKey],A

    ; Bit 7 of the sound chip's register 15 is 0 for the light.
    SetLight:
    PUSH AF
    LD A,15
    OUT [PsgSelect],A
    IN A,[PsgRead]
    AND %01111111
    LD B,A
    POP AF
    OR A
    LD A,%10000000
    JR Z,Write
    XOR A
    Write:
    OR B
    OUT [PsgWrite],A
    RET
.endproc

;; The characters that <TypePunctuation> changes, on a keyboard with the first layout.
AsciiPunctuation:
    .byte "*:]_?>{}"

;; As <AsciiPunctuation>, on a keyboard with the second layout.
AsciiPunctuation2:
    .byte $5C, "@>?[<{}"

;; What they become: the marks for a long vowel and a voiced sound, the full stop, the middle dot, the mark for a half
;; voiced sound, the comma, and the quotation marks.
KanaPunctuation:
    .byte $B0, $DE, $A1, $A5, $DF, $A4, $A2, $A3

;; Nothing reads this one. It would be the kind of "@".
UnusedKind:
    .byte $0A

;; What each letter from A to Z is: the low half is the row of the kana, for a consonant. <KIND_VOWEL> and the place are
;; for a vowel, and <KIND_VOICED> and the row for a voiced consonant. The values from $28 on are of the letters that the
;; code looks for by themselves, such as "Y", or that it has no kana for.
LetterKinds:
    .byte $15, $25, $28, $23, $18, $40, $21, $05
    .byte $16, $4B, $01, $0A, $06, $04, $19, $28
    .byte $80, $08, $02, $03, $17, $40, $49, $8C
    .byte $47, $22

;; The kana of the rows 7 to 11, five each, after a byte that isn't used: "ya", "ra", "wa", the small vowels, and the
;; small "ya", "yu" and "yo".
FarRows:
    .byte $FD, $F4, $92, $F5, $92
    .byte $F6, $F7, $F8, $F9, $FA
    .byte $FB, $FC, $93, $93, $93
    .byte $86, $87, $88, $89, $8A
    .byte $8B, $8C, $88, $8D, $8A
    .byte $8E
    .if MODEL = MODEL_FSA1WX
    .res 242, $FF
    .endif
