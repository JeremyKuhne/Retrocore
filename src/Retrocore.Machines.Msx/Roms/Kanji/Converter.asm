; retrocore: style=strict

;; THE CONVERTER OF SINGLE KANJI ($8000-$8C7F)
;;
;; This finds the kanji for a reading in the dictionary of Kanji/Dictionary.asm, and does conversions around it. It is
;; in page 2 and calls nothing outside, so programs that find the mark at $4020 can use it as well. All goes through
;; <KanjiConverter> at $BFF0, with the function in A.

;; Does a function of the converter.
;; In:    A = the function: 1 finds the kanji of level 1 for a reading, and 4 those of both levels; $0A makes JIS into
;;   shift JIS, and $0B the other way; $0C makes a character of one byte into JIS, and $0D the other way; $14 makes
;;   Roman letters into kana, HL = what the function works on
;; Out:   HL = what $0A to $0D give, and as it was for the others, A/carry = what the function gives, or $FF and set for
;;   a number without a function, such as 2 and 3
.proc RunConverter
    CP 1
    JP Z,FindLevel1
    CP 2
    JR Z,NotThere
    CP 3
    JR Z,NotThere
    CP 4
    JP Z,FindAll
    CP $0A
    JP Z,ToSjis
    CP $0B
    JP Z,ToJis
    CP $0C
    JP Z,FromSingle
    CP $0D
    JP Z,ToSingle
    CP $14
    JP Z,FromRomaji
    NotThere:
    LD A,$FF
    SCF
    RET
    ToSjis:
    CALL JisCodeToSjis
    RET
    ToJis:
    CALL SjisToJisCode
    RET
    FromSingle:
    CALL SingleCodeToJis
    RET
    ToSingle:
    CALL JisToSingleCode
    RET
    FindLevel1:
    PUSH BC
    PUSH HL
    PUSH DE
    PUSH HL
    CALL FindKanji
    POP HL
    CALL DropLevel2
    POP DE
    POP HL
    POP BC
    RET
    FindAll:
    PUSH BC
    PUSH HL
    PUSH DE
    CALL FindKanji
    POP DE
    POP HL
    POP BC
    RET
    FromRomaji:
    PUSH HL
    CALL RomajiToKana
    POP HL
    RET
.endproc

;; The vowels, in the order that kana have.
Vowels:
    .byte "AIUEO"

;; The consonants. X isn't one of them.
Consonants:
    .byte "KSTNHMYRWGZDBLCPFJVQ"

;; The kana for <Vowels>, as their places in the rows of kana in JIS.
VowelKana:
    .byte $22, $24, $26, $28, $2A

;; The kana for each consonant and vowel, 5 for each of <Consonants>, as places in the rows of kana in JIS; 0 is for
;; none. Then come the second ones, small kana mostly, for those that take two, 5 for each group of sounds.
SyllableKana:
    .byte $2B, $2D, $2F, $31, $33          ; KA KI KU KE KO
    .byte $35, $37, $39, $3B, $3D          ; SA SI SU SE SO
    .byte $3F, $41, $44, $46, $48          ; TA TI TU TE TO
    .byte $4A, $4B, $4C, $4D, $4E          ; NA NI NU NE NO
    .byte $4F, $52, $55, $58, $5B          ; HA HI HU HE HO
    .byte $5E, $5F, $60, $61, $62          ; MA MI MU ME MO
    .byte $64, $00, $66, $24, $68          ; YA, YU, YE as i and a small e, YO
    .byte $69, $6A, $6B, $6C, $6D          ; RA RI RU RE RO
    .byte $6F, $70, $26, $71, $72          ; WA WI WU WE WO
    .byte $2C, $2E, $30, $32, $34          ; GA GI GU GE GO
    .byte $36, $38, $3A, $3C, $3E          ; ZA ZI ZU ZE ZO
    .byte $40, $42, $45, $47, $49          ; DA DI DU DE DO
    .byte $50, $53, $56, $59, $5C          ; BA BI BU BE BO
    .byte $69, $6A, $6B, $6C, $6D          ; LA LI LU LE LO
    .byte $2B, $00, $2F, $00, $33          ; CA, CU, CO
    .byte $51, $54, $57, $5A, $5D          ; PA PI PU PE PO
    .byte $55, $55, $55, $55, $55          ; F: hu
    .byte $38, $38, $38, $38, $38          ; J: zi
    .byte $56, $56, $56, $56, $56          ; V: bu, or vu in katakana
    .byte $00, $2F, $2F, $2F, $2F          ; Q: none for QA, and ku
    .byte $00, $00, $00, $27, $00          ; not used: <PutYe> has the small e of YE itself
    .byte $21, $23, $00, $27, $29          ; small a, i, e, o after F and TS
    .byte $63, $23, $65, $27, $67          ; small ya, i, yu, e, yo after J, CH, SH and with Y
    .byte $6E, $23, $25, $27, $29          ; small wa, i, u, e, o after Q and with W
    .byte $21, $23, $25, $27, $29          ; small a, i, u, e, o after V

;; Function $14: makes Roman letters into kana, in place. It works for up to 255 letters that give up to 128 characters:
;; those after that overwrite the start of the text. A text of 256 letters or more isn't done, and the low byte of its
;; length becomes 0.
;; In:    HL = the parameters: the address of a work area, <ROMAJI_PLACE> and on; the address of the text, which is its
;;   length as a word and then the JIS code of each letter, low byte first; and a byte, which is 0 for katakana or
;;   anything else for hiragana
;; Out:   A = 0 if everything became kana or 1 if not, carry = set if not. The text's length is the new one.
;; Keeps: BC, DE, IX, IY
.proc RomajiToKana
    DI
    PUSH BC
    PUSH DE
    PUSH IX
    PUSH IY
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP IX
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP DE
    INC HL
    LD A,[HL]
    LD [IX + ROMAJI_HIRAGANA],A
    PUSH DE
    POP HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    EX DE,HL
    LD [IX + ROMAJI_LEFT + 1],B
    LD [IX + ROMAJI_LEFT],C
    LD [IX + ROMAJI_TEXT],E
    LD [IX + ROMAJI_OUTPUT],E
    LD [IX + ROMAJI_TEXT + 1],D
    LD [IX + ROMAJI_OUTPUT + 1],D
    LD [IX + ROMAJI_DONE],0
    LD [IX + ROMAJI_FAILED],0
    LD [IX + ROMAJI_LONE_CONSONANT],$FF
    LD [IX + ROMAJI_CONSONANT],$FF
    LD [IX + ROMAJI_MADE],A
    NextSyllable:
    LD A,[IX + ROMAJI_LEFT + 1]

    ; Three letters are tried first, then two and then one. What a try changes in the text is put back.
    AND A
    JP NZ,NotAll
    LD A,[IX + ROMAJI_LEFT]
    AND A
    JP Z,NotAll
    CP 1
    JR Z,TryOne
    CP 2
    JR Z,TryTwo
    LD [IX + ROMAJI_TRIED],3
    LD B,3
    CALL SaveLetters
    LD B,3
    CALL TrySyllable
    JR NC,Made
    LD B,3
    CALL RestoreLetters
    TryTwo:
    LD [IX + ROMAJI_TRIED],2
    LD B,2
    CALL SaveLetters
    LD B,2
    AND A
    CALL TrySyllable
    JR NC,Made
    LD B,2
    CALL RestoreLetters
    TryOne:
    LD [IX + ROMAJI_TRIED],1
    LD B,1
    CALL SaveLetters
    LD B,1
    AND A
    CALL TrySyllable
    JR NC,NotDouble
    LD B,1
    CALL RestoreLetters

    ; The letter is copied as it is.
    LD [IX + ROMAJI_FAILED],1
    CALL GetPlace
    LD A,[HL]
    INC HL
    LD B,[HL]
    CALL GetOutput
    LD [HL],A
    INC HL
    LD [HL],B
    LD B,1
    JR Advance

    ; If a consonant alone was copied before the same consonant with its vowel, it becomes a small tsu. What is
    ; overwritten is the last character of the result, so in K1KA it is the 1, as only a letter changes
    ; <ROMAJI_LONE_CONSONANT>. The result already says then that not everything could be done.
    Made:
    LD A,[IX + ROMAJI_LONE_CONSONANT]
    LD C,A
    CP $FF
    JR Z,NotDouble
    LD A,[IX + ROMAJI_CONSONANT]
    CP $FF
    JR Z,NotDouble
    CP C
    JR NZ,NotDouble
    CALL GetOutput
    DEC HL
    DEC HL
    LD A,$43                            ; small tsu
    LD [HL],A
    INC HL
    LD A,[IX + ROMAJI_HIRAGANA]
    LD C,$24                            ; the row of hiragana
    AND A
    JR NZ,PutRow
    LD C,$25                            ; the row of katakana
    PutRow:
    LD [HL],C
    LD [IX + ROMAJI_CONSONANT],$FF
    NotDouble:
    LD [IX + ROMAJI_LONE_CONSONANT],$FF
    Advance:
    LD A,[IX + ROMAJI_TRIED]
    SLA A
    LD L,A
    LD H,0
    ADD HL,DE
    EX DE,HL
    LD A,B
    LD B,[IX + ROMAJI_DONE]
    ADD A,B
    LD [IX + ROMAJI_DONE],A
    LD B,0
    LD C,[IX + ROMAJI_TRIED]
    PUSH HL
    LD L,[IX + ROMAJI_LEFT]
    LD H,[IX + ROMAJI_LEFT + 1]
    AND A
    SBC HL,BC
    LD [IX + ROMAJI_LEFT],L
    LD [IX + ROMAJI_LEFT + 1],H
    POP HL
    JP NZ,NextSyllable
    LD A,[IX + ROMAJI_FAILED]
    CP 1
    JR NZ,All
    NotAll:
    SCF
    LD A,1
    JR Finish
    All:
    XOR A

    ; The low byte of the length is in front of the text.
    Finish:
    LD D,[IX + ROMAJI_TEXT + 1]
    LD E,[IX + ROMAJI_TEXT]
    EX DE,HL
    LD B,[IX + ROMAJI_DONE]
    DEC HL
    DEC HL
    LD [HL],B
    POP IY
    POP IX
    POP DE
    POP BC
    EI
    RET
.endproc

;; Saves letters before they are tried.
;; In:    DE = the letters, B = their number, up to 3, IX = the work area
;; Keeps: DE, IX
.proc SaveLetters
    PUSH IX
    PUSH DE
    NextLetter:
    LD A,[DE]
    LD [IX + ROMAJI_SAVED],A
    INC DE
    INC IX
    LD A,[DE]
    LD [IX + ROMAJI_SAVED],A
    INC DE
    INC IX
    DJNZ NextLetter
    POP DE
    POP IX
    RET
.endproc

;; Puts back the letters that <SaveLetters> saved.
;; In:    DE = the letters, B = their number, IX = the work area
;; Keeps: DE, IX
.proc RestoreLetters
    PUSH IX
    PUSH DE
    NextLetter:
    LD A,[IX + ROMAJI_SAVED]
    LD [DE],A
    INC DE
    INC IX
    LD A,[IX + ROMAJI_SAVED]
    LD [DE],A
    INC DE
    INC IX
    DJNZ NextLetter
    POP DE
    POP IX
    RET
.endproc

;; Tries to make some letters into kana, and stores those.
;; In:    DE = the letters, B = their number, 1 to 3, IX = the work area
;; Out:   carry = clear and B = the number of kana; or carry = set and B = 0
;; Keeps: DE, IX, IY
.proc TrySyllable
    PUSH DE
    PUSH IX
    PUSH IY
    LD [IX + ROMAJI_PLACE],E
    LD [IX + ROMAJI_PLACE + 1],D
    LD [IX + ROMAJI_COUNT],B
    CALL GetPlace

    ; All must be letters, in row $23, and become capitals. If the last one was small, the first kana
    ; becomes a small one if it is a vowel, tu, ya, yu, yo or wa.
    NextLetter:
    INC HL
    LD A,[HL]
    DEC HL
    CP $23
    JP NZ,NoKana
    LD A,[HL]
    CP $41
    JP C,NoKana
    CP $5B
    JP C,Capital
    CP $61
    JP C,NoKana
    CP $7B
    JP NC,NoKana
    SUB $20
    LD [HL],A
    LD A,1
    LD [IX + ROMAJI_WAS_SMALL],A
    INC HL
    INC HL
    DEC B
    JR NZ,NextLetter
    JR HaveLetters
    Capital:
    LD [IX + ROMAJI_WAS_SMALL],0
    DEC B
    JR Z,HaveLetters
    INC HL
    INC HL
    JR NextLetter
    HaveLetters:
    CALL GetPlace
    CALL FindSyllable
    JR C,NoKana
    CALL GetOutput
    LD A,[IX + ROMAJI_WAS_SMALL]
    CP 1
    JR NZ,PutRows
    LD A,[HL]
    CP $22
    JR Z,MakeSmall
    CP $24
    JR Z,MakeSmall
    CP $26
    JR Z,MakeSmall
    CP $28
    JR Z,MakeSmall
    CP $2A
    JR Z,MakeSmall
    CP $44
    JR Z,MakeSmall
    CP $64
    JR Z,MakeSmall
    CP $66
    JR Z,MakeSmall
    CP $68
    JR Z,MakeSmall
    CP $6F
    JR Z,MakeSmall
    JR PutRows

    ; The small kana is in front of the usual one.
    MakeSmall:
    DEC A
    LD [HL],A
    PutRows:
    INC HL
    LD A,[IX + ROMAJI_HIRAGANA]
    CP 0
    JR Z,NextKatakana
    NextHiragana:
    LD A,$24
    LD [HL],A
    INC HL
    INC HL
    LD A,[IX + ROMAJI_COUNT]
    DEC A
    LD [IX + ROMAJI_COUNT],A
    JR NZ,NextHiragana
    AND A
    JR Return
    NextKatakana:
    LD A,$25
    LD [HL],A
    INC HL
    INC HL
    LD A,[IX + ROMAJI_COUNT]
    DEC A
    LD [IX + ROMAJI_COUNT],A
    JR NZ,NextKatakana
    AND A
    JR Return
    NoKana:
    XOR A
    LD B,A
    SCF
    Return:
    POP IY
    POP IX
    POP DE
    RET
.endproc

;; Finds the kana for some letters, and stores their places in the rows.
;; In:    HL = the letters, as capitals, IX = the work area, with their number in <ROMAJI_COUNT>
;; Out:   carry = clear and A/B = the number of kana; or carry = set if there are none
.proc FindSyllable
    LD A,[IX + ROMAJI_COUNT]
    CP 1
    JR Z,OneLetter
    CP 2
    JR Z,TwoOrThree
    CP 3
    JR Z,TwoOrThree
    JP NoSyllable

    ; A vowel, or a consonant that could be the first of two.
    OneLetter:
    LD A,[HL]
    CALL FindVowel
    JP C,TwoOrThree::Vowel
    CALL FindConsonant
    LD [IX + ROMAJI_LONE_CONSONANT],E
    JP NoSyllable
.endproc

;; Two instructions that nothing calls.
.proc NeverRun
    AND A
    RET
.endproc

;; Finds the kana for two or three letters that start with a consonant. It gives what <FindSyllable> does.
;; In:    HL = the letters, IX = the work area
.proc TwoOrThree
    LD A,[HL]
    CP 'N'
    JR Z,StartsWithN
    CALL FindConsonant
    JP C,NoSyllable
    INC HL
    INC HL

    ; With 5 times the number of the consonant in E and that of the vowel in C, the entry in <SyllableKana> is
    ; their sum.
    SecondLetter:
    LD A,[HL]
    CALL FindVowel
    JR C,ConsonantAndVowel
    PUSH DE
    CALL FindConsonant
    LD [IX + ROMAJI_SECOND],E
    POP DE
    JP C,NoSyllable
    INC HL
    INC HL
    LD A,[HL]
    CALL FindVowel
    JP NC,NoSyllable
    CALL ThreeLetters
    JP C,NoSyllable
    RET

    ; NN is n. The number of N comes without a search.
    StartsWithN:
    LD E,$0F
    LD D,0
    INC HL
    INC HL
    LD A,[HL]
    CP 'N'
    JR NZ,SecondLetter
    LD A,[IX + ROMAJI_TRIED]
    CP 2
    JP NZ,NoSyllable
    DEC HL
    DEC HL
    LD A,[HL]
    CALL GetOutput
    LD A,$73                            ; n
    LD [HL],A
    JP MadeOne
    Vowel:
    LD HL,VowelKana
    ADD HL,BC
    LD A,[HL]
    CALL GetOutput
    LD [HL],A
    JP MadeOne
    ConsonantAndVowel:
    LD A,[IX + ROMAJI_COUNT]
    CP 3
    JP Z,NoSyllable
    LD [IX + ROMAJI_CONSONANT],E
    LD H,B
    LD L,C
    ADD HL,DE
    LD A,L
    LD DE,SyllableKana
    ADD HL,DE
    CP $21                              ; 5 * 6 + 3: YE
    JP Z,PutYe
    CP $1F                              ; 5 * 6 + 1: YI
    JP Z,NoSyllable
    CP $50                              ; below that all are single kana
    JP C,PutOne
    CP $55                              ; 5 * 16 and on: F
    JP C,PutF
    CP $5A                              ; 5 * 17 and on: J
    JP C,PutJ
    CP $5F                              ; 5 * 18 and on: V
    JP C,PutV
    CP $64                              ; 5 * 19 and on: Q
    JP C,PutQ
    JP NoSyllable
    PutOne:
    LD A,[HL]
    AND A
    JP Z,NoSyllable
    CALL GetOutput
    LD [HL],A
    JP MadeOne

    ; FU is one kana, and the others get a small one, from 25 entries on.
    PutF:
    LD A,C
    CP 2
    JR Z,PutOne
    LD A,[HL]
    PUSH HL
    CALL GetOutput
    LD [HL],A
    POP HL
    LD A,L
    ADD A,$19
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CP 0
    JP Z,NoSyllable
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    JP MadeTwo

    ; The same with JI.
    PutJ:
    LD A,C
    CP 1
    JP Z,PutOne
    LD A,[HL]
    PUSH HL
    CALL GetOutput
    LD [HL],A
    POP HL
    LD A,L
    ADD A,$19
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CP 0
    JP Z,NoSyllable
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    JP MadeTwo
    PutV:
    LD A,[IX + ROMAJI_HIRAGANA]
    CP 0
    JR Z,PutVu
    LD A,[HL]
    PUSH HL
    CALL GetOutput
    LD [HL],A
    POP HL
    LD A,L
    ADD A,$1E
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CP 0
    JP Z,NoSyllable
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    JP MadeTwo

    ; Katakana has vu.
    PutVu:
    LD A,$74
    PUSH HL
    CALL GetOutput
    LD [HL],A
    POP HL
    LD A,C
    CP 2
    JR Z,MadeOne
    LD A,L
    ADD A,$1E
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    JR MadeTwo

    ; QU is one kana. The others get a small one, from 20 entries on. QA isn't done, as its entry is 0.
    PutQ:
    LD A,C
    CP 2
    JP Z,PutOne
    LD A,[HL]
    AND A
    JP Z,NoSyllable
    PUSH HL
    CALL GetOutput
    LD [HL],A
    POP HL
    LD A,L
    ADD A,$14
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CP 0
    JP Z,NoSyllable
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    JR MadeTwo
    PutYe:
    LD A,[HL]
    CALL GetOutput
    LD [HL],A
    LD A,$27
    INC HL
    INC HL
    LD [HL],A
    JR MadeTwo
.endproc

;; Says that a syllable has one kana.
;; In:    IX = the work area
;; Out:   A/B = 1, carry = clear
.proc MadeOne
    LD A,1
    LD B,A
    LD [IX + ROMAJI_COUNT],A
    LD [IX + ROMAJI_MADE],A
    AND A
    RET
.endproc

;; Says that a syllable has two kana.
;; In:    IX = the work area
;; Out:   A/B = 2, carry = clear
.proc MadeTwo
    LD A,2
    LD B,A
    LD [IX + ROMAJI_COUNT],A
    LD [IX + ROMAJI_MADE],A
    AND A
    RET
.endproc

;; Says that there are no kana for the letters.
;; Out:   carry = set
.proc NoSyllable
    SCF
    RET
.endproc

;; Finds the kana for two consonants and a vowel: TS, CH, SH, KW, GW, QW, and any but Y, W, F, V and Q with Y.
;; It gives what <FindSyllable> does.
;; In:    E = 5 times the first consonant's number, C = the vowel's, ROMAJI_SECOND = 5 times the second consonant's,
;;   IX = the work area
.proc ThreeLetters
    LD [IX + ROMAJI_CONSONANT],E
    LD A,[IX + ROMAJI_COUNT]
    CP 3
    JP NZ,NoThree
    LD A,[IX + ROMAJI_SECOND]
    CP 5 * 1                            ; S
    JR Z,SecondIsS
    CP 5 * 4                            ; H
    JR Z,SecondIsH
    CP 5 * 6                            ; Y
    JP Z,SecondIsY
    CP 5 * 8                            ; W
    JP Z,SecondIsW
    JP NoThree
    SecondIsS:
    LD A,E
    CP 5 * 2                            ; T
    JR Z,PutTs
    JP NoThree
    PutTs:
    LD A,$44                            ; tsu
    CALL GetOutput
    LD [HL],A
    LD A,C
    CP 2                                ; TSU is that alone
    JR NZ,PutTsSmall
    CALL MadeOne
    RET
    PutTsSmall:
    LD L,C
    LD H,B
    PUSH BC
    LD BC,SyllableKana
    ADD HL,BC
    POP BC
    LD A,L
    ADD A,SMALL_KANA + 5
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    CALL MadeTwo
    RET
    SecondIsH:
    LD A,E
    CP 5 * 14                           ; C
    JR Z,PutCh
    CP 5 * 1                            ; S
    JR Z,PutSh
    JP NoThree
    PutCh:
    LD A,$41                            ; chi
    CALL GetOutput
    LD [HL],A
    LD A,C
    CP 1
    JR NZ,PutChSmall
    CALL MadeOne
    RET
    PutChSmall:
    LD L,C
    LD H,B
    PUSH BC
    LD BC,SyllableKana
    ADD HL,BC
    POP BC
    LD A,L
    ADD A,SMALL_KANA + 10
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    CALL MadeTwo
    RET
    PutSh:
    LD A,$37                            ; shi
    CALL GetOutput
    LD [HL],A
    LD A,C
    CP 1
    JR NZ,PutShSmall
    CALL MadeOne
    RET
    PutShSmall:
    LD L,C
    LD H,B
    PUSH BC
    LD BC,SyllableKana
    ADD HL,BC
    POP BC
    LD A,L
    ADD A,SMALL_KANA + 10
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    CALL MadeTwo
    RET
    SecondIsY:
    LD A,E
    CP 5 * 6                            ; Y
    JP Z,NoThree
    CP 5 * 8                            ; W
    JP Z,NoThree
    CP 5 * 14                           ; C, which is as T
    JP NZ,NotC
    LD A,5 * 2
    JR PutWithY
    NotC:
    CP 5 * 16                           ; F
    JP Z,NoThree
    CP 5 * 18                           ; V
    JP Z,NoThree
    CP 5 * 19                           ; Q
    JP P,NoThree

    ; The kana with I, and a small one.
    PutWithY:
    INC A
    LD E,A
    LD HL,SyllableKana
    ADD HL,DE
    LD A,[HL]
    CALL GetOutput
    LD [HL],A
    LD HL,SyllableKana
    ADD HL,BC
    LD A,L
    ADD A,SMALL_KANA + 10
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    CALL MadeTwo
    RET
    SecondIsW:
    LD A,E
    CP 5 * 19                           ; Q
    JR Z,PutWithW
    CP 5 * 0                            ; K
    JR Z,PutWithW
    CP 5 * 9                            ; G
    JR Z,PutWithW
    JR NoThree

    ; The kana with U, and a small one.
    PutWithW:
    INC A
    INC A
    LD E,A
    XOR D
    LD HL,SyllableKana
    ADD HL,DE
    LD A,[HL]
    CALL GetOutput
    LD [HL],A
    LD HL,SyllableKana
    ADD HL,BC
    LD A,L
    ADD A,SMALL_KANA + 15
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    LD A,[HL]
    CALL GetOutput
    INC HL
    INC HL
    LD [HL],A
    CALL MadeTwo
    RET
.endproc

;; Says that there are no kana for the letters.
;; Out:   carry = set
.proc NoThree
    SCF
    RET
.endproc

;; Gets the address of the letters that are tried.
;; In:    IX = the work area
;; Out:   HL = the address
;; Keeps: AF, BC, DE
.proc GetPlace
    PUSH AF
    LD L,[IX + ROMAJI_PLACE]
    LD H,[IX + ROMAJI_PLACE + 1]
    POP AF
    RET
.endproc

;; Gets the address for the next kana.
;; In:    IX = the work area
;; Out:   HL = the address
;; Keeps: A, BC, DE
.proc GetOutput
    PUSH DE
    LD E,[IX + ROMAJI_DONE]
    SLA E
    LD D,0
    LD H,[IX + ROMAJI_OUTPUT + 1]
    LD L,[IX + ROMAJI_OUTPUT]
    ADD HL,DE
    POP DE
    RET
.endproc

; retrocore: ignore=keeps:A -- `AND A` leaves A as it was
;; Looks for a letter in <Vowels>.
;; In:    A = the letter
;; Out:   carry = set if it is one, with its number in C and B = 0, carry = clear and BC = 0 if not
;; Keeps: A, DE, HL
.proc FindVowel
    PUSH HL
    LD HL,Vowels
    LD BC,5
    CPIR
    JR NZ,NotFound
    PUSH AF
    LD A,4
    SUB C
    LD C,A
    POP AF
    POP HL
    SCF
    RET
    NotFound:
    AND A
    POP HL
    RET
.endproc

; retrocore: ignore=keeps:A -- `AND A` leaves A as it was
;; Looks for a letter in <Consonants>.
;; In:    A = the letter
;; Out:   carry = clear if it is one, DE = 5 times its number then
;; Keeps: A, HL
.proc FindConsonant
    PUSH HL
    LD HL,Consonants
    LD BC,20
    CPIR
    JR NZ,NotFound
    PUSH AF
    LD A,$13
    SUB C
    LD C,A
    SLA C
    SLA C
    ADD A,C
    LD E,A
    LD A,0
    LD D,A
    POP AF
    POP HL
    AND A
    RET
    NotFound:
    POP HL
    SCF
    RET
.endproc

;; Where the entries for each first kana start, counted from <DictionaryA>, for the places in the rows of kana from $20
;; on; 0 is for none, but for a. The last word is the dictionary's end.
DictionaryIndex:
    .word 0, 0                          ; place $20, which isn't used, small a
    .word DictionaryA - DictionaryA     ; a
    .word 0                             ; small i
    .word DictionaryI - DictionaryA     ; i
    .word 0                             ; small u
    .word DictionaryU - DictionaryA     ; u
    .word 0                             ; small e
    .word DictionaryE - DictionaryA     ; e
    .word 0                             ; small o
    .word DictionaryO - DictionaryA     ; o
    .word DictionaryKa - DictionaryA    ; ka
    .word DictionaryGa - DictionaryA    ; ga
    .word DictionaryKi - DictionaryA    ; ki
    .word DictionaryGi - DictionaryA    ; gi
    .word DictionaryKu - DictionaryA    ; ku
    .word DictionaryGu - DictionaryA    ; gu
    .word DictionaryKe - DictionaryA    ; ke
    .word DictionaryGe - DictionaryA    ; ge
    .word DictionaryKo - DictionaryA    ; ko
    .word DictionaryGo - DictionaryA    ; go
    .word DictionarySa - DictionaryA    ; sa
    .word DictionaryZa - DictionaryA    ; za
    .word DictionarySi - DictionaryA    ; si
    .word DictionaryZi - DictionaryA    ; zi
    .word DictionarySu - DictionaryA    ; su
    .word DictionaryZu - DictionaryA    ; zu
    .word DictionarySe - DictionaryA    ; se
    .word DictionaryZe - DictionaryA    ; ze
    .word DictionarySo - DictionaryA    ; so
    .word DictionaryZo - DictionaryA    ; zo
    .word DictionaryTa - DictionaryA    ; ta
    .word DictionaryDa - DictionaryA    ; da
    .word DictionaryTi - DictionaryA    ; ti
    .word 0, 0                          ; di, small tu
    .word DictionaryTu - DictionaryA    ; tu
    .word 0                             ; du
    .word DictionaryTe - DictionaryA    ; te
    .word DictionaryDe - DictionaryA    ; de
    .word DictionaryTo - DictionaryA    ; to
    .word DictionaryDo - DictionaryA    ; do
    .word DictionaryNa - DictionaryA    ; na
    .word DictionaryNi - DictionaryA    ; ni
    .word DictionaryNu - DictionaryA    ; nu
    .word DictionaryNe - DictionaryA    ; ne
    .word DictionaryNo - DictionaryA    ; no
    .word DictionaryHa - DictionaryA    ; ha
    .word DictionaryBa - DictionaryA    ; ba
    .word 0                             ; pa
    .word DictionaryHi - DictionaryA    ; hi
    .word DictionaryBi - DictionaryA    ; bi
    .word 0                             ; pi
    .word DictionaryHu - DictionaryA    ; hu
    .word DictionaryBu - DictionaryA    ; bu
    .word DictionaryPu - DictionaryA    ; pu
    .word DictionaryHe - DictionaryA    ; he
    .word DictionaryBe - DictionaryA    ; be
    .word DictionaryPe - DictionaryA    ; pe
    .word DictionaryHo - DictionaryA    ; ho
    .word DictionaryBo - DictionaryA    ; bo
    .word 0                             ; po
    .word DictionaryMa - DictionaryA    ; ma
    .word DictionaryMi - DictionaryA    ; mi
    .word DictionaryMu - DictionaryA    ; mu
    .word DictionaryMe - DictionaryA    ; me
    .word DictionaryMo - DictionaryA    ; mo
    .word 0                             ; small ya
    .word DictionaryYa - DictionaryA    ; ya
    .word 0                             ; small yu
    .word DictionaryYu - DictionaryA    ; yu
    .word 0                             ; small yo
    .word DictionaryYo - DictionaryA    ; yo
    .word DictionaryRa - DictionaryA    ; ra
    .word DictionaryRi - DictionaryA    ; ri
    .word DictionaryRu - DictionaryA    ; ru
    .word DictionaryRe - DictionaryA    ; re
    .word DictionaryRo - DictionaryA    ; ro
    .word 0                             ; small wa
    .word DictionaryWa - DictionaryA    ; wa
    .word AfterDictionary - DictionaryA ; the end

;; Functions 1 and 4: finds the kanji for a reading in the dictionary.
;; In:    HL = the parameters: the address for the result, whose first bytes are <SEARCH_FOUND> and which needs a work
;;   area from byte $DC on; and the address of the reading, which is its length as a word and then the JIS code of each
;;   kana, low byte first
;; Out:   carry = clear with A = 0 and HL = the result, which is the number of kanji as a word and then the JIS code of
;;   each; or carry = set with A = 1 if there are none
;; Keeps: BC, DE, IX, IY
.proc FindKanji
    PUSH BC
    PUSH DE
    PUSH IX
    PUSH IY
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP IX
    LD BC,$80                           ; the fields are found from the middle
    ADD IX,BC
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP IY
    LD A,[IY]
    CP 0                                ; a reading has 1 to 7 kana
    JR Z,BadLength
    CP 8
    JR NC,BadLength
    CALL SearchDictionary
    JR Finish
    BadLength:
    LD [IX + SEARCH_FOUND],0
    Finish:
    LD BC,-$80 & $FFFF
    ADD IX,BC
    LD A,[IX]
    AND A
    JR NZ,HaveSome
    LD A,1
    SCF
    JR Return
    HaveSome:
    XOR A
    AND A
    PUSH IX
    POP HL
    Return:
    POP IY
    POP IX
    POP DE
    POP BC
    RET
.endproc

;; Looks a reading up.
;; In:    IX = the result and $80, IY = the reading
;; Out:   SEARCH_FOUND = the number of kanji
.proc SearchDictionary
    PUSH IX
    PUSH IY
    CALL PrepareSearch
    POP IY
    POP IX

    ; A reading that can't be in the dictionary has 0 as its length now if the result is in the same place, as it
    ; is for the driver. If not, this goes on all the same: after a wrong first kana with the part that the work
    ; area happens to have, and after a wrong later one in the right part, with what the key happens to have from
    ; there on.
    LD A,[IY]
    CP 0
    JR Z,Return
    LD A,[IX + SEARCH_LENGTH]
    CP 0
    JR NZ,MoreKana
    CALL CopyKanji
    RET
    MoreKana:
    CALL SearchPart
    Return:
    RET
.endproc

;; Finds the part of the dictionary for the first kana, and gets the others ready to be compared.
;; In:    IX = the result and $80, IY = the reading
;; Out:   SEARCH_START/SEARCH_END = the part, SEARCH_LENGTH/SEARCH_KEY = the kana after the first;
;;   <SEARCH_FOUND> = 0 if the reading can't be in the dictionary
.proc PrepareSearch
    LD A,[IY]
    DEC A
    LD [IX + SEARCH_LENGTH],A
    CP 7
    JP NC,NoResult

    ; Only the place of the first kana is looked at, not its row, so a letter is taken for a kana.
    LD A,[IY+2]
    CP $70
    JP NC,NoResult
    CP $21
    JP C,NoResult
    SUB $20
    LD HL,DictionaryA
    LD E,A
    LD D,0
    SLA E
    PUSH IY
    LD IY,DictionaryIndex
    ADD IY,DE
    LD C,[IY]
    LD B,[IY+1]
    LD A,B                              ; no entries for it, but for a, whose are the first
    CP 0
    JR NZ,HaveStart
    LD A,C
    CP 0
    JR NZ,HaveStart
    LD A,E
    CP 4
    JR Z,HaveStart
    CP $7E                              ; mi, whose word isn't 0
    JR Z,HaveStart
    JP NotFound
    HaveStart:
    PUSH HL
    ADD HL,BC
    LD [IX + SEARCH_START],L
    LD [IX + SEARCH_START + 1],H

    ; The entries of the next kana that has some are the end.
    NextKana:
    INC IY
    INC IY
    LD C,[IY]
    LD B,[IY+1]
    LD A,B
    CP 0
    JR NZ,HaveEnd
    LD A,C
    CP 0
    JR Z,NextKana
    HaveEnd:
    POP HL
    ADD HL,BC
    LD [IX + SEARCH_END],L
    LD [IX + SEARCH_END + 1],H
    LD A,[IX + SEARCH_LENGTH]
    CP 0
    JR Z,Done
    POP IY
    PUSH IY
    INC IY
    INC IY
    LD [IX + SEARCH_KANA_LEFT],A        ; the kana that are left
    PUSH BC
    PUSH IX
    LD BC,SEARCH_KEY
    ADD IX,BC
    PUSH IX
    POP HL
    POP IX
    POP BC

    ; The others must be in row $24 or $25, or be the sign for a long vowel. Their places are the key.
    INC IY
    INC IY
    LD A,[IY+1]
    CP $24
    JR Z,PutKana
    CP $25
    JR Z,PutKana
    CP $21
    JR NZ,NotFound
    LD A,[IY]
    CP $3C
    JR NZ,NotFound
    PutKana:
    LD A,[IY]
    LD [HL],A
    LD A,[IX + SEARCH_KANA_LEFT]
    DEC A
    LD [IX + SEARCH_KANA_LEFT],A
    CP 0
    JR Z,Done
    INC HL
    INC IY
    INC IY
    LD A,[IY+1]
    CP $24
    JR Z,PutKana
    CP $25
    JR Z,PutKana
    CP $21
    JR NZ,NotFound
    LD A,[IY]
    CP $3C
    JR Z,PutKana
    JR NotFound
    Done:
    POP IY
    RET
    NotFound:
    POP IY
    NoResult:
    XOR A
    LD [IX + SEARCH_FOUND],A
    RET
.endproc

;; Copies the kanji of an entry to the result.
;; In:    SEARCH_START = the first, SEARCH_END = where the part of the dictionary ends, IX = the result and $80
;; Out:   SEARCH_FOUND = their number
;; Keeps: IX
.proc CopyKanji
    LD L,[IX + SEARCH_START]
    LD H,[IX + SEARCH_START + 1]
    LD E,[IX + SEARCH_END]
    LD D,[IX + SEARCH_END + 1]
    PUSH IX
    LD BC,-$80 & $FFFF
    ADD IX,BC
    INC IX
    INC IX
    LD BC,0

    ; They have their first byte in front, and end before a byte with bit 7 set.
    NextKanji:
    LD A,[HL]
    SLA A
    JR C,Done
    SRL A
    LD [IX+1],A
    INC HL
    LD A,D
    CP H
    JR NZ,Second
    LD A,E
    CP L
    JR Z,Done
    Second:
    LD A,[HL]
    SLA A
    JR C,Done
    SRL A
    LD [IX],A
    INC HL
    INC IX
    INC IX
    INC BC
    LD A,H
    CP D
    JR NZ,NextKanji
    LD A,L
    CP E
    JR NZ,NextKanji
    Done:
    POP IX
    LD [IX + SEARCH_FOUND],C
    LD [IX + SEARCH_FOUND + 1],B
    RET
.endproc

;; Looks for the entry with the right kana in a part of the dictionary, and copies its kanji.
;; In:    IX = the result and $80
;; Out:   SEARCH_FOUND = the number of kanji, or 0
.proc SearchPart
    LD E,[IX + SEARCH_START]
    LD D,[IX + SEARCH_START + 1]
    LD C,[IX + SEARCH_END]
    LD B,[IX + SEARCH_END + 1]
    NextEntry:
    PUSH IY
    CALL ReadEntry
    POP IY
    LD A,[IX + SEARCH_AT_END]
    CP 1
    JR Z,NotFound
    LD A,D
    CP B
    JR NZ,Compare
    LD A,E
    CP C
    JR Z,NotFound
    Compare:
    PUSH DE
    PUSH BC
    CALL CompareEntry
    POP BC
    POP DE
    LD A,[IX + SEARCH_DIFFERS]
    CP 0
    JR NZ,NextEntry
    CALL CopyKanji
    RET
    NotFound:
    XOR A
    LD [IX + SEARCH_FOUND],A
    LD [IX + SEARCH_FOUND + 1],A
    RET
.endproc

;; Goes to the next entry in the dictionary, and reads its kana.
;; In:    DE = the address in the dictionary, BC = the end of the part, IX = the result and $80
;; Out:   DE/SEARCH_START = the entry's kanji, SEARCH_ENTRY/SEARCH_ENTRY_LENGTH = its kana; or
;;   <SEARCH_AT_END> = 1 if there is none
;; Keeps: BC, IX
.proc ReadEntry
    XOR A
    LD [IX + SEARCH_AT_END],A
    LD [IX + SEARCH_ENTRY_LENGTH],A
    SkipKanji:
    LD A,[DE]
    SLA A
    JR C,FoundKana
    INC DE
    INC DE
    PUSH DE
    POP HL
    LD [IX + SEARCH_WORK],C
    LD [IX + SEARCH_WORK + 1],B
    LD A,C
    CP L
    JR NZ,SkipKanji
    LD A,B
    CP H
    JR NZ,SkipKanji
    JR AtEnd

    ; The kana's place, without bit 7. $70 stands for the sign for a long vowel, whose place is in another row.
    FoundKana:
    PUSH BC
    PUSH IX
    LD BC,SEARCH_ENTRY
    ADD IX,BC
    PUSH IX
    POP IY
    POP IX
    POP BC
    SRL A
    CP $70
    JR NZ,PutFirst
    LD A,$3C
    PutFirst:
    LD [IY],A
    LD A,[IX + SEARCH_ENTRY_LENGTH]
    INC A
    LD [IX + SEARCH_ENTRY_LENGTH],A
    NextKana:
    INC DE
    PUSH BC
    POP HL
    LD [IX + SEARCH_WORK],C
    LD [IX + SEARCH_WORK + 1],B
    LD A,D
    CP H
    JR NZ,HaveMore
    LD A,E
    CP L
    JR Z,Done
    HaveMore:
    LD A,[DE]
    SLA A
    JR NC,Done
    SRL A
    INC IY
    CP $70
    JR NZ,PutKana
    LD A,$3C
    PutKana:
    LD [IY],A
    LD A,[IX + SEARCH_ENTRY_LENGTH]
    INC A
    LD [IX + SEARCH_ENTRY_LENGTH],A
    JR NextKana
    Done:
    LD [IX + SEARCH_START],E
    LD [IX + SEARCH_START + 1],D
    RET
    AtEnd:
    LD A,[IX + SEARCH_AT_END]
    LD A,1
    LD [IX + SEARCH_AT_END],A
    RET
.endproc

;; Compares an entry's kana with those wanted.
;; In:    IX = the result and $80
;; Out:   SEARCH_DIFFERS = 0 if they are the same, or else 1
;; Keeps: IX, IY
.proc CompareEntry
    PUSH IY
    PUSH IX
    LD A,[IX + SEARCH_ENTRY_LENGTH]
    LD B,A
    LD A,[IX + SEARCH_LENGTH]
    CP B
    JR NZ,Differs
    POP IY
    PUSH IX
    PUSH BC
    LD BC,SEARCH_KEY
    ADD IX,BC
    LD C,SEARCH_ENTRY
    ADD IY,BC
    POP BC
    LD C,A
    NextKana:
    LD B,[IX]
    LD A,[IY]
    CP B
    JR NZ,Differs
    INC IX
    INC IY
    DEC C
    JR Z,Same
    JR NextKana
    Differs:
    POP IX
    POP IY
    LD A,[IX + SEARCH_DIFFERS]
    LD A,1
    LD [IX + SEARCH_DIFFERS],A
    RET
    Same:
    POP IX
    POP IY
    LD A,[IX + SEARCH_DIFFERS]
    LD A,0
    LD [IX + SEARCH_DIFFERS],A
    RET
.endproc

;; Takes the kanji of level 2, from $5000 on, out of a result.
;; In:    HL = the parameters, as for <FindKanji>; AF as that returned it
;; Out:   AF = as it was, or carry = set and A = 1 if there are none left
;; Keeps: BC, DE
.proc DropLevel2
    PUSH AF
    PUSH BC
    PUSH DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    PUSH BC
    POP IX
    POP IY
    LD B,[IX]
    LD C,B
    LD A,B
    OR A
    JR Z,Return
    INC IX
    INC IX
    NextKanji:
    LD A,[IX+1]
    CP $50
    JR C,Next

    ; The ones after it move down, and all that is left of 201 bytes is moved.
    DEC C
    PUSH BC
    PUSH IX
    PUSH IY
    POP HL
    POP BC
    LD DE,201
    ADD HL,DE
    AND A
    SBC HL,BC
    PUSH HL
    POP BC
    PUSH IX
    PUSH IX
    POP DE
    POP HL
    INC HL
    INC HL
    LDIR
    POP BC
    DEC IX
    DEC IX
    Next:
    INC IX
    INC IX
    DJNZ NextKanji
    LD [IY],C
    LD A,C
    OR A
    JR Z,NoneLeft
    Return:
    POP DE
    POP BC
    POP AF
    RET
    NoneLeft:
    POP DE
    POP BC
    POP AF
    LD A,1
    SCF
    RET
.endproc

;; The signs of one byte, and a 0.
AsciiSigns:
    .byte " !", $22, "#$%&'()*+,-./:;<=>?@["
    .byte $5C, "]^_`{|}~", $A1, $A2, $A3, $A4, $A5, $B0, $DE, $DF, 0

;; The digits and letters, and a 0. In JIS they have the same codes in row $23.
DigitsAndLetters:
    .byte "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", 0

;; The half-wide katakana, and a 0, without the sign for a long vowel, which is a sign.
KanaOfOneByte:
    .byte $A6, $A7, $A8, $A9, $AA, $AB, $AC, $AD, $AE, $AF, $B1, $B2, $B3, $B4
    .byte $B5, $B6, $B7, $B8, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $C0, $C1, $C2
    .byte $C3, $C4, $C5, $C6, $C7, $C8, $C9, $CA, $CB, $CC, $CD, $CE, $CF, $D0
    .byte $D1, $D2, $D3, $D4, $D5, $D6, $D7, $D8, $D9, $DA, $DB, $DC, $DD, $00

;; The places of <AsciiSigns> in row $21 of JIS. Some differ from <WideSigns>.
SignPlaces:
    .byte $21, $2A, $6D, $74, $70, $73, $75, $47, $4A, $4B, $76, $5C, $24, $5D
    .byte $25, $3F, $27, $28, $52, $61, $53, $29, $77, $4E, $6F, $4F, $30, $32
    .byte $2E, $50, $43, $51, $41, $23, $56, $57, $22, $26, $3C, $2B, $2C

;; The places of <KanaOfOneByte> in row $25 of JIS.
KanaPlaces:
    .byte $72, $21, $23, $25, $27, $29, $63, $65, $67, $43, $22, $24, $26, $28
    .byte $2A, $2B, $2D, $2F, $31, $33, $35, $37, $39, $3B, $3D, $3F, $41, $44
    .byte $46, $48, $4A, $4B, $4C, $4D, $4E, $4F, $52, $55, $58, $5B, $5E, $5F
    .byte $60, $61, $62, $64, $66, $68, $69, $6A, $6B, $6C, $6D, $6F, $73

;; The places of katakana that are written with the first sound mark.
WithFirstMark:
    .byte $2C, $2E, $30, $32, $34, $36, $38, $3A, $3C, $3E, $40, $42, $45, $47
    .byte $49, $50, $53, $56, $59, $5C

;; The places of katakana that are written with the second sound mark.
WithSecondMark:
    .byte $51, $54, $57, $5A, $5D

;; Function $0C: finds the JIS code of a character of one byte.
;; In:    H = the character
;; Out:   carry = clear with A = 0 and HL = the JIS code; or carry = set with A = 1 and HL = 0 if there is none
;; Keeps: BC, DE, IX, IY
.proc SingleCodeToJis
    PUSH BC
    PUSH DE
    PUSH IY
    PUSH IX
    LD A,H
    AND A
    JP Z,NotFound
    LD HL,AsciiSigns
    LD BC,42
    CPIR
    JR Z,IsSign
    LD HL,DigitsAndLetters
    LD BC,62
    CPIR
    JR Z,IsLetter
    LD HL,KanaOfOneByte
    LD BC,55
    CPIR
    JR Z,IsKana
    NotFound:
    XOR A
    LD H,A
    LD L,A
    LD A,1
    SCF
    JR Return
    IsSign:
    LD A,$29
    SUB C
    LD B,0
    LD C,A
    LD IX,SignPlaces
    ADD IX,BC
    LD L,[IX]
    LD A,$21
    LD H,A
    JR Found
    IsLetter:
    LD L,A
    LD A,$23
    LD H,A
    JR Found
    IsKana:
    LD A,$36
    SUB C
    LD B,0
    LD C,A
    LD IX,KanaPlaces
    ADD IX,BC
    LD L,[IX]
    LD H,$25
    Found:
    XOR A
    AND A
    Return:
    POP IX
    POP IY
    POP DE
    POP BC
    RET
.endproc

;; Function $0D: finds the character of one byte for a JIS code. Hiragana aren't done, and neither are small wa, wi, we
;; and the last two katakana.
;; In:    HL = the JIS code
;; Out:   A = 0 if there is one or 1 if not, carry = set if not, H = the character, L = its sound mark, or 0 for none,
;;   and HL = 0 if there is no character
;; Keeps: BC, DE, IX, IY
.proc JisToSingleCode
    PUSH BC
    PUSH DE
    PUSH IX
    PUSH IY
    LD A,H
    AND A
    JP Z,NotFound
    LD E,L
    CP $21
    JR Z,IsSign
    CP $23
    JR Z,IsLetter
    CP $25
    JR Z,IsKana
    JP NotFound
    IsSign:
    LD A,E
    LD HL,SignPlaces
    LD BC,41
    CPIR
    JP NZ,NotFound
    LD A,$28
    SUB C
    LD B,0
    LD C,A
    LD IX,AsciiSigns
    ADD IX,BC
    LD H,[IX]
    LD L,0
    XOR A
    AND A
    JP Return
    IsLetter:
    LD A,E
    LD HL,DigitsAndLetters
    LD BC,62
    CPIR
    JR NZ,NotFound
    LD H,A
    LD L,0
    XOR A
    AND A
    JP Return

    ; Vu has no place in the tables.
    IsKana:
    LD A,E
    CP $74
    JR Z,IsVu
    LD HL,WithFirstMark
    LD BC,20
    CPIR
    JR NZ,TrySecondMark
    SUB 1
    LD E,A
    LD L,$DE
    JR FindKana
    TrySecondMark:
    LD A,E
    LD HL,WithSecondMark
    LD BC,5
    CPIR
    JR NZ,NoMark
    SUB 2
    LD E,A
    LD L,$DF
    JR FindKana
    IsVu:
    LD HL,$B3DE
    XOR A
    AND A
    JR Return
    NoMark:
    LD L,0
    FindKana:
    LD A,E
    PUSH HL
    LD HL,KanaPlaces
    LD BC,55
    CPIR
    POP HL
    JR NZ,NotFound
    LD A,$36
    SUB C
    LD B,0
    LD C,A
    LD IX,KanaOfOneByte
    ADD IX,BC
    LD H,[IX]
    XOR A
    AND A
    JR Return
    NotFound:
    LD HL,0
    LD A,1
    SCF
    Return:
    POP IY
    POP IX
    POP DE
    POP BC
    RET
.endproc

;; Function $0A: makes a JIS code into shift JIS. The wide space becomes two spaces of one byte.
;; In:    HL = the JIS code
;; Out:   HL = the code in shift JIS, carry = clear and A = 0
;; Keeps: BC, DE, IX, IY
.proc JisCodeToSjis
    PUSH BC
    PUSH DE
    PUSH IY
    PUSH IX
    LD A,H
    CP $21
    JR NZ,NotSpace
    LD A,L
    CP $21
    JR NZ,NotSpace
    LD HL,$2020
    JR Return
    NotSpace:
    LD A,L
    ADD A,$1F
    LD L,A
    SRL H
    JP C,OddRow
    DEC H
    LD A,L
    ADD A,$5E
    LD L,A
    OddRow:
    LD A,L
    CP $7F
    JP C,HaveSecond
    INC L
    HaveSecond:
    LD A,H
    CP $2F
    JP NC,FromE0
    ADD A,$71
    LD H,A
    JR Return
    FromE0:
    LD A,H
    ADD A,$B1
    LD H,A
    Return:
    XOR A
    AND A
    POP IX
    POP IY
    POP DE
    POP BC
    RET
.endproc

;; Function $0B: makes a code in shift JIS into JIS, and two spaces of one byte into the wide one. If the first byte is
;; $80, or $F0 or more, the code stays.
;; In:    HL = the code
;; Out:   HL = the JIS code, carry = clear and A = 0
;; Keeps: BC, DE, IX, IY
.proc SjisToJisCode
    PUSH BC
    PUSH DE
    PUSH IY
    PUSH IX
    LD A,H
    CP $20
    JR NZ,NotSpaces
    LD A,L
    CP $20
    JR NZ,NotSpaces
    LD A,$21
    LD H,A
    LD L,A
    JR Return
    NotSpaces:
    LD A,H
    CP $80
    JR Z,Return
    CP $A0
    JR NC,FromE0
    SUB $70
    LD H,A
    JR Second
    FromE0:
    CP $F0
    JP NC,Return
    SUB $B0
    LD H,A
    Second:
    LD A,L
    CP $7F
    OR A
    JP P,HaveSecond
    DEC L
    HaveSecond:
    LD A,H
    ADD A,H
    LD H,A
    LD A,L
    CP $9E
    JP C,OddRow
    SUB $5E
    LD L,A
    JR PutSecond
    OddRow:
    DEC H
    PutSecond:
    SUB $1F
    LD L,A
    Return:
    XOR A
    AND A
    POP IX
    POP IY
    POP DE
    POP BC
    RET
.endproc

;; Not used.
BeforeDictionary:
    .res 18, $FF
