; retrocore: style=strict

;; THE DICTIONARY OF SINGLE KANJI ($8C80-$BFFF)
;;
;; For each first kana of a reading, <DictionaryIndex> has the place of its part here. A part starts with the kanji that
;; are read with that kana alone, if there are any. Each longer reading comes after them: its other kana, and then its
;; kanji. A kana is a byte with bit 7 set, and with its place in the rows of kana in JIS in the other bits, or $70 for
;; the sign for a long vowel. A kanji is its JIS code, the first byte in front, with bit 7 clear in both. Kanji with the
;; same reading are in the order that they are shown in. The comments give each reading in Roman letters, with a line
;; for each, or more for those with many kanji.

;; Where the dictionary starts, with the kanji whose reading starts with a.
DictionaryA:
    .byte $30,$21, $30,$24, $30,$22, $30,$23, $50,$33                                        ; a
    .byte $A4, $41,$6A, $30,$26, $30,$25, $30,$29, $30,$28, $4D,$75, $30,$23, $30,$27        ; ai
    .byte $A4, $C0, $34,$56              ; aida
    .byte $A6, $41,$78                   ; au
    .byte $A8, $C6, $34,$3A              ; aete
    .byte $AA, $40,$44, $41,$73          ; ao
    .byte $AA, $A4, $30,$2A              ; aoi
    .byte $AA, $B0, $36,$44              ; aogu
    .byte $AA, $EB, $40,$7A              ; aoru
    .byte $AB, $40,$56, $39,$24          ; aka
    .byte $AB, $C4, $AD, $36,$47         ; akatuki
    .byte $AB, $CD, $30,$2B              ; akane
    .byte $AD, $4C,$40, $3E,$3C, $3D,$29, $3E,$4F, $3E,$34, $30,$2C                          ; aki
    .byte $AD, $E9, $39,$38, $3E,$34, $49,$4B                                                ; akira
    .byte $AD, $E9, $E1, $EB, $44,$7C    ; akirameru
    .byte $AD, $EB, $4B,$30, $31,$5E     ; akiru
    .byte $AD, $EC, $EB, $4A,$72         ; akireru
    .byte $AF, $30,$2D, $30,$2E, $30,$2F                                                     ; aku
    .byte $AF, $BF, $33,$29              ; akuta
    .byte $B1, $3C,$6B                   ; ake
    .byte $B1, $DC, $CE, $3D,$6C         ; akebono
    .byte $B2, $EB, $4D,$48              ; ageru
    .byte $B3, $AC, $EC, $46,$34         ; akogare
    .byte $B4, $33,$5C, $70,$77          ; ago
    .byte $B5, $44,$2B, $4B,$63, $40,$75                                                     ; asa
    .byte $B5, $A4, $40,$75              ; asai
    .byte $B5, $D2, $30,$30              ; asahi
    .byte $B6, $3B,$7A, $61,$5C          ; aza
    .byte $B6, $E4, $AB, $41,$2F         ; azayaka
    .byte $B7, $42,$2D, $35,$53, $30,$31, $30,$32                                            ; asi
    .byte $B8, $4C,$23, $30,$33          ; azi
    .byte $BA, $B1, $EB, $4D,$42         ; azukeru
    .byte $BA, $B5, $30,$34              ; azusa
    .byte $BB, $34,$40                   ; ase
    .byte $BC, $48,$4A, $37,$4D          ; aze
    .byte $BD, $D6, $4D,$37              ; asobu
    .byte $BF, $A4, $32,$41, $43,$4D     ; atai
    .byte $BF, $A8, $EB, $4D,$3F         ; ataeru
    .byte $BF, $AB, $E2, $33,$66         ; atakamo
    .byte $BF, $BF, $AB, $A4, $32,$39, $43,$48                                               ; atatakai
    .byte $BF, $DE, $46,$2C              ; atama
    .byte $BF, $E9, $B7, $A4, $3F,$37    ; atarasii
    .byte $C0, $3D,$32, $35,$58          ; ada
    .byte $C4, $30,$35, $46,$46, $30,$2F, $30,$36, $46,$58                                   ; atu
    .byte $C4, $A4, $47,$2E, $38,$7C, $3D,$6B                                                ; atui
    .byte $C4, $AB, $A4, $30,$37         ; atukai
    .byte $C4, $DE, $EB, $3D,$38         ; atumaru
    .byte $C6, $30,$38                   ; ate
    .byte $C8, $38,$65, $40,$57, $40,$58, $3A,$2F                                            ; ato
    .byte $CA, $37,$6A, $39,$26          ; ana
    .byte $CA, $C9, $EB, $49,$6E         ; anadoru
    .byte $CB, $37,$3B, $6C,$31          ; ani
    .byte $CB, $E8, $E1, $55,$3F         ; aniyome
    .byte $CD, $3B,$50, $30,$39          ; ane
    .byte $D3, $EB, $4D,$61              ; abiru
    .byte $D5, $EC, $EB, $30,$6E         ; ahureru
    .byte $D6, $30,$3A                   ; abu
    .byte $D6, $CA, $A4, $34,$6D         ; abunai
    .byte $D6, $DF, $46,$2A              ; abumi
    .byte $D6, $E9, $4C,$7D              ; abura
    .byte $DE, $45,$37, $46,$74          ; ama
    .byte $DE, $A4, $34,$45              ; amai
    .byte $DE, $EB, $4D,$3E              ; amaru
    .byte $DF, $4C,$56                   ; ami
    .byte $E0, $4A,$54                   ; amu
    .byte $E1, $31,$2B, $30,$3B          ; ame
    .byte $E4, $30,$3D, $30,$3C          ; aya
    .byte $E4, $B7, $A4, $32,$78         ; ayasii
    .byte $E6, $30,$3E                   ; ayu
    .byte $E9, $A4, $39,$53, $41,$46     ; arai
    .byte $E9, $AB, $B8, $E1, $4D,$3D    ; arakazime
    .byte $E9, $B7, $4D,$72              ; arasi
    .byte $E9, $BD, $A6, $41,$68         ; arasou
    .byte $E9, $EF, $B9, $43,$78         ; arawasu
    .byte $EA, $35,$42                   ; ari
    .byte $EB, $30,$3F                   ; aru
    .byte $EB, $AF, $4A,$62              ; aruku
    .byte $EF, $4B,$22, $30,$40          ; awa
    .byte $EF, $A4, $43,$38              ; awai
    .byte $EF, $BB, $30,$41              ; awase
    .byte $EF, $C6, $EB, $39,$32         ; awateru
    .byte $EF, $EC, $30,$25              ; aware
    .byte $EF, $EC, $E0, $4E,$79         ; awaremu
    .byte $F3, $30,$42, $30,$46, $30,$45, $30,$43, $30,$48, $30,$47, $30,$44                 ; an
    .byte $F3, $BA, $30,$49              ; anzu

;; The kanji whose reading starts with i.
DictionaryI:
    .byte $30,$51, $30,$66, $30,$4A, $30,$55, $30,$4C, $30,$4B, $30,$63, $30,$65, $30,$57    ; i
    .byte $30,$61, $30,$5B, $30,$4D, $30,$5D, $30,$5C, $30,$64, $30,$59, $30,$4F, $30,$52
    .byte $30,$5F, $43,$76, $30,$56, $48,$65, $30,$58, $30,$4E, $30,$53, $30,$5E, $30,$50
    .byte $30,$54, $30,$5A, $30,$60, $30,$62, $30,$67, $34,$50, $42,$42, $56,$61, $57,$43
    .byte $43,$72
    .byte $A4, $48,$53                   ; ii
    .byte $A6, $38,$40, $31,$3E          ; iu
    .byte $A8, $32,$48                   ; ie
    .byte $AB, $C0, $48,$35              ; ikada
    .byte $AB, $EA, $45,$5C, $44,$76, $49,$45                                                ; ikari
    .byte $AD, $30,$68, $42,$29, $3F,$68                                                     ; iki
    .byte $AD, $AA, $A4, $40,$2A         ; ikioi
    .byte $AF, $39,$54, $30,$69, $34,$76, $30,$6A                                            ; iku
    .byte $B1, $43,$53                   ; ike
    .byte $B3, $A4, $37,$46              ; ikoi
    .byte $B5, $AA, $38,$79, $37,$2E     ; isao
    .byte $B5, $AE, $E8, $A4, $37,$69    ; isagiyoi
    .byte $B5, $B5, $AB, $3A,$33         ; isasaka
    .byte $B5, $E0, $4D,$26              ; isamu
    .byte $B7, $40,$50                   ; isi
    .byte $B7, $BA, $A8, $41,$43         ; isizue
    .byte $BA, $DF, $40,$74              ; izumi
    .byte $BD, $30,$6B                   ; iso
    .byte $BD, $AC, $B7, $A4, $4B,$3B    ; isogasii
    .byte $BD, $B0, $35,$5E              ; isogu
    .byte $BF, $48,$44                   ; ita
    .byte $BF, $AF, $44,$4B              ; itaku
    .byte $BF, $B9, $43,$57              ; itasu
    .byte $BF, $C0, $AD, $44,$3A         ; itadaki
    .byte $BF, $E0, $45,$69              ; itamu
    .byte $BF, $EB, $3B,$6A, $45,$7E     ; itaru
    .byte $C1, $30,$6C, $3B,$54, $30,$6D, $50,$21                                            ; iti
    .byte $C1, $B4, $67,$75              ; itigo
    .byte $C4, $30,$6F, $30,$6E          ; itu
    .byte $C8, $3B,$65                   ; ito
    .byte $CA, $48,$5D                   ; ina
    .byte $CC, $38,$24, $36,$69, $58,$7C                                                     ; inu
    .byte $CC, $A4, $34,$25              ; inui
    .byte $CD, $30,$70                   ; ine
    .byte $CE, $B7, $B7, $43,$76         ; inosisi
    .byte $CE, $C1, $4C,$3F              ; inoti
    .byte $CE, $EB, $35,$27, $45,$78     ; inoru
    .byte $D0, $E9, $30,$71, $5B,$79, $37,$55                                                ; ibara
    .byte $DE, $3A,$23                   ; ima
    .byte $E0, $34,$77                   ; imu
    .byte $E2, $30,$72, $3D,$73, $3D,$72                                                     ; imo
    .byte $E2, $A6, $C8, $4B,$65         ; imouto
    .byte $E4, $B7, $A4, $48,$5C, $41,$28, $6C,$4D                                           ; iyasii
    .byte $E8, $A4, $E8, $4C,$7C         ; iyoiyo
    .byte $E9, $32,$57                   ; ira
    .byte $EB, $46,$7E, $35,$6F, $3C,$4D, $43,$72, $40,$79                                   ; iru
    .byte $ED, $3F,$27                   ; iro
    .byte $EF, $34,$64, $48,$58          ; iwa
    .byte $EF, $A4, $3D,$4B              ; iwai
    .byte $EF, $B7, $30,$73              ; iwasi
    .byte $F3, $30,$77, $31,$21, $30,$7A, $30,$75, $30,$78, $30,$7B, $31,$22, $31,$23        ; in
    .byte $30,$74, $30,$7E, $30,$79, $30,$7D, $30,$7C, $30,$76, $31,$24, $70,$28
    .byte $F3, $C1, $31,$25              ; inti

;; The kanji whose reading starts with u.
DictionaryU:
    .byte $31,$26, $31,$2B, $31,$29, $31,$27, $31,$28, $31,$2D, $31,$2C, $31,$2A             ; u
    .byte $A8, $3E,$65, $35,$32          ; ue
    .byte $A8, $EB, $3F,$22              ; ueru
    .byte $AA, $35,$7B                   ; uo
    .byte $AB, $AC, $A4, $31,$2E         ; ukagai
    .byte $AB, $AC, $A6, $3B,$47, $31,$2E                                                    ; ukagau
    .byte $AC, $C4, $40,$7C              ; ugatu
    .byte $AF, $49,$62                   ; uku
    .byte $B0, $A4, $B9, $32,$29, $72,$74                                                    ; uguisu
    .byte $B1, $3C,$75                   ; uke
    .byte $B4, $AF, $46,$30              ; ugoku
    .byte $B5, $AE, $45,$46, $45,$51     ; usagi
    .byte $B7, $35,$6D, $31,$2F          ; usi
    .byte $B7, $ED, $38,$65              ; usiro
    .byte $B8, $3B,$61                   ; uzi
    .byte $B9, $31,$31, $31,$30          ; usu
    .byte $B9, $A4, $47,$76              ; usui
    .byte $BA, $31,$32                   ; uzu
    .byte $BA, $AF, $61,$56              ; uzuku
    .byte $BD, $31,$33                   ; uso
    .byte $BF, $32,$4E, $31,$34          ; uta
    .byte $BF, $A4, $4D,$58              ; utai
    .byte $C1, $46,$62, $4E,$23          ; uti
    .byte $C4, $42,$47, $46,$24, $31,$35, $31,$36, $5D,$35                                   ; utu
    .byte $C4, $AF, $B7, $A4, $48,$7E    ; utukusii
    .byte $C4, $B9, $3C,$4C              ; utusu
    .byte $C4, $EF, $34,$6F              ; utuwa
    .byte $C7, $4F,$53                   ; ude
    .byte $CA, $AE, $31,$37              ; unagi
    .byte $CA, $B8, $39,$60              ; unazi
    .byte $CA, $BA, $AF, $70,$77         ; unazuku
    .byte $CA, $EB, $53,$39              ; unaru
    .byte $CD, $37,$4D, $40,$26, $48,$50                                                     ; une
    .byte $D0, $31,$38                   ; uba
    .byte $D0, $A6, $43,$25              ; ubau
    .byte $DE, $38,$61, $47,$4F          ; uma
    .byte $DE, $A4, $3B,$5D              ; umai
    .byte $DE, $E4, $31,$39              ; umaya
    .byte $DF, $33,$24, $47,$3F          ; umi
    .byte $E0, $47,$3F                   ; umu
    .byte $E1, $47,$5F, $47,$60          ; ume
    .byte $E9, $31,$3A, $4E,$22          ; ura
    .byte $E9, $CA, $A4, $40,$6A, $4B,$4E                                                    ; uranai
    .byte $E9, $E0, $3A,$28, $31,$65     ; uramu
    .byte $E9, $E4, $E0, $41,$22         ; urayamu
    .byte $EA, $31,$3B                   ; uri
    .byte $EB, $47,$64                   ; uru
    .byte $EB, $A6, $31,$3C              ; uruu
    .byte $EB, $AA, $A4, $3D,$61         ; uruoi
    .byte $EB, $B7, $3C,$3F              ; urusi
    .byte $EB, $EF, $B7, $A4, $4E,$6F    ; uruwasii
    .byte $EC, $A4, $4D,$2B, $3D,$25     ; urei
    .byte $EC, $B7, $A4, $34,$72         ; uresii
    .byte $ED, $B3, $4E,$5A              ; uroko
    .byte $EF, $B5, $31,$3D              ; uwasa
    .byte $F3, $31,$3F, $31,$40, $31,$3E                                                     ; un

;; The kanji whose reading starts with e.
DictionaryE:
    .byte $3D,$45, $39,$3E, $31,$52, $37,$43, $4A,$41, $33,$28, $31,$41, $31,$42, $37,$45    ; e
    .byte $A4, $31,$47, $31,$44, $31,$51, $31,$49, $31,$52, $31,$4A, $31,$46, $31,$4B        ; ei
    .byte $31,$54, $31,$48, $31,$4D, $31,$4E, $31,$45, $31,$53, $31,$4C, $31,$4F, $31,$43
    .byte $31,$50
    .byte $AC, $AF, $49,$41              ; egaku
    .byte $AD, $31,$58, $30,$57, $31,$57, $31,$55, $31,$56, $65,$68                          ; eki
    .byte $B5, $31,$42                   ; esa
    .byte $C0, $3B,$5E                   ; eda
    .byte $C4, $31,$5B, $31,$59, $31,$5C, $31,$5A                                            ; etu
    .byte $CE, $AD, $31,$5D              ; enoki
    .byte $D3, $32,$5C                   ; ebi
    .byte $D3, $B9, $3D,$3F              ; ebisu
    .byte $E9, $A4, $30,$4E              ; erai
    .byte $EA, $36,$5E, $36,$5F          ; eri
    .byte $EB, $46,$40                   ; eru
    .byte $F3, $31,$5F, $31,$69, $31,$60, $31,$67, $31,$73, $31,$64, $31,$76, $31,$6C        ; en
    .byte $31,$68, $31,$6A, $4A,$25, $31,$74, $31,$71, $31,$6F, $31,$63, $31,$6E, $31,$70
    .byte $31,$62, $31,$6D, $31,$6B, $31,$72, $31,$5E, $31,$61, $31,$65, $31,$66, $31,$75
    .byte $55,$36, $5F,$61

;; The kanji whose reading starts with o.
DictionaryO:
    .byte $43,$4B, $4D,$3A, $48,$78, $38,$66, $31,$78, $3D,$6F, $31,$77, $49,$57             ; o
    .byte $A4, $35,$68, $31,$79          ; oi
    .byte $A4, $C6, $31,$77              ; oite
    .byte $A6, $32,$23, $31,$7B, $31,$7E, $32,$26, $44,$49, $31,$7C, $32,$21, $32,$24        ; ou
    .byte $32,$2B, $39,$44, $31,$7D, $32,$29, $32,$22, $32,$2A, $32,$25, $31,$7A, $32,$27
    .byte $32,$28, $53,$52, $58,$66, $72,$74
    .byte $A6, $AE, $40,$70              ; ougi
    .byte $AA, $42,$67                   ; oo
    .byte $AA, $A4, $42,$3F              ; ooi
    .byte $AA, $AB, $DF, $4F,$35         ; ookami
    .byte $AA, $AD, $A4, $42,$67         ; ookii
    .byte $AA, $C8, $EA, $4B,$31         ; ootori
    .byte $AA, $E0, $CD, $33,$35         ; oomune
    .byte $AA, $E4, $B1, $38,$78         ; ooyake
    .byte $AB, $32,$2C, $35,$56          ; oka
    .byte $AB, $B9, $3F,$2F              ; okasu
    .byte $AC, $E0, $47,$52              ; ogamu
    .byte $AD, $32,$2D                   ; oki
    .byte $AD, $C6, $59,$5D              ; okite
    .byte $AD, $CA, $32,$27              ; okina
    .byte $AE, $32,$2E                   ; ogi
    .byte $AE, $CA, $A6, $4A,$64         ; oginau
    .byte $AF, $32,$30, $32,$2F, $43,$56, $31,$7C, $32,$31, $32,$32                          ; oku
    .byte $AF, $EB, $41,$77, $42,$23     ; okuru
    .byte $B1, $32,$33                   ; oke
    .byte $B3, $BF, $EB, $42,$55         ; okotaru
    .byte $B3, $CA, $A6, $39,$54         ; okonau
    .byte $B3, $EB, $45,$5C              ; okoru
    .byte $B4, $EB, $54,$7A              ; ogoru
    .byte $B5, $A8, $EB, $4D,$5E         ; osaeru
    .byte $B5, $CA, $A4, $4D,$44         ; osanai
    .byte $B7, $A4, $40,$4B              ; osii
    .byte $B9, $4D,$3A, $3F,$64, $32,$21, $32,$34                                            ; osu
    .byte $BD, $A4, $43,$59              ; osoi
    .byte $BD, $A6, $3D,$31              ; osou
    .byte $BD, $EC, $36,$73              ; osore
    .byte $C0, $E4, $AB, $32,$3A         ; odayaka
    .byte $C1, $EB, $4D,$6E              ; otiru
    .byte $C3, $C8, $49,$57              ; otto
    .byte $C4, $32,$35                   ; otu
    .byte $C8, $32,$3B                   ; oto
    .byte $C8, $A6, $C8, $44,$6F         ; otouto
    .byte $C8, $B3, $43,$4B              ; otoko
    .byte $C8, $EA, $53,$79              ; otori
    .byte $C8, $EB, $4E,$74              ; otoru
    .byte $C9, $B9, $33,$45              ; odosu
    .byte $C9, $EA, $4D,$59              ; odori
    .byte $C9, $EB, $4D,$59              ; odoru
    .byte $C9, $ED, $AF, $36,$43, $58,$33                                                    ; odoroku
    .byte $CA, $B8, $46,$31              ; onazi
    .byte $CB, $35,$34                   ; oni
    .byte $CE, $49,$60                   ; ono
    .byte $CE, $EC, $38,$4A              ; onore
    .byte $D3, $42,$53                   ; obi
    .byte $D3, $A8, $EB, $36,$31         ; obieru
    .byte $DC, $EC, $EB, $45,$2E         ; oboreru
    .byte $DC, $ED, $5B,$30              ; oboro
    .byte $E2, $3C,$67                   ; omo
    .byte $E2, $A4, $3D,$45              ; omoi
    .byte $E2, $A6, $41,$5B              ; omou
    .byte $E2, $C6, $49,$3D              ; omote
    .byte $E2, $E0, $AD, $3C,$71         ; omomuki
    .byte $E2, $E0, $AF, $49,$6B         ; omomuku
    .byte $E2, $EA, $3F,$6E              ; omori
    .byte $E4, $3F,$46                   ; oya
    .byte $E8, $D3, $35,$5A              ; oyobi
    .byte $EB, $40,$5E                   ; oru
    .byte $EC, $32,$36                   ; ore
    .byte $ED, $AB, $36,$72              ; oroka
    .byte $ED, $B7, $32,$37              ; orosi
    .byte $EF, $EA, $3D,$2A              ; owari
    .byte $F3, $32,$3B, $38,$66, $32,$39, $32,$38, $31,$23, $32,$3A, $31,$65, $31,$75        ; on
    .byte $F3, $CA, $3D,$77              ; onna

;; The kanji whose reading starts with ka.
DictionaryKa:
    .byte $32,$3D, $32,$3C, $32,$48, $32,$44, $32,$41, $32,$4E, $32,$43, $32,$4A, $32,$50    ; ka
    .byte $32,$4C, $32,$56, $32,$5D, $32,$4F, $32,$3F, $32,$61, $38,$44, $32,$5A, $32,$46
    .byte $39,$61, $3C,$2F, $32,$5F, $32,$59, $32,$5B, $32,$42, $32,$3E, $32,$47, $32,$45
    .byte $32,$4B, $32,$62, $32,$4D, $32,$5E, $32,$63, $31,$32, $31,$3B, $32,$54, $32,$52
    .byte $32,$55, $32,$51, $32,$49, $32,$57, $32,$40, $32,$53, $32,$58, $32,$5C, $32,$60
    .byte $A4, $32,$71, $32,$73, $33,$2B, $33,$24, $33,$26, $32,$72, $33,$2C, $32,$7E        ; kai
    .byte $32,$70, $33,$23, $32,$77, $33,$27, $33,$28, $32,$78, $32,$7C, $33,$29, $33,$2D
    .byte $32,$75, $32,$7B, $32,$76, $33,$25, $32,$74, $32,$79, $33,$22, $32,$7A, $32,$7D
    .byte $33,$21, $33,$2A, $50,$72, $57,$4B
    .byte $A4, $B3, $3B,$3D              ; kaiko
    .byte $A4, $EA, $33,$3D              ; kairi
    .byte $A6, $47,$63                   ; kau
    .byte $A8, $B9, $4A,$56              ; kaesu
    .byte $A8, $C7, $49,$76              ; kaede
    .byte $A8, $EA, $DF, $EB, $38,$5C    ; kaerimiru
    .byte $A8, $EB, $42,$58, $33,$3F     ; kaeru
    .byte $AA, $34,$69                   ; kao
    .byte $AA, $EA, $39,$61, $33,$3E     ; kaori
    .byte $AA, $EB, $39,$61, $37,$30, $33,$3E                                                ; kaoru
    .byte $AB, $EA, $37,$38, $33,$5D     ; kakari
    .byte $AC, $DF, $34,$55, $36,$40     ; kagami
    .byte $AC, $E4, $AF, $4D,$54         ; kagayaku
    .byte $AD, $33,$40, $33,$41, $33,$42, $69,$5A                                            ; kaki
    .byte $AE, $38,$30, $33,$43, $6E,$6C                                                     ; kagi
    .byte $AF, $3D,$71, $32,$68, $33,$46, $33,$4A, $33,$4E, $33,$51, $33,$55, $33,$57        ; kaku
    .byte $33,$4B, $33,$48, $44,$61, $33,$50, $33,$4D, $33,$53, $33,$56, $33,$4C, $33,$4F
    .byte $3B,$5B, $33,$54, $33,$49, $33,$52, $33,$44, $33,$45, $33,$47, $41,$5F, $59,$78
    .byte $B0, $53,$4C                   ; kagu
    .byte $B1, $33,$5D, $45,$52          ; kake
    .byte $B1, $EB, $36,$6E, $36,$6F     ; kakeru
    .byte $B2, $37,$4A, $31,$46, $31,$22, $30,$7E                                            ; kage
    .byte $B3, $E0, $30,$4F              ; kakomu
    .byte $B4, $4F,$36, $64,$46          ; kago
    .byte $B5, $33,$5E, $3B,$31, $3F,$73                                                     ; kasa
    .byte $B6, $EB, $3E,$7E              ; kazaru
    .byte $B7, $33,$5F, $33,$60          ; kasi
    .byte $B7, $B3, $A4, $38,$2D         ; kasikoi
    .byte $B7, $E9, $46,$2C              ; kasira
    .byte $B7, $EF, $47,$70, $33,$7C     ; kasiwa
    .byte $B8, $33,$61, $42,$49          ; kazi
    .byte $B8, $AB, $33,$62              ; kazika
    .byte $B9, $42,$5F, $47,$74, $41,$6C                                                     ; kasu
    .byte $B9, $DF, $32,$62              ; kasumi
    .byte $BA, $3F,$74, $4F,$42          ; kazu
    .byte $BB, $B0, $32,$54              ; kasegu
    .byte $BC, $49,$77                   ; kaze
    .byte $BF, $4A,$7D, $37,$3F, $4A,$52, $33,$63, $38,$2A                                   ; kata
    .byte $BF, $A4, $38,$47, $37,$78, $39,$45                                                ; katai
    .byte $BF, $C1, $37,$41              ; katati
    .byte $BF, $CA, $45,$61              ; katana
    .byte $BF, $DE, $EA, $32,$74         ; katamari
    .byte $BF, $E8, $EB, $4A,$50         ; katayoru
    .byte $BF, $EB, $38,$6C              ; kataru
    .byte $C4, $3E,$21, $33,$68, $33,$64, $33,$6B, $39,$6E, $33,$6A, $33,$67, $33,$6D        ; katu
    .byte $33,$66, $33,$69, $33,$65, $33,$6C, $33,$6E, $60,$51
    .byte $C4, $AA, $33,$6F              ; katuo
    .byte $C4, $C6, $3E,$28              ; katute
    .byte $C4, $E9, $37,$4B              ; katura
    .byte $C6, $4E,$48                   ; kate
    .byte $C9, $4C,$67, $33,$51          ; kado
    .byte $CA, $3A,$48                   ; kana
    .byte $CA, $A4, $33,$70              ; kanai
    .byte $CA, $A6, $33,$70              ; kanau
    .byte $CA, $A8, $45,$24              ; kanae
    .byte $CA, $B7, $A4, $48,$61         ; kanasii
    .byte $CA, $E9, $BA, $49,$2C         ; kanarazu
    .byte $CB, $33,$2A                   ; kani
    .byte $CD, $36,$62, $3E,$62, $3E,$60                                                     ; kane
    .byte $D0, $33,$72, $33,$71          ; kaba
    .byte $D0, $CD, $3B,$53              ; kabane
    .byte $D0, $F3, $33,$73              ; kaban
    .byte $D6, $33,$74, $49,$73          ; kabu
    .byte $D6, $C8, $33,$75, $51,$49     ; kabuto
    .byte $D6, $E9, $45,$2D              ; kabura
    .byte $D9, $4A,$49                   ; kabe
    .byte $DE, $33,$77, $33,$79, $4D,$52, $33,$78, $33,$76                                   ; kama
    .byte $DE, $A8, $39,$3D              ; kamae
    .byte $DE, $C9, $33,$76              ; kamado
    .byte $DF, $3E,$65, $3F,$40, $3B,$66, $48,$31, $33,$7A                                   ; kami
    .byte $DF, $CA, $EA, $4D,$6B         ; kaminari
    .byte $E0, $33,$7A                   ; kamu
    .byte $E1, $35,$35, $49,$53          ; kame
    .byte $E2, $33,$7B                   ; kamo
    .byte $E2, $E1, $32,$2A              ; kamome
    .byte $E4, $33,$7D, $33,$7E, $33,$7C                                                     ; kaya
    .byte $E6, $34,$21                   ; kayu
    .byte $E9, $45,$62, $33,$4C          ; kara
    .byte $E9, $A4, $3F,$49              ; karai
    .byte $E9, $B9, $31,$28              ; karasu
    .byte $E9, $C0, $42,$4E              ; karada
    .byte $E9, $E0, $B7, $43,$77         ; karamusi
    .byte $EA, $32,$3E, $3C,$6D, $34,$22, $34,$67, $34,$23                                   ; kari
    .byte $EA, $EB, $3C,$5A              ; kariru
    .byte $EB, $A4, $37,$5A              ; karui
    .byte $EC, $48,$60                   ; kare
    .byte $EC, $EB, $38,$4F              ; kareru
    .byte $EF, $40,$6E, $32,$4F, $33,$57, $48,$69                                            ; kawa
    .byte $EF, $AF, $34,$25, $33,$69     ; kawaku
    .byte $EF, $E4, $52,$4E              ; kawaya
    .byte $EF, $E9, $34,$24              ; kawara
    .byte $F3, $34,$56, $34,$58, $34,$30, $34,$5B, $34,$31, $34,$51, $34,$49, $34,$36        ; kan
    .byte $34,$46, $34,$44, $34,$2C, $34,$29, $34,$34, $34,$33, $34,$3F, $34,$39, $34,$5A
    .byte $34,$47, $34,$4A, $34,$54, $34,$35, $34,$2B, $34,$53, $34,$55, $3F,$7B, $34,$45
    .byte $34,$25, $34,$32, $34,$4F, $34,$4B, $34,$37, $48,$21, $34,$28, $34,$57, $34,$41
    .byte $34,$2A, $34,$4E, $34,$40, $34,$27, $34,$2E, $34,$3E, $34,$3A, $34,$59, $34,$38
    .byte $34,$2D, $34,$3D, $34,$26, $34,$3B, $34,$3C, $34,$43, $34,$48, $34,$4D, $4F,$4B
    .byte $34,$2F, $34,$42, $34,$4C, $34,$50, $34,$52, $34,$5C, $55,$21, $59,$7E, $5E,$75
    .byte $6B,$5D
    .byte $F3, $CC, $AD, $6F,$59         ; kannuki
    .byte $F3, $E0, $EA, $34,$27         ; kanmuri

;; The kanji whose reading starts with ga.
DictionaryGa:
    .byte $32,$68, $32,$6C, $32,$6D, $32,$66, $34,$24, $32,$6A, $32,$65, $32,$67, $32,$64    ; ga
    .byte $32,$69, $32,$6F, $32,$6E, $32,$6B
    .byte $A4, $33,$30, $33,$39, $33,$32, $33,$35, $33,$36, $33,$3A, $33,$34, $33,$33        ; gai
    .byte $33,$38, $33,$3B, $33,$2E, $33,$2F, $33,$31, $33,$37, $33,$3C
    .byte $AF, $33,$58, $33,$5A, $33,$5B, $33,$59, $33,$5C, $55,$5C, $58,$33                 ; gaku
    .byte $B1, $33,$33                   ; gake
    .byte $C4, $37,$6E                   ; gatu
    .byte $E9, $4A,$41                   ; gara
    .byte $EF, $42,$26                   ; gawa
    .byte $F3, $34,$5D, $34,$5E, $38,$35, $34,$64, $34,$69, $34,$5F, $34,$6A, $34,$63        ; gan
    .byte $34,$60, $34,$61, $34,$67, $34,$62, $34,$66, $34,$68, $34,$65

;; The kanji whose reading starts with ki.
DictionaryKi:
    .byte $35,$21, $4C,$5A, $35,$24, $34,$7C, $35,$2D, $34,$6F, $35,$2C, $34,$70, $34,$6B    ; ki
    .byte $35,$2F, $34,$73, $35,$22, $34,$6E, $34,$75, $35,$25, $35,$2A, $34,$6D, $3C,$79
    .byte $34,$78, $35,$28, $32,$2B, $35,$2E, $35,$35, $35,$31, $35,$34, $34,$7A, $34,$7B
    .byte $34,$71, $34,$7E, $34,$6C, $34,$7D, $34,$74, $35,$29, $35,$33, $34,$76, $35,$26
    .byte $34,$79, $35,$27, $35,$30, $35,$23, $34,$77, $35,$32, $4C,$27, $34,$72, $35,$2B
    .byte $37,$37, $51,$5C, $59,$64, $5B,$39, $65,$3A, $73,$4A, $35,$4B
    .byte $AF, $4A,$39, $35,$46, $35,$47, $35,$45                                            ; kiku
    .byte $B3, $EA, $3E,$41              ; kikori
    .byte $B6, $E0, $39,$6F              ; kizamu
    .byte $B7, $34,$5F                   ; kisi
    .byte $BA, $3D,$7D, $61,$53          ; kizu
    .byte $BA, $AF, $43,$5B              ; kizuku
    .byte $BA, $CA, $65,$2B              ; kizuna
    .byte $BF, $4B,$4C                   ; kita
    .byte $BF, $CA, $A4, $31,$78         ; kitanai
    .byte $C1, $35,$48                   ; kiti
    .byte $C4, $35,$4A, $35,$4D, $35,$4C, $35,$49, $35,$4B                                   ; kitu
    .byte $C4, $CD, $38,$51              ; kitune
    .byte $CC, $38,$28                   ; kinu
    .byte $CC, $BF, $35,$4E              ; kinuta
    .byte $CD, $35,$4F                   ; kine
    .byte $CE, $B3, $42,$7B              ; kinoko
    .byte $D0, $32,$67                   ; kiba
    .byte $D3, $35,$50                   ; kibi
    .byte $D3, $B7, $A4, $38,$37         ; kibisii
    .byte $DF, $37,$2F                   ; kimi
    .byte $E2, $34,$4E, $43,$40          ; kimo
    .byte $E3, $32,$40                   ; kya
    .byte $E3, $AF, $35,$52, $35,$53, $35,$51                                                ; kyaku
    .byte $E5, $A6, $35,$6B, $36,$65, $35,$5E, $35,$5C, $35,$5A, $35,$61, $35,$59, $35,$69   ; kyuu
    .byte $35,$65, $35,$57, $35,$66, $35,$56, $35,$6C, $35,$5F, $35,$5B, $35,$63, $35,$5D
    .byte $35,$6A, $35,$67, $48,$37, $35,$60, $31,$39, $35,$58, $35,$62, $35,$64, $35,$68
    .byte $36,$6A, $64,$7D
    .byte $E7, $35,$73, $35,$70, $35,$76, $35,$6F, $35,$6E, $35,$72, $35,$77, $35,$71        ; kyo
    .byte $35,$75, $31,$33, $35,$74, $35,$78, $6E,$31
    .byte $E7, $A6, $35,$7E, $37,$50, $36,$35, $36,$36, $36,$26, $36,$2F, $36,$28, $36,$3D   ; kyou
    .byte $36,$25, $36,$41, $36,$21, $36,$37, $36,$2D, $36,$3F, $36,$32, $36,$3B, $36,$43
    .byte $36,$40, $36,$38, $36,$2B, $36,$39, $36,$3C, $36,$22, $35,$7C, $36,$33, $30,$49
    .byte $36,$27, $36,$2E, $35,$7D, $36,$29, $36,$2C, $36,$3A, $36,$24, $36,$42, $36,$31
    .byte $36,$23, $36,$2A, $36,$30, $36,$34, $36,$3E, $39,$3C, $59,$51
    .byte $E7, $AF, $36,$49, $36,$4A, $36,$4B                                                ; kyoku
    .byte $E8, $A4, $40,$36              ; kiyoi
    .byte $E9, $A4, $37,$79              ; kirai
    .byte $EA, $4C,$38, $36,$4D, $3F,$6D                                                     ; kiri
    .byte $EB, $40,$5A, $43,$65, $3B,$42                                                     ; kiru
    .byte $ED, $36,$4E                   ; kiro
    .byte $ED, $E1, $BC, $C8, $EB, $36,$4E                                                   ; kiromezetoru
    .byte $EF, $3A,$5D                   ; kiwa
    .byte $F3, $36,$62, $36,$61, $36,$50, $36,$51, $36,$5A, $36,$58, $36,$5B, $36,$53        ; kin
    .byte $36,$5D, $36,$57, $36,$60, $36,$55, $36,$52, $36,$56, $36,$4F, $36,$5E, $36,$54
    .byte $36,$5C, $36,$5F, $36,$59, $71,$3C

;; The kanji whose reading starts with gi.
DictionaryGi:
    .byte $35,$44, $35,$3B, $35,$41, $35,$3F, $35,$37, $35,$3E, $34,$6C, $35,$3A, $35,$36    ; gi
    .byte $35,$3D, $35,$43, $35,$3C, $35,$39, $35,$38, $35,$40, $35,$42, $34,$74
    .byte $E3, $AF, $35,$55, $35,$54     ; gyaku
    .byte $E5, $A6, $35,$6D              ; gyuu
    .byte $E7, $38,$66, $35,$79, $35,$7B, $35,$7A                                            ; gyo
    .byte $E7, $A6, $36,$48, $39,$54, $36,$44, $36,$47, $36,$45, $36,$46                     ; gyou
    .byte $E7, $AF, $36,$4C              ; gyoku
    .byte $F3, $36,$64, $36,$63          ; gin

;; The kanji whose reading starts with ku.
DictionaryKu:
    .byte $36,$68, $36,$65, $35,$57, $36,$6C, $36,$70, $36,$67, $36,$6E, $36,$69, $36,$66    ; ku
    .byte $36,$6B, $36,$6A, $36,$6D, $36,$6F
    .byte $A4, $36,$74, $39,$3A, $3A,$70                                                     ; kui
    .byte $A4, $EB, $32,$79              ; kuiru
    .byte $A6, $36,$75, $36,$74, $39,$50                                                     ; kuu
    .byte $AD, $37,$54                   ; kuki
    .byte $AE, $45,$23                   ; kugi
    .byte $B0, $A4, $39,$74              ; kugui
    .byte $B5, $41,$70                   ; kusa
    .byte $B5, $A4, $3D,$2D              ; kusai
    .byte $B5, $E0, $E9, $41,$51         ; kusamura
    .byte $B5, $EA, $3A,$3F              ; kusari
    .byte $B5, $EB, $49,$65              ; kusaru
    .byte $B7, $36,$7A, $36,$7B          ; kusi
    .byte $B7, $ED, $36,$7C              ; kusiro
    .byte $B8, $E9, $37,$5F              ; kuzira
    .byte $B9, $46,$6F, $3E,$40          ; kusu
    .byte $B9, $CE, $AD, $46,$6F         ; kusunoki
    .byte $B9, $EA, $4C,$74              ; kusuri
    .byte $BA, $33,$6B, $36,$7D          ; kuzu
    .byte $BA, $EC, $EB, $4A,$78         ; kuzureru
    .byte $BB, $4A,$4A                   ; kuse
    .byte $BD, $4A,$35                   ; kuso
    .byte $C0, $34,$49                   ; kuda
    .byte $C1, $38,$7D                   ; kuti
    .byte $C1, $D0, $B7, $53,$5C         ; kutibasi
    .byte $C1, $D3, $EB, $3F,$30         ; kutibiru
    .byte $C1, $EB, $35,$60              ; kutiru
    .byte $C4, $37,$21, $37,$24, $36,$7E, $37,$22, $37,$23                                   ; kutu
    .byte $C4, $EF, $37,$25              ; kutuwa
    .byte $CB, $39,$71, $4B,$2E, $54,$22                                                     ; kuni
    .byte $D0, $EB, $47,$5B              ; kubaru
    .byte $D3, $3C,$73, $37,$5B, $70,$74                                                     ; kubi
    .byte $DC, $37,$26                   ; kubo
    .byte $DE, $37,$27, $37,$28          ; kuma
    .byte $DF, $41,$48                   ; kumi
    .byte $E0, $35,$62                   ; kumu
    .byte $E1, $37,$29                   ; kume
    .byte $E2, $31,$40, $43,$58          ; kumo
    .byte $E2, $EA, $46,$5E              ; kumori
    .byte $E4, $E0, $32,$79              ; kuyamu
    .byte $E9, $42,$22, $41,$52, $30,$48                                                     ; kura
    .byte $E9, $A4, $30,$4C, $30,$45     ; kurai
    .byte $EA, $37,$2A, $37,$2B          ; kuri
    .byte $EA, $E4, $3F,$5F              ; kuriya
    .byte $EB, $4D,$68, $37,$2B          ; kuru
    .byte $EB, $B7, $A4, $36,$6C         ; kurusii
    .byte $EB, $DE, $3C,$56              ; kuruma
    .byte $EB, $EF, $33,$54, $33,$47     ; kuruwa
    .byte $EC, $4A,$6B, $38,$62          ; kure
    .byte $EC, $CA, $A4, $39,$48         ; kurenai
    .byte $ED, $39,$75                   ; kuro
    .byte $EF, $37,$2C, $37,$2D          ; kuwa
    .byte $EF, $B7, $A4, $3E,$5C         ; kuwasii
    .byte $F3, $37,$2F, $37,$31, $37,$2E, $37,$30                                            ; kun

;; The kanji whose reading starts with gu.
DictionaryGu:
    .byte $36,$71, $36,$66, $36,$72, $36,$73                                                 ; gu
    .byte $A6, $36,$78, $35,$5C, $36,$79, $36,$76, $36,$77                                   ; guu
    .byte $E9, $E0, $34,$24              ; guramu
    .byte $F3, $37,$33, $37,$34, $37,$32                                                     ; gun

;; The kanji whose reading starts with ke.
DictionaryKe:
    .byte $32,$3D, $4C,$53, $37,$36, $37,$35, $37,$37                                        ; ke
    .byte $A4, $35,$7E, $37,$50, $37,$38, $37,$57, $37,$41, $37,$59, $37,$3F, $37,$5A        ; kei
    .byte $36,$25, $37,$4A, $37,$4F, $37,$43, $37,$44, $37,$3A, $37,$51, $37,$3B, $37,$39
    .byte $37,$4B, $37,$40, $37,$3C, $37,$47, $37,$49, $37,$48, $37,$3D, $37,$46, $37,$5C
    .byte $37,$42, $37,$4C, $37,$52, $37,$3E, $37,$4E, $37,$58, $36,$2A, $37,$45, $37,$4D
    .byte $37,$53, $37,$54, $37,$55, $37,$56, $37,$5B, $66,$7A
    .byte $B9, $3E,$43                   ; kesu
    .byte $BA, $EB, $3A,$6F              ; kezuru
    .byte $BF, $37,$65                   ; keta
    .byte $C0, $E2, $CE, $3D,$43         ; kedamono
    .byte $C4, $37,$68, $37,$6B, $37,$6C, $37,$67, $37,$6A, $37,$69, $37,$66, $37,$6D        ; ketu
    .byte $E0, $EA, $31,$6C              ; kemuri
    .byte $E2, $CE, $3D,$43              ; kemono
    .byte $EB, $3D,$33                   ; keru
    .byte $F3, $37,$7A, $38,$2B, $38,$33, $38,$29, $38,$22, $37,$6F, $38,$21, $38,$26        ; ken
    .byte $37,$72, $38,$31, $37,$74, $38,$28, $37,$7B, $37,$78, $37,$73, $38,$24, $38,$25
    .byte $38,$2A, $38,$2E, $37,$75, $38,$2F, $38,$2C, $37,$7C, $37,$77, $38,$2D, $37,$7D
    .byte $38,$30, $38,$32, $30,$3C, $37,$76, $38,$34, $37,$7E, $37,$71, $37,$79, $34,$42
    .byte $37,$70, $38,$23, $38,$27, $52,$25, $54,$21

;; The kanji whose reading starts with ge.
DictionaryGe:
    .byte $32,$3C                        ; ge
    .byte $A4, $37,$5D, $37,$5E, $37,$5F, $69,$3A                                            ; gei
    .byte $AD, $37,$60, $37,$62, $37,$63, $37,$61, $37,$64, $5C,$7C                          ; geki
    .byte $C4, $37,$6E                   ; getu
    .byte $F3, $38,$36, $38,$3D, $38,$35, $38,$40, $38,$42, $38,$3A, $38,$3B, $38,$37        ; gen
    .byte $38,$39, $38,$3C, $38,$38, $38,$3E, $38,$3F, $38,$41, $53,$6E

;; The kanji whose reading starts with ko.
DictionaryKo:
    .byte $3B,$52, $3E,$2E, $38,$4D, $38,$45, $38,$4B, $3B,$79, $38,$4E, $38,$44, $38,$47    ; ko
    .byte $4A,$34, $38,$46, $38,$50, $35,$72, $38,$58, $38,$57, $38,$4A, $38,$5C, $38,$5B
    .byte $38,$49, $38,$5D, $38,$4F, $38,$55, $38,$6F, $32,$55, $38,$4C, $38,$54, $38,$48
    .byte $38,$51, $38,$52, $38,$53, $38,$59, $38,$43, $38,$56, $38,$5A, $38,$6A, $3B,$46
    .byte $A4, $4E,$78, $38,$70, $47,$3B, $38,$71                                            ; koi
    .byte $A6, $39,$62, $39,$54, $39,$29, $38,$72, $38,$78, $39,$3B, $38,$7D, $38,$77        ; kou
    .byte $39,$2D, $36,$3D, $38,$7E, $39,$4D, $39,$3E, $39,$56, $39,$25, $39,$5D, $39,$41
    .byte $39,$2C, $39,$52, $39,$3D, $39,$5B, $38,$7C, $38,$7A, $39,$2F, $39,$53, $40,$41
    .byte $39,$5F, $39,$36, $39,$61, $38,$79, $39,$33, $39,$48, $38,$75, $39,$30, $38,$70
    .byte $39,$43, $39,$4B, $39,$39, $32,$2B, $39,$60, $39,$27, $39,$40, $39,$28, $39,$44
    .byte $39,$38, $39,$35, $39,$45, $39,$31, $39,$5A, $39,$59, $39,$46, $39,$4C, $39,$42
    .byte $39,$2A, $39,$55, $39,$58, $36,$44, $39,$57, $39,$34, $39,$21, $39,$26, $4C,$57
    .byte $39,$23, $39,$5C, $39,$63, $39,$37, $39,$3F, $39,$4A, $39,$51, $38,$7B, $39,$2B
    .byte $39,$32, $33,$43, $38,$73, $39,$2E, $39,$4E, $39,$5E, $3A,$68, $38,$74, $38,$76
    .byte $39,$22, $39,$24, $39,$3A, $39,$3C, $39,$47, $39,$49, $39,$4F, $39,$50, $3B,$29
    .byte $4F,$4A, $55,$64, $56,$3E, $57,$22, $5A,$4A, $60,$44, $66,$6A
    .byte $A6, $B8, $39,$6D              ; kouzi
    .byte $A6, $E0, $EB, $4C,$58         ; koumuru
    .byte $A8, $40,$3C                   ; koe
    .byte $A8, $EB, $48,$6E              ; koeru
    .byte $AA, $EA, $37,$34, $49,$39     ; koori
    .byte $AC, $E9, $B7, $51,$5E         ; kogarasi
    .byte $AF, $39,$71, $39,$75, $39,$70, $39,$6F, $39,$6E, $39,$73, $39,$74, $51,$6E        ; koku
    .byte $53,$2D, $54,$22
    .byte $B0, $41,$66                   ; kogu
    .byte $B1, $42,$5D                   ; koke
    .byte $B3, $ED, $3F,$34              ; kokoro
    .byte $B3, $ED, $B6, $B7, $3B,$56    ; kokorozasi
    .byte $B3, $ED, $DF, $3B,$6E         ; kokoromi
    .byte $B3, $ED, $E8, $A4, $32,$77    ; kokoroyoi
    .byte $B4, $A8, $EB, $45,$60         ; kogoeru
    .byte $B7, $31,$5B, $39,$78, $39,$77, $4D,$41                                            ; kosi
    .byte $B7, $AD, $39,$79              ; kosiki
    .byte $B9, $EB, $3B,$24              ; kosuru
    .byte $BA, $A8, $3E,$3F              ; kozue
    .byte $BF, $A8, $45,$7A              ; kotae
    .byte $C4, $39,$7C, $39,$7B, $39,$7A                                                     ; kotu
    .byte $C8, $3B,$76, $3C,$6C, $36,$57                                                     ; koto
    .byte $C8, $B4, $C8, $AF, $3C,$3D    ; kotogotoku
    .byte $C8, $D6, $AD, $3C,$77, $54,$68                                                    ; kotobuki
    .byte $C8, $EF, $B6, $38,$41         ; kotowaza
    .byte $CA, $4A,$34                   ; kona
    .byte $CE, $3A,$21                   ; kono
    .byte $D3, $EB, $55,$3B              ; kobiru
    .byte $DE, $36,$70, $39,$7D          ; koma
    .byte $DE, $EB, $3A,$24              ; komaru
    .byte $DF, $39,$7E                   ; komi
    .byte $E0, $39,$7E                   ; komu
    .byte $E1, $4A,$46                   ; kome
    .byte $E2, $41,$26, $38,$56          ; komo
    .byte $E8, $DF, $4E,$71              ; koyomi
    .byte $EA, $EB, $44,$28              ; koriru
    .byte $EB, $36,$45                   ; koru
    .byte $EC, $40,$27, $3A,$21          ; kore
    .byte $ED, $3A,$22                   ; koro
    .byte $ED, $E2, $30,$61              ; koromo
    .byte $EF, $A4, $49,$5D              ; kowai
    .byte $F3, $3A,$23, $3A,$2C, $3A,$27, $3A,$2E, $3A,$24, $3A,$29, $3A,$30, $3A,$32        ; kon
    .byte $3A,$28, $3A,$2B, $3A,$2D, $3A,$26, $3A,$2A, $3A,$25, $3A,$2F, $3A,$31

;; The kanji whose reading starts with go.
DictionaryGo:
    .byte $38,$5E, $38,$65, $38,$61, $38,$6C, $38,$66, $38,$6E, $38,$5F, $38,$63, $38,$6D    ; go
    .byte $38,$62, $38,$67, $38,$6B, $39,$21, $38,$64, $38,$6F, $38,$60, $38,$68, $38,$69
    .byte $38,$6A
    .byte $A6, $39,$67, $39,$66, $39,$6B, $36,$3F, $39,$6C, $39,$64, $39,$69, $39,$6A        ; gou
    .byte $39,$65, $39,$68, $50,$7E, $5D,$5D, $39,$21
    .byte $AF, $39,$76                   ; goku
    .byte $C8, $4B,$68                   ; goto
    .byte $C8, $B7, $47,$21              ; gotosi

;; The kanji whose reading starts with sa.
DictionarySa:
    .byte $3A,$34, $3A,$3A, $3A,$38, $43,$63, $3A,$39, $3A,$3D, $3A,$3F, $3A,$36, $3A,$3E    ; sa
    .byte $3A,$37, $3B,$37, $3A,$40, $3C,$53, $3A,$35, $3A,$3C, $3A,$3B, $3A,$33
    .byte $A4, $3A,$50, $3A,$47, $3A,$46, $3A,$59, $3A,$5D, $3A,$51, $3A,$5B, $3A,$57        ; sai
    .byte $3A,$4D, $3A,$4A, $3A,$4E, $3A,$44, $3A,$45, $3A,$6B, $3A,$52, $3A,$5C, $3A,$5A
    .byte $3A,$58, $3A,$4C, $40,$46, $3A,$48, $3A,$56, $3A,$4F, $3A,$55, $3A,$49, $3A,$4B
    .byte $3A,$54, $3A,$53, $56,$43, $60,$4A
    .byte $A4, $EF, $A4, $39,$2C         ; saiwai
    .byte $A8, $3A,$63                   ; sae
    .byte $AA, $34,$48, $5C,$2A          ; sao
    .byte $AB, $3A,$65, $3A,$64          ; saka
    .byte $AB, $A4, $36,$2D, $3A,$66     ; sakai
    .byte $AB, $A8, $31,$49              ; sakae
    .byte $AB, $AD, $3A,$67              ; sakaki
    .byte $AB, $BA, $AD, $47,$55, $47,$56                                                    ; sakazuki
    .byte $AB, $CA, $35,$7B, $3A,$68     ; sakana
    .byte $AB, $CE, $DC, $EB, $41,$4C    ; sakanoboru
    .byte $AC, $B9, $41,$5C, $43,$35     ; sagasu
    .byte $AD, $40,$68, $3A,$6A, $3A,$6B, $3A,$69, $3A,$6C                                   ; saki
    .byte $AD, $AC, $B1, $33,$21         ; sakigake
    .byte $AE, $3A,$6D                   ; sagi
    .byte $AF, $3A,$6E, $3A,$76, $3A,$72, $3A,$77, $3A,$6F, $3F,$5D, $3A,$69, $3A,$78        ; saku
    .byte $3A,$73, $3A,$70, $3A,$71, $3A,$74, $3A,$75
    .byte $AF, $E9, $3A,$79, $5D,$2F     ; sakura
    .byte $B1, $3C,$72, $3A,$7A          ; sake
    .byte $B1, $D6, $36,$2B              ; sakebu
    .byte $B1, $EB, $4E,$76              ; sakeru
    .byte $B5, $3A,$7B                   ; sasa
    .byte $B5, $B2, $EB, $4A,$7B         ; sasageru
    .byte $B5, $E4, $AF, $53,$71         ; sasayaku
    .byte $B6, $CA, $DF, $4E,$7A         ; sazanami
    .byte $B8, $3A,$7C                   ; sazi
    .byte $BD, $A6, $4D,$36              ; sasou
    .byte $BD, $EA, $6A,$38              ; sasori
    .byte $C0, $44,$67                   ; sada
    .byte $C1, $39,$2C                   ; sati
    .byte $C4, $3B,$26, $3B,$21, $3A,$7E, $3B,$25, $3A,$7D, $3B,$23, $3B,$27, $3B,$24        ; satu
    .byte $3B,$22, $51,$6B
    .byte $C4, $AD, $3B,$29              ; satuki
    .byte $C8, $4E,$24                   ; sato
    .byte $C8, $A4, $41,$6F              ; satoi
    .byte $C8, $B9, $4D,$21              ; satosu
    .byte $C8, $EB, $38,$67              ; satoru
    .byte $D0, $3B,$2A                   ; saba
    .byte $D0, $AD, $3B,$2B              ; sabaki
    .byte $D0, $AF, $3B,$2B              ; sabaku
    .byte $D3, $3B,$2C                   ; sabi
    .byte $D3, $B7, $A4, $3C,$64, $4E,$54                                                    ; sabisii
    .byte $DE, $4D,$4D                   ; sama
    .byte $DE, $BF, $B2, $EB, $4B,$38    ; samatageru
    .byte $E0, $A4, $34,$28              ; samui
    .byte $E0, $E9, $A4, $3B,$78         ; samurai
    .byte $E1, $3B,$2D                   ; same
    .byte $E1, $EB, $40,$43              ; sameru
    .byte $E4, $3E,$64                   ; saya
    .byte $E9, $39,$39, $3B,$2E          ; sara
    .byte $E9, $B7, $3B,$2F              ; sarasi
    .byte $E9, $B9, $3B,$2F              ; sarasu
    .byte $EB, $3F,$3D, $35,$6E, $31,$6E                                                     ; saru
    .byte $EF, $42,$74, $5F,$37          ; sawa
    .byte $EF, $B0, $41,$7B              ; sawagu
    .byte $EF, $E4, $AB, $41,$56         ; sawayaka
    .byte $F3, $3B,$30, $3B,$33, $3B,$3A, $3B,$32, $3B,$3B, $3B,$36, $3B,$40, $3B,$3F        ; san
    .byte $3B,$34, $3B,$3E, $3B,$37, $3B,$3D, $3B,$31, $3B,$39, $3B,$41, $3B,$35, $3B,$38
    .byte $3B,$3C, $52,$55

;; The kanji whose reading starts with za.
DictionaryZa:
    .byte $3A,$42, $3A,$41, $3A,$43      ; za
    .byte $A4, $3A,$5F, $3A,$60, $3A,$62, $3A,$61, $3A,$5E, $3A,$4B                          ; zai
    .byte $C4, $3B,$28                   ; zatu
    .byte $F3, $3B,$44, $3B,$34, $3B,$43, $3B,$42, $58,$50                                   ; zan

;; The kanji whose reading starts with si.
DictionarySi:
    .byte $3B,$4D, $3B,$52, $3B,$54, $3B,$71, $3B,$64, $3B,$4E, $3B,$59, $3B,$58, $3B,$57    ; si
    .byte $3B,$61, $3B,$48, $3B,$66, $3B,$60, $3B,$6E, $3B,$45, $3B,$55, $3B,$5F, $3B,$65
    .byte $3B,$5C, $3B,$4B, $3B,$56, $3B,$4A, $3C,$28, $3B,$6B, $3B,$4F, $3B,$51, $3B,$75
    .byte $3B,$6F, $3B,$49, $3B,$6D, $3B,$5E, $3B,$6A, $3B,$74, $3B,$69, $3B,$50, $3B,$5D
    .byte $3C,$22, $3B,$63, $3B,$70, $3B,$67, $3B,$6C, $3B,$4C, $3B,$72, $3B,$62, $3B,$47
    .byte $3B,$46, $3B,$5B, $3B,$73, $3B,$68, $3B,$53, $3B,$5A, $3F,$5A, $43,$50, $53,$4F
    .byte $59,$75
    .byte $A2, $EF, $BB, $39,$2C         ; siawase
    .byte $A4, $44,$47                   ; sii
    .byte $AA, $31,$76, $44,$2C, $3C,$2E                                                     ; sio
    .byte $AA, $EA, $5B,$59              ; siori
    .byte $AB, $3C,$2F                   ; sika
    .byte $AB, $B7, $C6, $3C,$29         ; sikasite
    .byte $AB, $D0, $CD, $3B,$53         ; sikabane
    .byte $AB, $EB, $3C,$38              ; sikaru
    .byte $AD, $3C,$30, $3F,$27, $49,$5F, $3F,$25, $3C,$31                                   ; siki
    .byte $AD, $A4, $6F,$67              ; sikii
    .byte $AE, $3C,$32                   ; sigi
    .byte $B2, $EB, $4C,$50, $48,$4B     ; sigeru
    .byte $B3, $A6, $B7, $C6, $3C,$29    ; sikousite
    .byte $B7, $3C,$35                   ; sisi
    .byte $BA, $40,$45                   ; sizu
    .byte $BA, $AB, $40,$45              ; sizuka
    .byte $BA, $AF, $3C,$36              ; sizuku
    .byte $BA, $E0, $44,$40              ; sizumu
    .byte $BF, $32,$3C, $40,$65          ; sita
    .byte $BF, $A6, $4A,$69              ; sitau
    .byte $BF, $AC, $A6, $3D,$3E         ; sitagau
    .byte $C1, $3C,$37, $3C,$41          ; siti
    .byte $C4, $3C,$3C, $3C,$41, $3C,$3A, $3C,$39, $3C,$3E, $3C,$40, $3C,$3F, $3C,$3B        ; situ
    .byte $3C,$38, $3C,$3D
    .byte $C4, $B1, $6D,$3F              ; situke
    .byte $C8, $DF, $3C,$43              ; sitomi
    .byte $CA, $49,$4A                   ; sina
    .byte $CE, $3C,$44                   ; sino
    .byte $CE, $B0, $4E,$3F              ; sinogu
    .byte $CE, $D3, $3C,$45              ; sinobi
    .byte $CE, $D6, $47,$26, $3C,$45     ; sinobu
    .byte $D0, $3C,$47, $3C,$46          ; siba
    .byte $D0, $B7, $D0, $3C,$48         ; sibasiba
    .byte $D0, $E9, $AF, $3B,$43         ; sibaraku
    .byte $D0, $EB, $47,$7B              ; sibaru
    .byte $D6, $3D,$42                   ; sibu
    .byte $D9, $3C,$49, $69,$22          ; sibe
    .byte $DC, $E0, $43,$7C              ; sibomu
    .byte $DC, $EB, $39,$4A, $3A,$71     ; siboru
    .byte $DE, $45,$67, $3C,$4A, $45,$68                                                     ; sima
    .byte $E1, $B9, $3C,$28              ; simesu
    .byte $E1, $EB, $4A,$44, $3C,$3E, $39,$4A                                                ; simeru
    .byte $E2, $32,$3C, $41,$7A          ; simo
    .byte $E3, $3C,$52, $3C,$54, $3C,$56, $3C,$4C, $3C,$4B, $3C,$4D, $3C,$55, $3C,$4E        ; sya
    .byte $3C,$51, $3C,$50, $3C,$4F, $3C,$53, $3A,$35, $3C,$57, $3A,$3B, $54,$7A, $55,$30
    .byte $5E,$2F, $67,$52
    .byte $E3, $AF, $3C,$5A, $3C,$61, $3C,$5C, $3C,$5F, $3C,$5E, $3C,$60, $3C,$62, $3C,$5B   ; syaku
    .byte $3C,$5D, $53,$70, $55,$22, $61,$7B
    .byte $E3, $D9, $EB, $43,$7D         ; syaberu
    .byte $E5, $3C,$6A, $3C,$67, $3C,$68, $3C,$6F, $3C,$73, $3C,$69, $3C,$72, $3C,$6E        ; syu
    .byte $3C,$6C, $3C,$71, $3C,$6B, $3C,$6D, $3C,$70
    .byte $E5, $A6, $3D,$38, $3D,$2C, $3D,$35, $3C,$7D, $3D,$2A, $3D,$28, $3D,$29, $3D,$23   ; syuu
    .byte $3D,$24, $3C,$7E, $3D,$30, $3D,$21, $3D,$22, $3C,$39, $3D,$27, $3D,$2E, $3D,$31
    .byte $3D,$2D, $3D,$37, $3D,$26, $3C,$7C, $3D,$25, $3D,$32, $3D,$33, $3D,$2B, $3D,$36
    .byte $3D,$39, $3D,$2F, $3D,$34
    .byte $E5, $A6, $C8, $67,$4F         ; syuuto
    .byte $E5, $A6, $C8, $E1, $38,$48    ; syuutome
    .byte $E5, $AF, $3D,$49, $3D,$4C, $3D,$4B, $3D,$4D, $3D,$4A, $3D,$47, $3D,$48            ; syuku
    .byte $E5, $C4, $3D,$50              ; syutu
    .byte $E5, $F3, $3D,$55, $3D,$53, $3D,$5C, $3D,$59, $3D,$56, $3D,$58, $3D,$54, $3D,$57   ; syun
    .byte $64,$23, $68,$26
    .byte $E7, $3D,$6A, $3D,$71, $3D,$69, $3D,$74, $3D,$70, $3D,$68, $3D,$6B, $3D,$6F        ; syo
    .byte $3D,$6E, $3D,$6D, $3D,$6C, $3D,$73, $3D,$72
    .byte $E7, $A6, $40,$38, $3E,$2E, $41,$6A, $3E,$26, $40,$35, $3E,$3E, $3E,$21, $40,$2D   ; syou
    .byte $3E,$5E, $3E,$2F, $3E,$5A, $3E,$3C, $3E,$4A, $3E,$3A, $41,$75, $3E,$43, $3E,$2D
    .byte $3E,$46, $3E,$5D, $3E,$50, $3E,$63, $3E,$44, $3D,$7D, $3D,$7E, $3E,$37, $3E,$35
    .byte $3E,$4F, $3E,$4B, $3E,$27, $3E,$42, $3E,$52, $41,$71, $3E,$49, $3E,$30, $3E,$3B
    .byte $3E,$47, $3E,$48, $3E,$4D, $3E,$51, $3E,$5C, $3E,$57, $3E,$62, $3E,$58, $3E,$32
    .byte $3E,$34, $3E,$4E, $3E,$29, $3E,$23, $3E,$24, $3E,$22, $3E,$31, $3E,$3D, $3E,$38
    .byte $3E,$59, $3E,$2C, $3E,$45, $3E,$4C, $3E,$2A, $3E,$2B, $3E,$53, $3E,$67, $3E,$39
    .byte $3E,$36, $3E,$55, $3E,$5F, $3E,$33, $3E,$40, $3E,$41, $3E,$56, $3E,$61, $3E,$64
    .byte $3E,$25, $3E,$28, $3E,$3F, $3E,$54, $3E,$5B, $3E,$60, $58,$21, $58,$5E, $66,$46
    .byte $69,$2C, $6B,$56, $6B,$7A
    .byte $E7, $AF, $3F,$29, $3F,$26, $3F,$27, $3F,$25, $3E,$7E, $3F,$22, $3F,$28, $3F,$23   ; syoku
    .byte $3E,$7C, $3E,$7D, $3F,$21, $3F,$2A, $3F,$24, $54,$27, $69,$2C
    .byte $E9, $D9, $EB, $44,$34         ; siraberu
    .byte $EA, $3F,$2C                   ; siri
    .byte $EB, $43,$4E, $3D,$41          ; siru
    .byte $ED, $47,$72, $3E,$6B          ; siro
    .byte $EF, $62,$32                   ; siwa
    .byte $F3, $3F,$37, $3F,$40, $3F,$2E, $3F,$34, $3F,$4A, $3F,$3F, $3F,$48, $3F,$39        ; sin
    .byte $3F,$3D, $3F,$33, $3F,$46, $3F,$3C, $3F,$36, $3F,$2D, $3F,$4B, $3F,$4C, $3F,$43
    .byte $3F,$42, $43,$24, $3F,$2F, $3F,$47, $3F,$32, $3F,$35, $3F,$3B, $3F,$30, $3F,$31
    .byte $3F,$38, $3F,$41, $3F,$3A, $3F,$49, $3F,$3E, $3F,$44, $3F,$45

;; The kanji whose reading starts with zi.
DictionaryZi:
    .byte $3B,$7E, $3B,$76, $43,$4F, $3C,$2B, $3B,$7D, $3C,$23, $3C,$21, $4F,$29, $3B,$7B    ; zi
    .byte $3B,$79, $3B,$7A, $3C,$28, $3C,$2D, $3B,$77, $3C,$2A, $3C,$22, $3B,$78, $3B,$7C
    .byte $3C,$24, $3C,$27, $3C,$29, $3C,$26, $46,$76, $3C,$25, $3C,$2C
    .byte $A4, $4C,$6C                   ; zii
    .byte $AF, $3C,$34, $3C,$33          ; ziku
    .byte $C4, $3C,$42                   ; zitu
    .byte $E3, $3C,$58, $3C,$59          ; zya
    .byte $E3, $AF, $3C,$63, $3C,$65, $3F,$7D, $3C,$64, $3C,$66                              ; zyaku
    .byte $E3, $F3, $3F,$7D              ; zyan
    .byte $E5, $3C,$75, $3C,$78, $3C,$77, $3C,$79, $3C,$7B, $44,$5C, $3C,$7A, $3C,$74        ; zyu
    .byte $3C,$76
    .byte $E5, $A6, $3D,$3D, $3D,$3B, $3D,$45, $3D,$42, $3D,$3E, $3D,$3C, $3D,$46, $3D,$40   ; zyuu
    .byte $3D,$44, $3D,$43, $3D,$41, $3D,$26, $3D,$3F, $3D,$3A, $57,$4F
    .byte $E5, $AF, $3D,$4F, $3D,$4E     ; zyuku
    .byte $E5, $C4, $3D,$51, $3D,$52     ; zyutu
    .byte $E5, $F3, $3D,$60, $3D,$63, $3D,$67, $3D,$5C, $3D,$64, $3D,$5F, $3D,$61, $3D,$5A   ; zyun
    .byte $3D,$5B, $3D,$62, $3D,$5E, $46,$57, $3D,$5D, $3D,$66, $3D,$65
    .byte $E7, $3D,$77, $3D,$75, $3D,$7C, $3D,$78, $3D,$76, $47,$21, $3D,$79, $3D,$7A        ; zyo
    .byte $3D,$7B, $50,$30, $59,$33
    .byte $E7, $A6, $3E,$65, $3E,$6C, $3E,$70, $3E,$72, $3E,$6F, $3E,$68, $3E,$6B, $3E,$75   ; zyou
    .byte $3E,$79, $3E,$7B, $3E,$76, $3E,$66, $3E,$74, $3E,$7A, $3E,$6E, $3E,$78, $3E,$6A
    .byte $3E,$67, $3E,$69, $3E,$6D, $3E,$71, $3E,$73, $3E,$77, $61,$48, $65,$36
    .byte $E7, $AF, $3F,$2B, $6A,$73     ; zyoku
    .byte $F3, $3F,$4D, $3F,$40, $3F,$58, $3F,$4E, $31,$41, $3F,$4F, $3F,$52, $3F,$54        ; zin
    .byte $3F,$53, $3F,$50, $3F,$55, $3F,$57, $3F,$51, $3F,$56, $3F,$59, $3F,$43

;; The kanji whose reading starts with su.
DictionarySu:
    .byte $41,$47, $3F,$5C, $3C,$77, $41,$63, $3F,$5D, $3F,$5B, $4E,$7C, $3F,$5A, $3B,$5B    ; su
    .byte $A4, $3F,$65, $3F,$64, $3B,$40, $3F,$61, $3F,$6B, $3F,$6C, $3F,$66, $3F,$68        ; sui
    .byte $3F,$6A, $3F,$67, $3F,$69, $3F,$62, $3F,$63, $3F,$6D, $3F,$6E, $57,$42
    .byte $A6, $3F,$74, $35,$5B, $3F,$72, $3F,$75, $3F,$77, $3F,$76, $3F,$73                 ; suu
    .byte $A8, $4B,$76, $3F,$78          ; sue
    .byte $A8, $EB, $3F,$78              ; sueru
    .byte $AC, $3F,$7B                   ; suga
    .byte $AC, $BF, $3B,$51              ; sugata
    .byte $AD, $37,$64, $3D,$7B          ; suki
    .byte $AE, $3F,$79, $3F,$7A          ; sugi
    .byte $AF, $39,$77                   ; suku
    .byte $AF, $A6, $35,$5F, $35,$45     ; sukuu
    .byte $AF, $CA, $A4, $3E,$2F         ; sukunai
    .byte $B1, $32,$70, $4A,$65, $4E,$3C, $49,$2B                                            ; suke
    .byte $B2, $3F,$7B                   ; suge
    .byte $B3, $D6, $EB, $3F,$7C         ; sukoburu
    .byte $B4, $A4, $40,$28              ; sugoi
    .byte $B7, $72,$3F                   ; susi
    .byte $B8, $36,$5A                   ; suzi
    .byte $B9, $47,$61                   ; susu
    .byte $B9, $AD, $47,$76              ; susuki
    .byte $B9, $E0, $3F,$4A              ; susumu
    .byte $B9, $E1, $EB, $41,$26         ; susumeru
    .byte $BA, $4E,$6B, $3C,$62          ; suzu
    .byte $BA, $B7, $A4, $4E,$43         ; suzusii
    .byte $BA, $E1, $3F,$7D              ; suzume
    .byte $BA, $EA, $38,$27              ; suzuri
    .byte $BD, $3F,$7E                   ; suso
    .byte $C0, $EC, $4E,$7C              ; sudare
    .byte $C6, $EB, $3C,$4E              ; suteru
    .byte $C7, $34,$7B                   ; sude
    .byte $CA, $3A,$3D                   ; suna
    .byte $CA, $EF, $C1, $42,$28         ; sunawati
    .byte $CD, $66,$7A                   ; sune
    .byte $D9, $C6, $41,$34              ; subete
    .byte $D9, $EB, $33,$6A              ; suberu
    .byte $DF, $33,$51, $43,$3A, $4B,$4F, $40,$21, $36,$79, $3D,$63                          ; sumi
    .byte $E0, $3D,$3B, $3A,$51, $40,$21, $40,$34, $40,$33                                   ; sumu
    .byte $E2, $E2, $4D,$7B              ; sumomo
    .byte $EA, $40,$22                   ; suri
    .byte $EB, $C9, $A4, $31,$54         ; surudoi
    .byte $F3, $40,$23                   ; sun

;; The kanji whose reading starts with zu.
DictionaryZu:
    .byte $46,$2C, $3F,$5E, $3F,$60, $3F,$5F                                                 ; zu
    .byte $A4, $3F,$6F, $3F,$70, $3F,$71                                                     ; zui

;; The kanji whose reading starts with se.
DictionarySe:
    .byte $40,$24, $3B,$5C, $40,$25, $47,$58, $40,$26, $40,$54                               ; se
    .byte $A4, $40,$38, $40,$2F, $40,$3E, $40,$2E, $40,$35, $40,$29, $40,$3D, $40,$2D        ; sei
    .byte $3E,$4A, $40,$36, $40,$44, $40,$3A, $40,$2A, $40,$3C, $40,$32, $40,$30, $40,$45
    .byte $40,$31, $40,$39, $40,$41, $40,$3F, $40,$3B, $40,$46, $40,$2C, $40,$37, $40,$42
    .byte $40,$40, $40,$2B, $40,$34, $40,$28, $40,$33, $40,$43, $3A,$54
    .byte $AC, $EC, $50,$67              ; segare
    .byte $AD, $34,$58, $40,$50, $40,$4A, $40,$56, $40,$51, $40,$53, $40,$55, $40,$57        ; seki
    .byte $40,$4E, $40,$52, $40,$49, $40,$4F, $40,$4B, $40,$4C, $40,$59, $3C,$64, $40,$58
    .byte $40,$4D, $31,$61, $33,$31, $40,$54
    .byte $C4, $40,$5F, $40,$5C, $40,$5A, $40,$62, $40,$61, $40,$63, $40,$5E, $40,$5D        ; setu
    .byte $40,$5B, $40,$60, $5D,$75
    .byte $DE, $A4, $36,$39              ; semai
    .byte $DF, $40,$66                   ; semi
    .byte $E1, $EB, $40,$55              ; semeru
    .byte $EA, $36,$5C                   ; seri
    .byte $F3, $40,$69, $40,$6E, $40,$6F, $41,$2A, $40,$7E, $40,$68, $41,$25, $40,$6C        ; sen
    .byte $40,$75, $40,$74, $40,$76, $41,$21, $40,$6A, $41,$2F, $40,$67, $41,$2C, $40,$6B
    .byte $40,$77, $41,$26, $40,$78, $40,$70, $40,$7B, $41,$29, $41,$23, $41,$2D, $36,$7C
    .byte $40,$72, $40,$79, $41,$2B, $41,$2E, $46,$51, $40,$6D, $40,$7C, $40,$7D, $41,$22
    .byte $4F,$4B, $40,$71, $40,$73, $40,$7A, $41,$24, $41,$27, $41,$28, $6C,$4D, $6F,$59
    .byte $F3, $C1, $41,$38              ; senti

;; The kanji whose reading starts with ze.
DictionaryZe:
    .byte $40,$27                        ; ze
    .byte $A4, $40,$47, $40,$48, $6C,$54                                                     ; zei
    .byte $C4, $40,$64, $40,$65          ; zetu
    .byte $CB, $41,$2C                   ; zeni
    .byte $ED, $4E,$6D                   ; zero
    .byte $F3, $41,$30, $41,$34, $41,$33, $41,$31, $41,$35, $41,$32, $41,$37, $41,$36        ; zen
    .byte $F3, $DE, $A4, $69,$2F         ; zenmai

;; The kanji whose reading starts with so.
DictionarySo:
    .byte $41,$48, $41,$47, $41,$4A, $41,$43, $41,$3C, $41,$44, $41,$3D, $41,$4B, $41,$46    ; so
    .byte $41,$49, $41,$40, $41,$45, $41,$42, $41,$3F, $41,$4D, $41,$39, $41,$3A, $41,$3B
    .byte $41,$3E, $41,$41, $41,$4C, $36,$3E
    .byte $A6, $41,$6A, $41,$77, $41,$6D, $41,$61, $41,$52, $41,$68, $41,$75, $41,$5B        ; sou
    .byte $41,$70, $41,$55, $41,$76, $41,$5C, $41,$60, $41,$4F, $3D,$21, $41,$6B, $41,$63
    .byte $41,$71, $41,$58, $41,$72, $41,$5D, $41,$50, $41,$7B, $41,$62, $37,$2C, $31,$68
    .byte $45,$3A, $41,$78, $41,$3D, $41,$54, $41,$53, $41,$4E, $41,$5E, $41,$65, $41,$67
    .byte $41,$6E, $41,$7A, $41,$51, $41,$73, $41,$56, $41,$5A, $41,$6F, $41,$57, $41,$64
    .byte $41,$66, $41,$79, $41,$69, $41,$74, $41,$3E, $41,$59, $41,$5F, $41,$6C, $58,$6A
    .byte $66,$62
    .byte $A6, $ED, $A6, $38,$75         ; sourou
    .byte $AF, $42,$26, $42,$2D, $42,$28, $42,$2C, $42,$2E, $42,$27, $42,$29, $42,$2B        ; soku
    .byte $42,$25, $42,$2A, $3A,$49
    .byte $B3, $44,$6C                   ; soko
    .byte $B7, $EB, $48,$70              ; sosiru
    .byte $C4, $42,$34, $4E,$28, $3F,$63                                                     ; sotu
    .byte $C7, $42,$35                   ; sode
    .byte $C8, $33,$30                   ; soto
    .byte $CA, $A8, $36,$21              ; sonae
    .byte $CA, $A8, $EB, $48,$77         ; sonaeru
    .byte $CE, $31,$60, $42,$36, $31,$72                                                     ; sono
    .byte $D0, $4B,$35, $36,$3E          ; soba
    .byte $E0, $AF, $48,$40              ; somuku
    .byte $E1, $EB, $40,$77              ; someru
    .byte $E9, $36,$75                   ; sora
    .byte $EB, $44,$66                   ; soru
    .byte $EC, $42,$36                   ; sore
    .byte $ED, $A4, $42,$37              ; soroi
    .byte $F3, $42,$3C, $42,$38, $42,$3B, $42,$39, $42,$3A, $42,$3D                          ; son

;; The kanji whose reading starts with zo.
DictionaryZo:
    .byte $A6, $42,$24, $42,$22, $41,$7D, $41,$70, $3E,$5D, $41,$7C, $42,$23, $42,$21        ; zou
    .byte $41,$7E
    .byte $AF, $42,$33, $42,$32, $42,$30, $42,$2F, $42,$31                                   ; zoku
    .byte $F3, $42,$38                   ; zon

;; The kanji whose reading starts with ta.
DictionaryTa:
    .byte $45,$44, $42,$3E, $42,$3F, $42,$40, $42,$4C, $42,$41, $42,$42, $42,$4B             ; ta
    .byte $A4, $42,$67, $42,$65, $42,$50, $42,$4E, $42,$66, $42,$54, $42,$40, $42,$5E        ; tai
    .byte $42,$5F, $42,$62, $42,$56, $42,$60, $42,$53, $42,$58, $42,$61, $42,$59, $42,$5A
    .byte $42,$51, $42,$55, $42,$5B, $42,$57, $42,$5D, $42,$64, $42,$4F, $42,$52, $42,$5C
    .byte $42,$63, $5A,$2C, $5A,$2D, $6A,$74
    .byte $A4, $E9, $4A,$3F              ; taira
    .byte $A8, $4C,$2F                   ; tae
    .byte $A8, $EB, $42,$51              ; taeru
    .byte $AA, $B9, $45,$5D              ; taosu
    .byte $AA, $EC, $EB, $5A,$4D         ; taoreru
    .byte $AB, $42,$6B, $39,$27          ; taka
    .byte $AB, $A4, $39,$62              ; takai
    .byte $AB, $E9, $4A,$75              ; takara
    .byte $AC, $A4, $38,$5F              ; tagai
    .byte $AD, $42,$6C, $42,$6D          ; taki
    .byte $AF, $42,$70, $42,$77, $42,$74, $42,$6E, $42,$73, $42,$72, $3F,$66, $42,$75        ; taku
    .byte $42,$76, $42,$6F, $42,$71, $42,$78
    .byte $AF, $DE, $B7, $A4, $6D,$77    ; takumasii
    .byte $AF, $DF, $39,$2A, $3E,$22     ; takumi
    .byte $AF, $EF, $A8, $EB, $43,$5F    ; takuwaeru
    .byte $B1, $49,$70, $43,$5D, $33,$59, $3E,$66, $42,$7B                                   ; take
    .byte $B1, $B7, $4C,$54              ; takesi
    .byte $B1, $CE, $B3, $64,$23         ; takenoko
    .byte $B3, $42,$7C, $42,$7D          ; tako
    .byte $B4, $45,$66                   ; tago
    .byte $B7, $AB, $33,$4E              ; tasika
    .byte $B7, $CA, $E0, $53,$4F         ; tasinamu
    .byte $B9, $42,$2D                   ; tasu
    .byte $B9, $AD, $6B,$27              ; tasuki
    .byte $B9, $B1, $EB, $3D,$75         ; tasukeru
    .byte $BA, $B5, $A8, $EB, $37,$48    ; tazusaeru
    .byte $BA, $CD, $EB, $4B,$2C, $3F,$52                                                    ; tazuneru
    .byte $BF, $A8, $EB, $43,$39         ; tataeru
    .byte $BF, $AB, $A4, $40,$6F         ; tatakai
    .byte $BF, $AB, $A6, $46,$2E         ; tatakau
    .byte $BF, $AD, $43,$21              ; tataki
    .byte $BF, $AF, $43,$21              ; tataku
    .byte $BF, $DF, $3E,$76              ; tatami
    .byte $BF, $EA, $63,$2E              ; tatari
    .byte $C0, $4D,$23, $42,$7E          ; tada
    .byte $C0, $B7, $43,$69, $43,$22     ; tadasi
    .byte $C0, $B7, $A4, $40,$35         ; tadasii
    .byte $C0, $B9, $64,$7D              ; tadasu
    .byte $C0, $E8, $A6, $49,$3A         ; tadayou
    .byte $C1, $43,$23                   ; tati
    .byte $C1, $D0, $CA, $35,$4C         ; tatibana
    .byte $C1, $DE, $C1, $39,$7A         ; tatimati
    .byte $C4, $43,$47, $3A,$5B, $43,$23, $40,$64, $4E,$35, $43,$24, $4E,$36, $70,$67        ; tatu
    .byte $C4, $DF, $43,$27              ; tatumi
    .byte $C6, $3D,$44, $3D,$62, $43,$28, $3D,$5D                                            ; tate
    .byte $C9, $EA, $43,$29              ; tadori
    .byte $C9, $EB, $43,$29              ; tadoru
    .byte $CA, $43,$2A                   ; tana
    .byte $CB, $43,$2B                   ; tani
    .byte $CC, $AD, $43,$2C              ; tanuki
    .byte $CD, $3C,$6F, $30,$7D          ; tane
    .byte $CE, $B7, $A4, $33,$5A         ; tanosii
    .byte $CE, $E0, $4D,$6A              ; tanomu
    .byte $D0, $42,$2B                   ; taba
    .byte $D3, $45,$59, $4E,$39          ; tabi
    .byte $D9, $EB, $3F,$29              ; taberu
    .byte $DE, $35,$65, $36,$4C, $3C,$6E                                                     ; tama
    .byte $DE, $B4, $4D,$71              ; tamago
    .byte $DE, $B7, $A4, $3A,$32         ; tamasii
    .byte $DE, $EF, $EB, $3B,$72         ; tamawaru
    .byte $DF, $4C,$31                   ; tami
    .byte $E0, $ED, $46,$56              ; tamuro
    .byte $E1, $30,$59                   ; tame
    .byte $E1, $E9, $A6, $6D,$30, $6D,$34                                                    ; tamerau
    .byte $E1, $EB, $43,$79, $4E,$2F     ; tameru
    .byte $E2, $C4, $4A,$5D              ; tamotu
    .byte $E9, $43,$2D                   ; tara
    .byte $EB, $43,$2E                   ; taru
    .byte $EC, $3F,$62                   ; tare
    .byte $EF, $E9, $49,$36              ; tawara
    .byte $F3, $48,$3F, $43,$31, $43,$34, $43,$3B, $43,$3A, $43,$3C, $43,$30, $43,$35        ; tan
    .byte $43,$38, $43,$43, $43,$42, $43,$22, $43,$32, $43,$40, $43,$33, $43,$36, $43,$41
    .byte $43,$3E, $43,$39, $43,$37, $43,$3D, $43,$3F, $58,$6B, $5D,$5F, $61,$62, $6A,$7C
    .byte $34,$2E

;; The kanji whose reading starts with da.
DictionaryDa:
    .byte $42,$47, $42,$45, $42,$4C, $42,$44, $42,$46, $42,$4D, $42,$43, $42,$48, $42,$49    ; da
    .byte $42,$4A, $42,$4B, $54,$58
    .byte $A4, $42,$67, $42,$65, $42,$68, $42,$6A, $42,$66, $42,$69                          ; dai
    .byte $AF, $4A,$7A, $42,$7A, $42,$79                                                     ; daku
    .byte $C4, $43,$26, $43,$25          ; datu
    .byte $DE, $EB, $4C,$5B              ; damaru
    .byte $EC, $43,$2F                   ; dare
    .byte $F3, $43,$4B, $43,$4C, $43,$44, $43,$4A, $43,$47, $43,$46, $43,$48, $43,$45        ; dan
    .byte $43,$36, $43,$49

;; The kanji whose reading starts with ti.
DictionaryTi:
    .byte $43,$4F, $40,$69, $43,$53, $43,$4E, $43,$4D, $43,$56, $37,$6C, $43,$57, $43,$59    ; ti
    .byte $43,$52, $43,$55, $43,$54, $43,$51, $43,$58, $43,$5A, $43,$50, $65,$4C
    .byte $A4, $B5, $A4, $3E,$2E         ; tiisai
    .byte $AB, $A4, $36,$61              ; tikai
    .byte $AB, $A6, $40,$40              ; tikau
    .byte $AB, $E9, $4E,$4F              ; tikara
    .byte $AF, $43,$5B, $43,$5D, $43,$5F, $43,$5C, $43,$5E, $43,$60                          ; tiku
    .byte $C1, $49,$63, $46,$7D, $43,$61                                                     ; titi
    .byte $C2, $E0, $3D,$4C              ; tidimu
    .byte $C4, $43,$62                   ; titu
    .byte $DE, $BF, $39,$2B              ; timata
    .byte $E3, $43,$63                   ; tya
    .byte $E3, $AF, $43,$65, $43,$64     ; tyaku
    .byte $E5, $A6, $43,$66, $43,$6D, $43,$67, $43,$6B, $43,$69, $43,$73, $43,$68, $43,$6E   ; tyuu
    .byte $43,$72, $43,$6A, $43,$6C, $3F,$5F, $43,$6F, $43,$70, $43,$71, $6B,$4F
    .byte $E7, $43,$78, $43,$79, $43,$76, $43,$74, $43,$75, $43,$77                          ; tyo
    .byte $E7, $A6, $44,$39, $44,$2E, $44,$34, $44,$2B, $44,$25, $44,$23, $43,$7A, $44,$3B   ; tyou
    .byte $44,$36, $44,$27, $44,$22, $44,$30, $44,$2C, $44,$26, $44,$29, $44,$32, $43,$7B
    .byte $44,$3A, $44,$33, $44,$2F, $44,$21, $44,$28, $44,$38, $44,$35, $44,$37, $43,$7E
    .byte $44,$24, $43,$7C, $43,$7D, $44,$2A, $44,$2D, $44,$31
    .byte $E7, $AF, $44,$3E, $44,$3C, $44,$3D                                                ; tyoku
    .byte $EA, $3F,$50                   ; tiri
    .byte $EB, $3B,$36                   ; tiru
    .byte $F3, $44,$42, $44,$40, $44,$41, $44,$44, $44,$43, $44,$3F                          ; tin

;; The kanji whose reading starts with tu.
DictionaryTu:
    .byte $44,$45                        ; tu
    .byte $A4, $42,$50, $44,$49, $44,$47, $44,$46, $3F,$6B, $44,$48, $44,$4A, $42,$4F        ; tui
    .byte $A6, $44,$4C, $44,$4B          ; tuu
    .byte $A8, $3E,$73                   ; tue
    .byte $AB, $44,$4D, $42,$2B          ; tuka
    .byte $AB, $B5, $3B,$4A              ; tukasa
    .byte $AB, $DF, $44,$4F              ; tukami
    .byte $AB, $E0, $44,$4F              ; tukamu
    .byte $AB, $EC, $EB, $48,$68         ; tukareru
    .byte $AC, $44,$4E                   ; tuga
    .byte $AD, $37,$6E, $44,$50          ; tuki
    .byte $AE, $3C,$21                   ; tugi
    .byte $AF, $49,$55, $43,$65, $46,$4D, $3D,$22, $46,$35                                   ; tuku
    .byte $AF, $A8, $34,$79              ; tukue
    .byte $AF, $C0, $44,$51              ; tukuda
    .byte $AF, $EB, $42,$24, $41,$4F     ; tukuru
    .byte $B0, $43,$6D, $3B,$4C          ; tugu
    .byte $B0, $CA, $A6, $3D,$7E         ; tugunau
    .byte $B1, $44,$52                   ; tuke
    .byte $B1, $EB, $44,$52              ; tukeru
    .byte $B2, $44,$53                   ; tuge
    .byte $B8, $44,$54                   ; tuzi
    .byte $BF, $44,$55                   ; tuta
    .byte $BF, $A8, $EB, $45,$41         ; tutaeru
    .byte $BF, $CA, $A4, $40,$5B         ; tutanai
    .byte $C1, $45,$5A, $44,$48, $44,$4A                                                     ; tuti
    .byte $C1, $AB, $A6, $47,$5D         ; tutikau
    .byte $C4, $45,$7B                   ; tutu
    .byte $C4, $B7, $E0, $3F,$35, $36,$60                                                    ; tutusimu
    .byte $C4, $DF, $44,$69              ; tutumi
    .byte $C4, $E0, $4A,$71              ; tutumu
    .byte $C5, $DF, $38,$5D              ; tudumi
    .byte $C5, $EA, $44,$56              ; tuduri
    .byte $C5, $EB, $44,$56              ; tuduru
    .byte $C8, $CB, $3D,$48              ; tutoni
    .byte $CA, $39,$4B                   ; tuna
    .byte $CD, $3E,$6F, $39,$31          ; tune
    .byte $CE, $33,$51                   ; tuno
    .byte $CE, $EB, $4A,$67              ; tunoru
    .byte $D0, $42,$43, $44,$57          ; tuba
    .byte $D0, $AD, $44,$58              ; tubaki
    .byte $D0, $B5, $4D,$63              ; tubasa
    .byte $D0, $E1, $31,$6D              ; tubame
    .byte $D6, $4E,$33                   ; tubu
    .byte $D6, $EC, $44,$59              ; tubure
    .byte $D6, $EC, $EB, $44,$59         ; tubureru
    .byte $DC, $44,$5A, $44,$5B, $54,$64                                                     ; tubo
    .byte $DE, $3A,$4A, $44,$5C          ; tuma
    .byte $DF, $3A,$61                   ; tumi
    .byte $E0, $40,$51, $45,$26          ; tumu
    .byte $E0, $AE, $44,$5D              ; tumugi
    .byte $E0, $B0, $4B,$42              ; tumugu
    .byte $E1, $35,$4D, $44,$5E          ; tume
    .byte $E1, $BF, $A4, $4E,$64         ; tumetai
    .byte $E1, $EB, $35,$4D              ; tumeru
    .byte $E4, $31,$70                   ; tuya
    .byte $E6, $4F,$2A                   ; tuyu
    .byte $E9, $A4, $3F,$49              ; turai
    .byte $EA, $44,$60, $44,$5F          ; turi
    .byte $EB, $44,$61, $44,$60, $44,$5F, $4C,$22, $46,$58                                   ; turu
    .byte $EB, $AE, $37,$75              ; turugi

;; The kanji whose reading starts with te.
DictionaryTe:
    .byte $3C,$6A                        ; te
    .byte $A4, $44,$6A, $44,$6D, $44,$64, $44,$63, $44,$73, $44,$6B, $44,$78, $43,$7A        ; tei
    .byte $45,$21, $44,$79, $44,$6C, $44,$68, $44,$6F, $44,$62, $44,$67, $44,$71, $44,$7B
    .byte $44,$6E, $44,$7A, $44,$65, $44,$69, $44,$7E, $44,$74, $44,$77, $44,$70, $44,$66
    .byte $44,$75, $44,$76, $45,$22, $45,$23, $44,$72, $44,$7C, $44,$7D, $45,$24, $6E,$44
    .byte $AD, $45,$2A, $45,$2C, $45,$28, $45,$26, $45,$2B, $45,$29, $45,$27, $45,$2D        ; teki
    .byte $C4, $45,$34, $45,$30, $45,$2F, $45,$31, $45,$33, $45,$32, $6F,$44                 ; tetu
    .byte $E9, $3B,$7B                   ; tera
    .byte $EB, $3E,$48                   ; teru
    .byte $F3, $45,$39, $45,$37, $45,$40, $45,$3E, $45,$38, $45,$35, $45,$3A, $45,$3D        ; ten
    .byte $45,$3C, $45,$36, $45,$3B, $45,$3F, $53,$73

;; The kanji whose reading starts with de.
DictionaryDe:
    .byte $3D,$50                        ; de
    .byte $A4, $45,$25                   ; dei
    .byte $AD, $45,$2E                   ; deki
    .byte $EB, $3D,$50                   ; deru
    .byte $F3, $45,$44, $45,$45, $45,$41, $45,$42, $45,$43, $67,$3D                          ; den

;; The kanji whose reading starts with to.
DictionaryTo:
    .byte $45,$54, $38,$4D, $45,$50, $45,$4F, $3F,$5E, $45,$4C, $45,$53, $45,$49, $45,$4D    ; to
    .byte $45,$52, $45,$47, $45,$4E, $45,$56, $45,$4A, $45,$4B, $45,$48, $45,$55, $45,$46
    .byte $45,$51, $45,$57
    .byte $A4, $48,$75                   ; toi
    .byte $A6, $45,$6C, $4C,$64, $45,$76, $45,$67, $46,$23, $45,$5E, $45,$6A, $46,$2C        ; tou
    .byte $45,$7D, $45,$79, $45,$7A, $46,$24, $45,$50, $45,$7C, $46,$2E, $45,$70, $45,$72
    .byte $46,$26, $45,$5D, $46,$28, $45,$5F, $46,$2B, $46,$27, $45,$74, $45,$7E, $45,$60
    .byte $45,$63, $45,$4D, $46,$2D, $45,$6D, $46,$29, $45,$62, $45,$61, $45,$7B, $46,$25
    .byte $45,$6F, $3F,$60, $45,$73, $45,$69, $45,$65, $45,$75, $46,$22, $45,$64, $37,$23
    .byte $45,$68, $45,$6B, $45,$6E, $45,$71, $45,$77, $45,$78, $46,$21, $46,$2A, $46,$3A
    .byte $5E,$39, $61,$56
    .byte $A6, $B2, $46,$3D              ; touge
    .byte $A6, $C8, $A4, $42,$3A, $35,$2E                                                    ; toutoi
    .byte $AA, $3D,$3D                   ; too
    .byte $AA, $A4, $31,$73              ; tooi
    .byte $AA, $EA, $44,$4C              ; toori
    .byte $AA, $EB, $45,$30, $46,$29, $35,$7C                                                ; tooru
    .byte $AC, $44,$4E                   ; toga
    .byte $AC, $E1, $EB, $52,$6B         ; togameru
    .byte $AC, $EB, $40,$6D              ; togaru
    .byte $AD, $3B,$7E, $46,$3E, $72,$2A                                                     ; toki
    .byte $AE, $32,$40                   ; togi
    .byte $AF, $46,$43, $40,$62, $46,$40, $46,$44, $46,$41, $46,$46, $46,$3F, $46,$45        ; toku
    .byte $46,$42
    .byte $B1, $EB, $4D,$4F, $4D,$50     ; tokeru
    .byte $B2, $3B,$49, $5B,$33, $5B,$79                                                     ; toge
    .byte $B3, $3E,$32                   ; toko
    .byte $B3, $ED, $3D,$6A, $3D,$68     ; tokoro
    .byte $B7, $47,$2F, $4E,$70, $49,$52, $3A,$50, $3D,$53, $4D,$78                          ; tosi
    .byte $C1, $46,$4A, $46,$4B          ; toti
    .byte $C4, $46,$4D, $46,$4C          ; totu
    .byte $C9, $46,$4E                   ; todo
    .byte $C9, $AF, $46,$4F              ; todoku
    .byte $C9, $B1, $46,$4F              ; todoke
    .byte $C9, $ED, $AD, $39,$6C         ; todoroki
    .byte $CA, $A8, $EB, $3E,$27         ; tonaeru
    .byte $CA, $EA, $4E,$59              ; tonari
    .byte $CE, $45,$42                   ; tono
    .byte $D3, $46,$50                   ; tobi
    .byte $D3, $E9, $48,$62              ; tobira
    .byte $D6, $48,$74, $44,$37          ; tobu
    .byte $DC, $B7, $A4, $4B,$33         ; tobosii
    .byte $DE, $46,$51                   ; toma
    .byte $DF, $49,$59, $49,$5A          ; tomi
    .byte $E1, $EB, $4E,$31              ; tomeru
    .byte $E2, $4D,$27, $36,$21, $48,$3C, $43,$52, $4A,$7E, $70,$5D, $36,$26                 ; tomo
    .byte $E2, $A8, $47,$43              ; tomoe
    .byte $E8, $4B,$2D                   ; toyo
    .byte $E9, $38,$57, $46,$52          ; tora
    .byte $E9, $A8, $EB, $4A,$61         ; toraeru
    .byte $EA, $44,$3B, $46,$53          ; tori
    .byte $EA, $B3, $5A,$22              ; toriko
    .byte $EA, $C7, $3A,$56              ; toride
    .byte $EB, $3C,$68                   ; toru
    .byte $ED, $46,$54                   ; toro
    .byte $F3, $46,$5A, $46,$5C, $46,$57, $46,$59, $46,$5B, $46,$55, $46,$56, $46,$58        ; ton
    .byte $F3, $D3, $46,$50              ; tonbi

;; The kanji whose reading starts with do.
DictionaryDo:
    .byte $45,$59, $45,$5A, $45,$58, $45,$5C, $45,$5B                                        ; do
    .byte $A6, $46,$31, $46,$30, $46,$3B, $46,$32, $46,$2F, $46,$33, $46,$38, $46,$3C        ; dou
    .byte $46,$36, $46,$39, $46,$37, $46,$34, $46,$35, $46,$3A, $58,$56, $60,$58
    .byte $AF, $46,$49, $46,$48, $46,$47                                                     ; doku
    .byte $CE, $45,$42                   ; dono
    .byte $E2, $EB, $35,$49              ; domoru
    .byte $EB, $4A,$26                   ; doru
    .byte $ED, $45,$25                   ; doro
    .byte $F3, $46,$5E, $46,$5F, $46,$5D, $6C,$45                                            ; don
    .byte $F3, $D6, $EA, $50,$27         ; donburi

;; The kanji whose reading starts with na.
DictionaryNa:
    .byte $4C,$3E, $46,$60, $3A,$5A, $46,$61, $32,$58                                        ; na
    .byte $A4, $46,$62, $4C,$35          ; nai
    .byte $A8, $49,$44                   ; nae
    .byte $AA, $3E,$30, $4D,$31, $44,$3E                                                     ; nao
    .byte $AB, $43,$66, $43,$67          ; naka
    .byte $AB, $EC, $4C,$5E              ; nakare
    .byte $AC, $31,$4A                   ; naga
    .byte $AC, $A4, $44,$39              ; nagai
    .byte $AC, $E1, $EB, $44,$2F         ; nagameru
    .byte $AC, $E9, $46,$63              ; nagara
    .byte $AC, $EC, $EB, $4E,$2E         ; nagareru
    .byte $AE, $46,$65, $46,$64          ; nagi
    .byte $AE, $B5, $3D,$6D, $44,$75     ; nagisa
    .byte $AF, $4C,$44, $35,$63, $53,$2D                                                     ; naku
    .byte $B0, $46,$65                   ; nagu
    .byte $B0, $EB, $32,$25              ; naguru
    .byte $B2, $AF, $43,$32, $43,$37     ; nageku
    .byte $B2, $EB, $45,$6A              ; nageru
    .byte $B5, $B1, $3E,$70              ; nasake
    .byte $B7, $4D,$7C                   ; nasi
    .byte $B9, $32,$58                   ; nasu
    .byte $BE, $46,$66                   ; nazo
    .byte $C0, $46,$67                   ; nada
    .byte $C4, $32,$46, $46,$68          ; natu
    .byte $C4, $AB, $B7, $A4, $32,$7B    ; natukasii
    .byte $C7, $EB, $49,$6F              ; naderu
    .byte $C9, $45,$79                   ; nado
    .byte $CA, $3C,$37                   ; nana
    .byte $CA, $E1, $3C,$50              ; naname
    .byte $CB, $32,$3F                   ; nani
    .byte $D9, $46,$69                   ; nabe
    .byte $DE, $40,$38                   ; nama
    .byte $DE, $EA, $31,$74, $6B,$42     ; namari
    .byte $DF, $47,$48, $4A,$42, $4F,$32                                                     ; nami
    .byte $DF, $C0, $4E,$5E, $5E,$25     ; namida
    .byte $E1, $EB, $67,$53              ; nameru
    .byte $E4, $E0, $47,$3A              ; nayamu
    .byte $E9, $46,$6A                   ; nara
    .byte $E9, $A6, $3D,$2C, $4A,$6F     ; narau
    .byte $E9, $D6, $4A,$42              ; narabu
    .byte $EA, $4C,$69                   ; nari
    .byte $EB, $40,$2E                   ; naru
    .byte $EC, $46,$6B                   ; nare
    .byte $EC, $EB, $34,$37, $46,$6B     ; nareru
    .byte $EF, $46,$6C                   ; nawa
    .byte $EF, $C6, $46,$6D              ; nawate
    .byte $F3, $46,$6E, $46,$71, $46,$70, $46,$6F, $30,$49                                   ; nan
    .byte $F3, $B8, $46,$72              ; nanzi

;; The kanji whose reading starts with ni.
DictionaryNi:
    .byte $46,$73, $43,$30, $32,$59, $3C,$24, $46,$74, $46,$75, $46,$76, $50,$31             ; ni
    .byte $A8, $6C,$53                   ; nie
    .byte $AA, $A4, $46,$77              ; nioi
    .byte $AA, $A6, $3D,$2D, $46,$77     ; niou
    .byte $AC, $A4, $36,$6C              ; nigai
    .byte $AE, $E4, $AB, $46,$78         ; nigiyaka
    .byte $AE, $EB, $30,$2E              ; nigiru
    .byte $AE, $EF, $A4, $46,$78         ; nigiwai
    .byte $AF, $46,$79                   ; niku
    .byte $AF, $A4, $41,$7E              ; nikui
    .byte $B2, $EB, $46,$28              ; nigeru
    .byte $B4, $EB, $42,$79              ; nigoru
    .byte $B7, $40,$3E                   ; nisi
    .byte $B7, $AD, $36,$53              ; nisiki
    .byte $B8, $46,$7A                   ; nizi
    .byte $B8, $E5, $A6, $46,$7B         ; nizyuu
    .byte $BB, $34,$66, $35,$36          ; nise
    .byte $C1, $46,$7C                   ; niti
    .byte $CA, $A6, $43,$34              ; ninau
    .byte $D6, $A4, $46,$5F              ; nibui
    .byte $E5, $A6, $46,$7E, $46,$7D     ; nyuu
    .byte $E7, $47,$21                   ; nyo
    .byte $E7, $A6, $47,$22              ; nyou
    .byte $E9, $47,$23                   ; nira
    .byte $EB, $3C,$51, $3B,$77          ; niru
    .byte $EF, $44,$6D                   ; niwa
    .byte $EF, $AB, $32,$64              ; niwaka
    .byte $EF, $C8, $EA, $37,$5C         ; niwatori
    .byte $F3, $3F,$4D, $47,$24, $47,$27, $47,$26, $47,$25                                   ; nin

;; The kanji whose reading starts with nu.
DictionaryNu:
    .byte $A6, $4B,$25                   ; nuu
    .byte $AB, $39,$47                   ; nuka
    .byte $AF, $48,$34                   ; nuku
    .byte $B0, $43,$26                   ; nugu
    .byte $B7, $3C,$67                   ; nusi
    .byte $B9, $E0, $45,$70              ; nusumu
    .byte $CE, $49,$5B                   ; nuno
    .byte $DE, $3E,$42                   ; numa
    .byte $EB, $45,$49                   ; nuru
    .byte $EC, $47,$28                   ; nure
    .byte $EC, $EB, $47,$28              ; nureru

;; The kanji whose reading starts with ne.
DictionaryNe:
    .byte $43,$4D, $47,$29, $47,$2A, $3A,$2C                                                 ; ne
    .byte $A4, $47,$2B                   ; nei
    .byte $AE, $47,$2C                   ; negi
    .byte $B3, $47,$2D                   ; neko
    .byte $B8, $EB, $47,$31              ; neziru
    .byte $BA, $DF, $41,$4D              ; nezumi
    .byte $BF, $E0, $45,$4A              ; netamu
    .byte $C4, $47,$2E                   ; netu
    .byte $D0, $EB, $47,$34              ; nebaru
    .byte $E0, $EB, $4C,$32              ; nemuru
    .byte $E9, $A6, $41,$40              ; nerau
    .byte $EB, $3F,$32, $4F,$23, $4E,$7B                                                     ; neru
    .byte $F3, $47,$2F, $41,$33, $47,$30, $47,$33, $47,$31, $47,$34, $47,$32                 ; nen

;; The kanji whose reading starts with no.
DictionaryNo:
    .byte $4C,$6E, $47,$37, $47,$35, $47,$36, $47,$38                                        ; no
    .byte $A6, $47,$3D, $47,$40, $47,$3E, $47,$3C, $47,$3A, $47,$3B, $47,$3F, $47,$39        ; nou
    .byte $39,$44
    .byte $AD, $38,$2E                   ; noki
    .byte $B3, $AE, $EA, $35,$78         ; nokogiri
    .byte $BE, $AD, $47,$41              ; nozoki
    .byte $BE, $AF, $3D,$7C, $47,$41     ; nozoku
    .byte $C9, $30,$76, $39,$22          ; nodo
    .byte $CE, $B7, $EB, $47,$4D         ; nonosiru
    .byte $D3, $EB, $3F,$2D              ; nobiru
    .byte $D6, $3F,$2E                   ; nobu
    .byte $DC, $EA, $56,$70              ; nobori
    .byte $DC, $EB, $3E,$3A              ; noboru
    .byte $DF, $47,$42                   ; nomi
    .byte $E0, $30,$7B, $46,$5D          ; nomu
    .byte $EA, $4B,$21, $35,$2C, $35,$2A, $45,$35, $42,$27, $37,$7B, $48,$4F, $38,$52        ; nori
    .byte $36,$6B
    .byte $EB, $3E,$68                   ; noru
    .byte $ED, $A6, $3C,$76              ; norou
    .byte $F3, $44,$2A                   ; non

;; The kanji whose reading starts with ha.
DictionaryHa:
    .byte $4D,$55, $47,$49, $47,$48, $47,$4B, $3B,$75, $3F,$4F, $47,$43, $47,$45, $47,$46    ; ha
    .byte $47,$4A, $47,$44, $47,$47, $48,$76
    .byte $A4, $47,$5B, $47,$54, $47,$58, $47,$53, $47,$51, $47,$55, $47,$50, $47,$52        ; hai
    .byte $47,$5A, $47,$59, $33,$25, $47,$56, $47,$57, $47,$67, $66,$75
    .byte $A6, $47,$67                   ; hau
    .byte $A8, $47,$68, $6A,$24          ; hae
    .byte $AB, $4A,$68                   ; haka
    .byte $AB, $DE, $38,$53              ; hakama
    .byte $AB, $EA, $47,$69              ; hakari
    .byte $AB, $EB, $42,$2C, $4B,$45     ; hakaru
    .byte $AC, $CD, $39,$5D              ; hagane
    .byte $AE, $47,$6B, $47,$6A          ; hagi
    .byte $AF, $47,$72, $4D,$7A, $47,$6E, $47,$77, $47,$76, $41,$5D, $47,$70, $47,$71        ; haku
    .byte $47,$75, $47,$6F, $47,$6C, $47,$73, $45,$47, $47,$74, $33,$7C, $47,$6D, $60,$61
    .byte $64,$36
    .byte $B0, $47,$6D                   ; hagu
    .byte $B2, $46,$45                   ; hage
    .byte $B2, $B7, $A4, $37,$63, $4E,$75                                                    ; hagesii
    .byte $B2, $E0, $4E,$65              ; hagemu
    .byte $B3, $48,$22, $48,$21          ; hako
    .byte $B5, $DF, $6E,$77              ; hasami
    .byte $B5, $E0, $36,$34, $59,$51     ; hasamu
    .byte $B6, $DE, $48,$23              ; hazama
    .byte $B7, $36,$36, $43,$3C, $48,$24                                                     ; hasi
    .byte $B7, $B4, $44,$74              ; hasigo
    .byte $B7, $D0, $DF, $3F,$3A         ; hasibami
    .byte $B7, $E9, $43,$6C              ; hasira
    .byte $B7, $EB, $41,$76              ; hasiru
    .byte $B8, $43,$51                   ; hazi
    .byte $B8, $E1, $3B,$4F, $48,$25     ; hazime
    .byte $B9, $4F,$21, $4D,$56          ; hasu
    .byte $BA, $48,$26                   ; hazu
    .byte $BB, $EB, $43,$5A              ; haseru
    .byte $BC, $48,$27                   ; haze
    .byte $BF, $48,$28, $48,$2A, $34,$7A, $48,$2B, $3F,$41                                   ; hata
    .byte $BF, $B1, $48,$2A, $48,$2B     ; hatake
    .byte $BF, $E9, $AF, $46,$2F         ; hataraku
    .byte $C0, $48,$29                   ; hada
    .byte $C0, $AB, $4D,$67              ; hadaka
    .byte $C1, $48,$2C, $4B,$2A, $48,$2D                                                     ; hati
    .byte $C4, $48,$2F, $3D,$69, $48,$31, $48,$30, $48,$2E                                   ; hatu
    .byte $C6, $32,$4C                   ; hate
    .byte $C8, $48,$37                   ; hato
    .byte $CA, $32,$56, $32,$5A, $49,$21                                                     ; hana
    .byte $CA, $B7, $4F,$43, $48,$38, $52,$74                                                ; hanasi
    .byte $CA, $B9, $4A,$7C              ; hanasu
    .byte $CA, $CF, $C0, $3F,$53         ; hanahada
    .byte $CA, $EC, $EB, $4E,$25         ; hanareru
    .byte $CA, $EF, $48,$39              ; hanawa
    .byte $CB, $3E,$7D                   ; hani
    .byte $CD, $31,$29                   ; hane
    .byte $CF, $4A,$6C                   ; haha
    .byte $D0, $49,$7D, $36,$52          ; haba
    .byte $D0, $AB, $EB, $58,$5F         ; habakaru
    .byte $DE, $49,$4D, $5F,$40          ; hama
    .byte $DE, $B0, $EA, $48,$3A         ; hamaguri
    .byte $E4, $A4, $41,$61, $42,$2E     ; hayai
    .byte $E4, $B7, $4E,$53, $53,$72     ; hayasi
    .byte $E4, $D6, $B5, $48,$3B         ; hayabusa
    .byte $E9, $38,$36, $4A,$22, $66,$6C                                                     ; hara
    .byte $E9, $A6, $4A,$27              ; harau
    .byte $E9, $E0, $55,$54              ; haramu
    .byte $EA, $3F,$4B, $4E,$42, $6F,$2A                                                     ; hari
    .byte $EB, $3D,$55, $44,$25, $45,$3D                                                     ; haru
    .byte $EB, $AB, $4D,$5A              ; haruka
    .byte $EC, $40,$32                   ; hare
    .byte $EC, $EB, $3C,$70              ; hareru
    .byte $F3, $48,$3F, $48,$3E, $3A,$65, $48,$3D, $48,$4E, $3A,$64, $48,$44, $48,$4C        ; han
    .byte $48,$47, $48,$48, $48,$53, $48,$4B, $48,$3C, $48,$4F, $48,$49, $48,$42, $48,$4A
    .byte $48,$4D, $48,$41, $48,$43, $48,$52, $48,$46, $48,$51, $48,$40, $48,$45, $48,$50
    .byte $48,$59, $5C,$51, $48,$28

;; The kanji whose reading starts with ba.
DictionaryBa:
    .byte $3E,$6C, $47,$4F, $47,$4C, $47,$4E, $47,$4D                                        ; ba
    .byte $A4, $47,$64, $47,$63, $47,$5C, $47,$5F, $47,$5E, $47,$5D, $47,$65, $47,$66        ; bai
    .byte $47,$62, $47,$60, $47,$61
    .byte $AF, $47,$7A, $4B,$3D, $4B,$6B, $47,$7E, $47,$79, $47,$7B, $47,$78, $47,$7C        ; baku
    .byte $47,$7D
    .byte $C4, $48,$34, $48,$33, $48,$36, $48,$32, $48,$35                                   ; batu
    .byte $F3, $48,$56, $48,$3D, $48,$44, $48,$57, $48,$3C, $48,$55, $48,$58, $48,$54        ; ban
    .byte $48,$5A, $48,$59, $47,$45

;; The kanji whose reading starts with hi.
DictionaryHi:
    .byte $46,$7C, $48,$71, $32,$50, $48,$74, $48,$66, $4D,$5B, $48,$73, $48,$60, $48,$6B    ; hi
    .byte $48,$63, $48,$6F, $48,$5D, $48,$69, $48,$72, $48,$61, $48,$68, $45,$74, $48,$6E
    .byte $49,$30, $48,$64, $48,$75, $48,$65, $48,$5E, $48,$6A, $48,$67, $48,$62, $45,$75
    .byte $48,$5B, $48,$5C, $48,$6C, $48,$5F, $48,$6D, $48,$70, $48,$76, $48,$7B, $55,$39
    .byte $6C,$5D
    .byte $A4, $E9, $AE, $49,$22         ; hiiragi
    .byte $A8, $49,$23                   ; hie
    .byte $AB, $A8, $39,$35              ; hikae
    .byte $AB, $EA, $38,$77              ; hikari
    .byte $AC, $B7, $45,$6C              ; higasi
    .byte $AC, $E0, $4A,$48              ; higamu
    .byte $AD, $49,$24, $49,$25          ; hiki
    .byte $AF, $30,$7A, $43,$46, $31,$48                                                     ; hiku
    .byte $AF, $A4, $44,$63              ; hikui
    .byte $B2, $49,$26, $71,$79          ; hige
    .byte $B3, $49,$27                   ; hiko
    .byte $B5, $35,$57                   ; hisa
    .byte $B5, $B4, $49,$3B              ; hisago
    .byte $B5, $B7, $48,$5F              ; hisasi
    .byte $B6, $49,$28                   ; hiza
    .byte $B7, $49,$29                   ; hisi
    .byte $B7, $E3, $AF, $3C,$5D         ; hisyaku
    .byte $B8, $49,$2A, $39,$4F, $67,$3E                                                     ; hizi
    .byte $B8, $EA, $40,$3B              ; hiziri
    .byte $BA, $DF, $4F,$44              ; hizumi
    .byte $BF, $A4, $33,$5B              ; hitai
    .byte $BF, $B9, $3F,$3B              ; hitasu
    .byte $C0, $6A,$7E                   ; hida
    .byte $C0, $EA, $3A,$38              ; hidari
    .byte $C4, $49,$2C, $49,$2E, $48,$67, $49,$2B, $49,$2D, $49,$2F                          ; hitu
    .byte $C4, $AE, $34,$3D, $5B,$4D     ; hitugi
    .byte $C4, $B8, $4C,$24, $4D,$53     ; hituzi
    .byte $C5, $E1, $44,$7D              ; hidume
    .byte $C7, $3D,$28                   ; hide
    .byte $C8, $3F,$4D                   ; hito
    .byte $C8, $B7, $3F,$4E              ; hitosi
    .byte $C8, $B7, $A4, $45,$79         ; hitosii
    .byte $C8, $DF, $46,$37              ; hitomi
    .byte $C8, $EA, $46,$48              ; hitori
    .byte $C9, $A4, $39,$73              ; hidoi
    .byte $CA, $3F,$77, $6E,$41          ; hina
    .byte $CD, $EB, $47,$31              ; hineru
    .byte $CE, $AD, $49,$30, $5B,$58     ; hinoki
    .byte $DE, $32,$4B                   ; hima
    .byte $E1, $49,$31, $49,$32          ; hime
    .byte $E2, $49,$33                   ; himo
    .byte $E3, $AF, $49,$34, $33,$7C     ; hyaku
    .byte $E4, $4E,$64                   ; hiya
    .byte $E7, $A6, $49,$3D, $49,$3E, $49,$38, $49,$3C, $49,$39, $47,$6F, $49,$36, $49,$3A   ; hyou
    .byte $49,$37, $49,$3B, $49,$3F, $71,$28
    .byte $E9, $4A,$3F, $4B,$67          ; hira
    .byte $E9, $E1, $AF, $41,$2E         ; hirameku
    .byte $EB, $43,$6B, $49,$48, $48,$76, $49,$47                                            ; hiru
    .byte $EB, $E0, $36,$31              ; hirumu
    .byte $EC, $49,$49                   ; hire
    .byte $ED, $4D,$4E, $39,$28, $39,$2D, $39,$30, $39,$40, $47,$6E                          ; hiro
    .byte $ED, $A4, $57,$22              ; hiroi
    .byte $ED, $A6, $3D,$26              ; hirou
    .byte $ED, $B7, $34,$32              ; hirosi
    .byte $F3, $49,$4A, $49,$4D, $49,$4F, $49,$50, $49,$51, $49,$4B, $49,$4C, $49,$4E        ; hin

;; The kanji whose reading starts with bi.
DictionaryBi:
    .byte $48,$7E, $48,$77, $48,$78, $48,$79, $49,$21, $48,$7D, $48,$7C, $48,$7A, $48,$7B    ; bi
    .byte $55,$3B, $69,$2F
    .byte $E5, $A6, $49,$35              ; byuu
    .byte $E7, $A6, $49,$42, $49,$43, $49,$41, $49,$44, $49,$45, $49,$46, $49,$40            ; byou
    .byte $F3, $4A,$58, $49,$52, $49,$53                                                     ; bin

;; The kanji whose reading starts with hu.
DictionaryHu:
    .byte $49,$54, $49,$55, $49,$57, $49,$5C, $49,$59, $49,$58, $49,$5F, $49,$69, $49,$61    ; hu
    .byte $49,$5B, $49,$63, $49,$62, $49,$6A, $49,$5E, $49,$68, $49,$65, $49,$56, $49,$5D
    .byte $49,$6C, $49,$66, $49,$64, $49,$6D, $49,$6B, $4A,$63, $49,$60, $49,$67, $49,$5A
    .byte $6B,$3E
    .byte $A6, $49,$77, $49,$75, $49,$76                                                     ; huu
    .byte $A8, $45,$2B                   ; hue
    .byte $AB, $A4, $3F,$3C              ; hukai
    .byte $AD, $49,$78, $49,$79          ; huki
    .byte $AF, $4A,$21, $49,$7E, $49,$7C, $49,$7B, $49,$7D, $4A,$23, $3F,$61, $49,$7A        ; huku
    .byte $4A,$22, $4A,$24, $3F,$21, $49,$78
    .byte $AF, $E0, $34,$5E              ; hukumu
    .byte $AF, $ED, $42,$5E              ; hukuro
    .byte $AF, $ED, $A6, $5B,$66         ; hukurou
    .byte $B1, $EB, $43,$3F              ; hukeru
    .byte $B5, $4B,$3C                   ; husa
    .byte $B7, $40,$61                   ; husi
    .byte $B8, $46,$23                   ; huzi
    .byte $B9, $49,$7A, $32,$69          ; husu
    .byte $B9, $DE, $32,$28              ; husuma
    .byte $BB, $B0, $4B,$49              ; husegu
    .byte $BF, $41,$50, $33,$38          ; huta
    .byte $BF, $BF, $D3, $3A,$46         ; hutatabi
    .byte $C0, $3B,$25                   ; huda
    .byte $C1, $4A,$25, $31,$6F, $5E,$3C                                                     ; huti
    .byte $C4, $4A,$27, $4A,$28, $4A,$26                                                     ; hutu
    .byte $C7, $49,$2E                   ; hude
    .byte $C8, $A4, $42,$40              ; hutoi
    .byte $C8, $B3, $ED, $32,$7B         ; hutokoro
    .byte $CA, $4A,$2B                   ; huna
    .byte $CD, $41,$25, $3D,$2E          ; hune
    .byte $DF, $4A,$38                   ; humi
    .byte $E0, $46,$27                   ; humu
    .byte $E2, $C8, $4F,$3C              ; humoto
    .byte $E6, $45,$5F                   ; huyu
    .byte $EB, $3F,$36                   ; huru
    .byte $EB, $A4, $38,$45              ; hurui
    .byte $EB, $A8, $EB, $3F,$4C         ; hurueru
    .byte $F3, $4A,$2C, $4A,$34, $4A,$36, $4A,$33, $4A,$2E, $4A,$30, $4A,$37, $4A,$2F        ; hun
    .byte $4A,$32, $4A,$35, $4A,$2D, $4A,$31

;; The kanji whose reading starts with bu.
DictionaryBu:
    .byte $49,$74, $49,$70, $49,$71, $49,$6E, $49,$6F, $49,$72, $49,$73                      ; bu
    .byte $BF, $46,$5A                   ; buta
    .byte $C4, $4A,$2A, $4A,$29          ; butu
    .byte $F3, $4A,$2C, $4A,$38, $4A,$39                                                     ; bun

;; The kanji whose reading starts with pu.
DictionaryPu:
    .byte $F3, $4A,$2D                   ; pun

;; The kanji whose reading starts with he.
DictionaryHe:
    .byte $55,$7B                        ; he
    .byte $A4, $4A,$3F, $4A,$3C, $4A,$42, $4A,$41, $4A,$3B, $4A,$44, $4A,$40, $4A,$45        ; hei
    .byte $4A,$3D, $4A,$3E, $4A,$3A, $4A,$43
    .byte $AD, $4A,$49, $4A,$4A, $4A,$4B, $4A,$48, $60,$7A, $6D,$64                          ; heki
    .byte $BD, $67,$41                   ; heso
    .byte $D3, $3C,$58                   ; hebi
    .byte $E9, $4A,$4F                   ; hera
    .byte $F3, $4A,$51, $4A,$54, $4A,$55, $4A,$56, $4A,$52, $4A,$53, $4A,$50, $4A,$57        ; hen
    .byte $6E,$34

;; The kanji whose reading starts with be.
DictionaryBe:
    .byte $4A,$55                        ; be
    .byte $A4, $4A,$46                   ; bei
    .byte $C4, $4A,$4C, $4A,$4D, $4A,$4E                                                     ; betu
    .byte $CB, $39,$48                   ; beni
    .byte $F3, $4A,$58, $4A,$5B, $4A,$59, $4A,$5C, $4A,$5A, $48,$50                          ; ben

;; The kanji whose reading starts with pe.
DictionaryPe:
    .byte $BC, $B8, $4A,$47              ; pezezi
    .byte $A4, $B8, $4A,$47              ; peizi

;; The kanji whose reading starts with ho.
DictionaryHo:
    .byte $4A,$5D, $4A,$62, $4A,$64, $4A,$61, $4A,$5E, $4A,$66, $4A,$65, $48,$41, $4A,$5F    ; ho
    .byte $4A,$63, $4A,$60, $67,$54
    .byte $A6, $4A,$7D, $4B,$21, $4A,$7C, $4A,$73, $4A,$75, $4B,$2D, $4B,$2C, $4B,$2E        ; hou
    .byte $4A,$71, $49,$75, $4B,$27, $4A,$74, $4B,$25, $4A,$76, $4B,$24, $4B,$32, $4A,$7A
    .byte $4B,$23, $4B,$31, $4A,$7E, $4B,$22, $4A,$78, $4B,$2B, $4B,$26, $30,$29, $4B,$2A
    .byte $4A,$70, $4B,$29, $4A,$7B, $4B,$28, $4B,$30, $4A,$6F, $4A,$72, $46,$3E, $4A,$77
    .byte $4A,$79, $4B,$2F, $57,$47
    .byte $A6, $AD, $64,$36              ; houki
    .byte $A8, $4B,$4A                   ; hoe
    .byte $A8, $EB, $4B,$4A, $52,$76     ; hoeru
    .byte $AA, $4B,$51, $4B,$4B          ; hoo
    .byte $AB, $42,$3E                   ; hoka
    .byte $AC, $E9, $AB, $4F,$2F         ; hogaraka
    .byte $AF, $4B,$4C                   ; hoku
    .byte $B3, $4C,$37, $4B,$48, $37,$61                                                     ; hoko
    .byte $B3, $E9, $63,$2C              ; hokora
    .byte $B3, $EA, $54,$3C              ; hokori
    .byte $B3, $EB, $38,$58              ; hokoru
    .byte $B3, $ED, $D3, $EB, $43,$3E    ; hokorobiru
    .byte $B7, $40,$31                   ; hosi
    .byte $B9, $34,$33                   ; hosu
    .byte $BD, $A4, $3A,$59              ; hosoi
    .byte $BF, $EB, $37,$56, $6A,$25     ; hotaru
    .byte $C8, $B1, $4A,$29              ; hotoke
    .byte $C8, $F3, $C9, $4B,$58         ; hotondo
    .byte $C9, $44,$78                   ; hodo
    .byte $CD, $39,$7C                   ; hone
    .byte $CE, $AA, $31,$6A, $31,$6B     ; honoo
    .byte $CE, $AB, $50,$3C              ; honoka
    .byte $DE, $EC, $4D,$40              ; homare
    .byte $E1, $EB, $3E,$5E, $4B,$2B     ; homeru
    .byte $E9, $46,$36                   ; hora
    .byte $EA, $4B,$59                   ; hori
    .byte $EB, $44,$26, $37,$21          ; horu
    .byte $EC, $EB, $39,$7B              ; horeru
    .byte $ED, $4B,$5A                   ; horo
    .byte $ED, $D3, $EB, $4C,$47         ; horobiru
    .byte $ED, $D6, $4B,$34              ; horobu
    .byte $F3, $4B,$5C, $4B,$5D, $4B,$5B, $48,$40                                            ; hon

;; The kanji whose reading starts with bo.
DictionaryBo:
    .byte $4A,$67, $4A,$6C, $4C,$4F, $4A,$6B, $4A,$68, $4A,$6D, $4A,$69, $4A,$6E, $32,$34    ; bo
    .byte $4A,$6A
    .byte $A6, $4B,$3E, $4B,$49, $4B,$42, $4B,$3C, $4B,$47, $4B,$3D, $4B,$34, $4B,$3A        ; bou
    .byte $4B,$40, $4B,$37, $4B,$41, $4B,$39, $4B,$3B, $4B,$35, $4B,$38, $4B,$44, $4B,$45
    .byte $4B,$46, $4B,$33, $4B,$3F, $4B,$43, $4B,$36, $4B,$48, $5A,$55, $62,$48, $68,$2B
    .byte $6B,$6E
    .byte $AF, $4B,$52, $4B,$4F, $4B,$50, $4B,$53, $4B,$4D, $4B,$51, $4B,$4E, $4B,$54        ; boku
    .byte $BF, $F3, $4B,$55              ; botan
    .byte $C4, $4B,$57, $4B,$56          ; botu
    .byte $F3, $4B,$5E, $4B,$5F, $5B,$70                                                     ; bon

;; The kanji whose reading starts with ma.
DictionaryMa:
    .byte $34,$56, $3F,$3F, $47,$4F, $4B,$63, $4B,$60, $4B,$62, $4B,$61, $62,$43             ; ma
    .byte $A4, $4B,$68, $49,$71, $4B,$67, $4B,$65, $4B,$64, $4B,$66, $62,$46, $6E,$32        ; mai
    .byte $A4, $EB, $4B,$69              ; mairu
    .byte $A8, $41,$30                   ; mae
    .byte $AD, $34,$2C, $4B,$52, $4B,$6A, $3F,$45                                            ; maki
    .byte $AF, $4B,$6B, $47,$45, $4B,$6C, $3B,$35, $3C,$2C                                   ; maku
    .byte $AF, $E9, $4B,$6D              ; makura
    .byte $B0, $ED, $4B,$6E              ; maguro
    .byte $B3, $C8, $3F,$3F, $40,$3F     ; makoto
    .byte $B4, $42,$39                   ; mago
    .byte $B5, $40,$35, $3E,$3B, $4B,$6F, $40,$2F                                            ; masa
    .byte $B5, $EB, $3E,$21              ; masaru
    .byte $B9, $41,$7D, $31,$57, $3E,$23, $4B,$71, $4B,$70                                   ; masu
    .byte $BA, $B7, $A4, $49,$4F         ; mazusii
    .byte $BF, $4B,$74, $4B,$73, $38,$54, $4B,$72                                            ; mata
    .byte $BF, $B0, $38,$59              ; matagu
    .byte $BF, $BF, $AF, $3D,$56         ; matataku
    .byte $C0, $E9, $48,$43              ; madara
    .byte $C1, $44,$2E, $33,$39          ; mati
    .byte $C3, $BF, $AF, $41,$34         ; mattaku
    .byte $C4, $3E,$3E, $42,$54, $4B,$76, $4B,$77, $4B,$75                                   ; matu
    .byte $C4, $B2, $62,$4C              ; matuge
    .byte $C4, $EA, $3A,$57              ; maturi
    .byte $C7, $4B,$78                   ; made
    .byte $C8, $45,$2A                   ; mato
    .byte $C8, $A4, $45,$3B              ; matoi
    .byte $C9, $41,$6B                   ; mado
    .byte $C9, $A6, $4F,$47              ; madou
    .byte $CA, $A4, $BF, $50,$59         ; manaita
    .byte $CA, $D6, $55,$5C              ; manabu
    .byte $CD, $AF, $3E,$37              ; maneku
    .byte $DC, $ED, $B7, $38,$38         ; maborosi
    .byte $DE, $4B,$79, $50,$56          ; mama
    .byte $E0, $B7, $69,$7D              ; mamusi
    .byte $E1, $46,$26                   ; mame
    .byte $E2, $EB, $3C,$69              ; mamoru
    .byte $E6, $4B,$7A, $48,$7D          ; mayu
    .byte $E6, $BA, $DF, $42,$63         ; mayuzumi
    .byte $E6, $DF, $43,$49              ; mayumi
    .byte $E8, $A6, $4C,$42              ; mayou
    .byte $EA, $35,$47, $5D,$5C          ; mari
    .byte $EB, $34,$5D                   ; maru
    .byte $EC, $35,$29                   ; mare
    .byte $ED, $4B,$7B                   ; maro
    .byte $F3, $4B,$7C, $4B,$7E, $4C,$21, $4B,$7D, $4C,$22, $52,$58, $5E,$60, $68,$5F        ; man
    .byte $71,$3D
    .byte $F3, $B8, $52,$44              ; manzi

;; The kanji whose reading starts with mi.
DictionaryMi:
    .byte $3C,$42, $48,$7E, $3F,$48, $4C,$23, $4C,$24, $4C,$6F, $4C,$25, $4C,$26, $4C,$27    ; mi
    .byte $AC, $AF, $4B,$61              ; migaku
    .byte $AD, $34,$34                   ; miki
    .byte $AE, $31,$26                   ; migi
    .byte $B3, $56,$60                   ; miko
    .byte $B3, $C8, $CE, $EA, $3E,$5B    ; mikotonori
    .byte $B5, $AA, $41,$60              ; misao
    .byte $B5, $AD, $4C,$28              ; misaki
    .byte $B8, $AB, $A4, $43,$3B         ; mizikai
    .byte $B8, $E1, $3B,$34              ; mizime
    .byte $BA, $3F,$65, $3F,$70          ; mizu
    .byte $BA, $A6, $DF, $38,$50         ; mizuumi
    .byte $BB, $45,$39                   ; mise
    .byte $BD, $AB, $33,$22              ; misoka
    .byte $BE, $39,$42                   ; mizo
    .byte $C0, $EA, $60,$50              ; midari
    .byte $C0, $EC, $EB, $4D,$70         ; midareru
    .byte $C1, $46,$3B                   ; miti
    .byte $C4, $4B,$7E, $4C,$29, $4C,$2A                                                     ; mitu
    .byte $C4, $B0, $39,$57              ; mitugu
    .byte $C8, $E1, $EB, $47,$27         ; mitomeru
    .byte $C9, $EA, $4E,$50, $3F,$69, $4A,$4B                                                ; midori
    .byte $CA, $33,$27                   ; mina
    .byte $CA, $C8, $39,$41, $4C,$2B     ; minato
    .byte $CA, $DF, $46,$6E              ; minami
    .byte $CA, $E2, $C8, $38,$3B         ; minamoto
    .byte $CB, $AF, $A4, $3D,$39         ; minikui
    .byte $CD, $4A,$76, $4E,$66, $4A,$77, $56,$2A                                            ; mine
    .byte $CE, $4C,$2C, $64,$42          ; mino
    .byte $CE, $EA, $4C,$2D              ; minori
    .byte $CE, $EB, $3C,$42              ; minoru
    .byte $DF, $3C,$2A                   ; mimi
    .byte $DF, $CA, $B0, $B5, $4E,$6A    ; miminagusa
    .byte $E3, $AF, $4C,$2E              ; myaku
    .byte $E4, $35,$5C                   ; miya
    .byte $E4, $B3, $45,$54              ; miyako
    .byte $E7, $A6, $4C,$3E, $4C,$40, $4C,$2F                                                ; myou
    .byte $EA, $4C,$30                   ; miri
    .byte $F3, $4C,$31, $4C,$32          ; min

;; The kanji whose reading starts with mu.
DictionaryMu:
    .byte $4C,$33, $4C,$35, $4C,$34, $4C,$38, $4C,$36, $4C,$37, $4C,$39                      ; mu
    .byte $AB, $A8, $EB, $37,$5E         ; mukaeru
    .byte $AB, $B7, $40,$4E              ; mukasi
    .byte $AD, $38,$7E                   ; muki
    .byte $AE, $47,$7E                   ; mugi
    .byte $AF, $4C,$3A                   ; muku
    .byte $AF, $A4, $EB, $3D,$37         ; mukuiru
    .byte $B0, $E9, $4E,$2A              ; mugura
    .byte $B3, $4C,$3B, $54,$66          ; muko
    .byte $B4, $A4, $39,$73              ; mugoi
    .byte $B7, $43,$6E                   ; musi
    .byte $B9, $3E,$78                   ; musu
    .byte $B9, $E1, $4C,$3C              ; musume
    .byte $BA, $AB, $B7, $A4, $46,$71    ; muzukasii
    .byte $C1, $4A,$5C                   ; muti
    .byte $C4, $4B,$53                   ; mutu
    .byte $CD, $3D,$21, $36,$3B, $3B,$5D, $45,$6F                                            ; mune
    .byte $E9, $42,$3C                   ; mura
    .byte $E9, $B5, $AD, $3B,$67         ; murasaki
    .byte $EC, $37,$32                   ; mure
    .byte $ED, $3C,$3C                   ; muro

;; The kanji whose reading starts with me.
DictionaryMe:
    .byte $4C,$5C, $34,$63, $32,$6A      ; me
    .byte $A4, $4C,$3E, $4C,$40, $4C,$3F, $4C,$41, $4C,$43, $4C,$44, $4C,$42, $4C,$3D        ; mei
    .byte $4C,$45, $62,$54, $6E,$49
    .byte $AB, $B1, $3E,$2A              ; mekake
    .byte $B0, $EB, $3D,$64              ; meguru
    .byte $B9, $3E,$24, $4C,$46, $3B,$73                                                     ; mesu
    .byte $BA, $E9, $B7, $A4, $44,$41    ; mezurasii
    .byte $C4, $4C,$47                   ; metu
    .byte $C8, $EB, $55,$38              ; metoru
    .byte $F3, $4C,$4C, $4C,$48, $4C,$4A, $4C,$49, $4C,$4D, $4C,$4B                          ; men

;; The kanji whose reading starts with mo.
DictionaryMo:
    .byte $4C,$4F, $4C,$50, $41,$53, $41,$74, $4C,$4E                                        ; mo
    .byte $A6, $4C,$53, $4C,$56, $4C,$54, $4C,$55, $4C,$57, $4C,$52, $4C,$58, $4C,$51        ; mou
    .byte $5B,$24, $5B,$2F
    .byte $A6, $B1, $4C,$59              ; mouke
    .byte $A6, $B1, $EB, $4C,$59         ; moukeru
    .byte $A6, $B9, $3F,$3D              ; mousu
    .byte $A6, $C7, $EB, $37,$58         ; mouderu
    .byte $A8, $EB, $47,$33, $4B,$28     ; moeru
    .byte $AF, $4C,$5C, $4C,$5A, $4C,$5B, $4C,$5D                                            ; moku
    .byte $B0, $EB, $40,$78              ; moguru
    .byte $C0, $A8, $EB, $4C,$65         ; modaeru
    .byte $C1, $4C,$5F, $4C,$5E, $71,$36                                                     ; moti
    .byte $C1, $A4, $EB, $4D,$51         ; motiiru
    .byte $C3, $C8, $E2, $3A,$47, $4C,$60                                                    ; mottomo
    .byte $C6, $A2, $BD, $D6, $4F,$2E    ; moteasobu
    .byte $C8, $4B,$5C, $38,$35, $34,$70, $41,$47                                            ; moto
    .byte $C8, $E1, $EB, $4F,$4B         ; motomeru
    .byte $C9, $EA, $4C,$61              ; modori
    .byte $C9, $EB, $4C,$61              ; modoru
    .byte $CE, $3C,$54, $4A,$2A          ; mono
    .byte $DF, $4C,$62                   ; momi
    .byte $E2, $49,$34, $45,$6D, $42,$5C                                                     ; momo
    .byte $E9, $A4, $4C,$63              ; morai
    .byte $E9, $A6, $4C,$63              ; morau
    .byte $EA, $3F,$39, $40,$39, $45,$4E                                                     ; mori
    .byte $EC, $31,$4C                   ; more
    .byte $EC, $EB, $4F,$33              ; moreru
    .byte $ED, $A4, $40,$48              ; moroi
    .byte $F3, $4C,$64, $4C,$67, $4C,$66, $4C,$65                                            ; mon
    .byte $F3, $E1, $4C,$68              ; monme

;; The kanji whose reading starts with ya.
DictionaryYa:
    .byte $4C,$6E, $32,$30, $4C,$6B, $4C,$70, $4C,$6F, $4C,$69, $4C,$6A, $3A,$48, $4C,$6C    ; ya
    .byte $40,$7D, $4C,$6D, $43,$2B
    .byte $A4, $D0, $51,$63              ; yaiba
    .byte $AB, $BF, $34,$5B, $34,$5C     ; yakata
    .byte $AF, $4C,$73, $4C,$74, $4C,$72, $3E,$46, $4C,$75, $4C,$76, $4C,$71                 ; yaku
    .byte $B0, $E9, $4F,$26              ; yagura
    .byte $B7, $5C,$3F                   ; yasi
    .byte $B7, $AD, $45,$21              ; yasiki
    .byte $B7, $ED, $3C,$52              ; yasiro
    .byte $B9, $42,$59, $4C,$77, $39,$2F, $47,$2B                                            ; yasu
    .byte $B9, $A4, $30,$42              ; yasui
    .byte $BB, $EB, $41,$69              ; yaseru
    .byte $C4, $45,$5B                   ; yatu
    .byte $C8, $A6, $38,$5B, $4D,$43     ; yatou
    .byte $C9, $3D,$49                   ; yado
    .byte $CA, $AE, $4C,$78, $4D,$4C     ; yanagi
    .byte $D6, $4C,$79, $69,$2E          ; yabu
    .byte $D6, $EB, $47,$4B              ; yaburu
    .byte $DE, $3B,$33                   ; yama
    .byte $DE, $A4, $49,$42              ; yamai
    .byte $DE, $C8, $4F,$41              ; yamato
    .byte $DF, $30,$47                   ; yami
    .byte $EA, $41,$64, $4C,$7A, $41,$79                                                     ; yari
    .byte $EF, $E9, $AB, $A4, $46,$70, $3D,$40                                               ; yawarakai

;; The kanji whose reading starts with yu.
DictionaryYu:
    .byte $4D,$22, $4C,$7D, $45,$72, $4D,$21, $4C,$7B, $4C,$7E, $4C,$7C, $53,$48             ; yu
    .byte $A4, $30,$64, $4D,$23, $30,$54                                                     ; yui
    .byte $A6, $4D,$2D, $4D,$25, $4D,$33, $4D,$3A, $4D,$27, $4D,$37, $4D,$39, $4D,$3B        ; yuu
    .byte $4D,$3C, $4D,$26, $4D,$35, $4D,$36, $4D,$34, $4D,$2B, $4D,$2C, $4D,$31, $4D,$24
    .byte $4D,$2A, $4D,$29, $4D,$2F, $4D,$38, $4D,$56, $4D,$28, $4C,$60, $4D,$2E, $4D,$30
    .byte $4D,$32
    .byte $A8, $38,$4E                   ; yue
    .byte $AB, $3E,$32                   ; yuka
    .byte $AD, $39,$2C, $47,$37, $40,$63                                                     ; yuki
    .byte $AF, $39,$54, $40,$42          ; yuku
    .byte $BA, $4D,$2E                   ; yuzu
    .byte $BA, $EB, $3E,$79              ; yuzuru
    .byte $BF, $AB, $4B,$2D              ; yutaka
    .byte $C7, $EB, $68,$27              ; yuderu
    .byte $D3, $3B,$58                   ; yubi
    .byte $DF, $35,$5D                   ; yumi
    .byte $E1, $4C,$34                   ; yume
    .byte $EB, $4D,$49                   ; yuru
    .byte $EB, $A4, $34,$4B              ; yurui

;; The kanji whose reading starts with yo.
DictionaryYo:
    .byte $3B,$4D, $42,$65, $40,$24, $4D,$3F, $4D,$3D, $4C,$6B, $4D,$3E, $4D,$42, $4D,$40    ; yo
    .byte $4D,$41
    .byte $A4, $4E,$49, $41,$31, $3E,$2C                                                     ; yoi
    .byte $A6, $4D,$51, $4D,$4E, $4D,$57, $4D,$55, $4D,$46, $4D,$4D, $4D,$4B, $4D,$5B        ; you
    .byte $4D,$5C, $4D,$58, $4D,$59, $4D,$44, $4D,$48, $4D,$52, $3F,$6C, $4D,$53, $4D,$49
    .byte $4D,$4F, $4D,$4A, $4D,$47, $4D,$45, $31,$4D, $4D,$43, $4D,$5A, $4D,$4C, $4D,$56
    .byte $4D,$50, $4D,$54, $59,$39
    .byte $A6, $E4, $AF, $41,$32         ; youyaku
    .byte $AF, $4D,$61, $4D,$5F, $4D,$63, $4D,$62, $4D,$5E, $4D,$5D, $4D,$60                 ; yoku
    .byte $B3, $32,$23                   ; yoko
    .byte $B7, $35,$41, $4D,$33, $35,$48, $39,$25, $4B,$27, $32,$42                          ; yosi
    .byte $C9, $4D,$64                   ; yodo
    .byte $C9, $E0, $45,$43              ; yodomu
    .byte $D6, $38,$46                   ; yobu
    .byte $DF, $AC, $A8, $EB, $61,$34    ; yomigaeru
    .byte $E0, $46,$49, $6C,$26          ; yomu
    .byte $E1, $32,$47                   ; yome
    .byte $E2, $AE, $4B,$29              ; yomogi
    .byte $EB, $4C,$6B, $34,$73, $47,$32                                                     ; yoru
    .byte $ED, $A4, $33,$3B              ; yoroi
    .byte $ED, $B7, $AF, $35,$39         ; yorosiku
    .byte $EF, $A4, $3C,$65              ; yowai
    .byte $F3, $3B,$4D                   ; yon

;; The kanji whose reading starts with ra.
DictionaryRa:
    .byte $4D,$65, $4D,$67, $4D,$66      ; ra
    .byte $A4, $4D,$68, $4D,$6A, $4D,$6B, $4D,$69, $61,$7A, $62,$7D                          ; rai
    .byte $AF, $33,$5A, $4D,$6E, $4D,$6D, $4D,$6F, $4D,$6C                                   ; raku
    .byte $C1, $54,$3F, $54,$40          ; rati
    .byte $C4, $51,$6F, $59,$47, $6D,$65                                                     ; ratu
    .byte $F3, $4D,$70, $4D,$72, $4D,$77, $4D,$71, $4D,$73, $4D,$76, $4D,$75, $4D,$74        ; ran
    .byte $73,$42

;; The kanji whose reading starts with ri.
DictionaryRi:
    .byte $4D,$7D, $4D,$78, $4D,$7A, $4E,$22, $4E,$25, $4E,$24, $4D,$7C, $4D,$7B, $4E,$21    ; ri
    .byte $4D,$79, $4D,$7E, $4E,$23, $58,$26, $6B,$4A
    .byte $AD, $4E,$4F                   ; riki
    .byte $AF, $4E,$26                   ; riku
    .byte $C4, $4E,$29, $4E,$28, $4E,$27, $4E,$2A, $58,$4B                                   ; ritu
    .byte $E3, $AF, $4E,$2C, $4E,$2B     ; ryaku
    .byte $E5, $A6, $4E,$29, $4E,$2E, $4E,$35, $4C,$78, $4E,$31, $4E,$34, $4E,$32, $4E,$2F   ; ryuu
    .byte $4E,$33, $4E,$2D, $4E,$30, $4E,$36
    .byte $E7, $4E,$39, $4E,$38, $4E,$3A, $4E,$37                                            ; ryo
    .byte $E7, $A6, $4E,$41, $4E,$3E, $4E,$40, $4E,$49, $4E,$4E, $4E,$4C, $35,$79, $4E,$45   ; ryou
    .byte $4E,$3D, $4E,$3B, $4E,$6E, $4E,$48, $4E,$43, $4E,$3C, $4E,$44, $4E,$4B, $4E,$4D
    .byte $4E,$3F, $4E,$47, $4E,$42, $4E,$46, $4E,$4A, $4E,$6A, $5B,$22, $6D,$52
    .byte $E7, $AF, $4E,$4F, $4E,$50     ; ryoku
    .byte $F3, $4E,$53, $4E,$59, $4E,$58, $4E,$57, $4E,$52, $4E,$55, $4E,$5B, $4E,$51        ; rin
    .byte $4E,$54, $4E,$5A, $4E,$56, $51,$5B, $52,$67, $63,$48, $6D,$38

;; The kanji whose reading starts with ru.
DictionaryRu:
    .byte $4F,$2C, $4E,$5C, $3C,$48      ; ru
    .byte $A4, $4E,$5D, $4E,$60, $4E,$5E, $4E,$5F                                            ; rui

;; The kanji whose reading starts with re.
DictionaryRe:
    .byte $A4, $4E,$70, $4E,$63, $4E,$6B, $4E,$64, $4E,$61, $4E,$69, $4E,$6D, $4E,$6E        ; rei
    .byte $4E,$65, $4E,$6F, $4E,$66, $4E,$68, $4E,$6C, $4E,$62, $4E,$67, $4E,$6A, $63,$39
    .byte $73,$74
    .byte $AD, $4E,$72, $4E,$71, $63,$2A                                                     ; reki
    .byte $C4, $4E,$73, $4E,$75, $4E,$76, $4E,$74                                            ; retu
    .byte $F3, $4F,$22, $4E,$7D, $4E,$78, $4F,$21, $4F,$23, $4E,$7B, $4E,$77, $4E,$7C        ; ren
    .byte $4E,$7E, $4E,$79, $4E,$7A

;; The kanji whose reading starts with ro.
DictionaryRo:
    .byte $4F,$29, $4F,$2A, $4F,$24, $4F,$27, $4F,$25, $48,$27, $4F,$26, $4F,$28             ; ro
    .byte $A6, $4F,$3A, $4F,$2B, $4F,$37, $4F,$2F, $4F,$32, $4F,$2D, $4F,$35, $4F,$39        ; rou
    .byte $4F,$30, $4F,$36, $4F,$33, $4F,$2C, $4F,$34, $4F,$38, $4F,$2E, $4F,$31
    .byte $AF, $4F,$3B, $4F,$3F, $4F,$3C, $4F,$3D, $4F,$3E                                   ; roku
    .byte $F3, $4F,$40                   ; ron

;; The kanji whose reading starts with wa.
DictionaryWa:
    .byte $4F,$42, $4F,$43, $34,$44, $4E,$58, $4F,$41, $47,$47, $47,$4A                      ; wa
    .byte $A4, $4F,$45, $37,$28, $4F,$44                                                     ; wai
    .byte $AB, $A4, $3C,$63              ; wakai
    .byte $AB, $EC, $EB, $4A,$4C         ; wakareru
    .byte $AD, $4F,$46, $66,$7E          ; waki
    .byte $AF, $4F,$47, $4A,$28, $4D,$2F, $4F,$48, $4D,$30                                   ; waku
    .byte $B1, $4C,$75                   ; wake
    .byte $B6, $35,$3B                   ; waza
    .byte $B6, $EF, $A4, $3A,$52, $32,$52                                                    ; wazawai
    .byte $B7, $4F,$49                   ; wasi
    .byte $B9, $EC, $EB, $4B,$3A         ; wasureru
    .byte $BA, $AB, $36,$4F              ; wazuka
    .byte $BA, $E9, $EF, $B7, $A4, $48,$51                                                   ; wazurawasii
    .byte $BF, $4C,$4A, $4C,$49          ; wata
    .byte $BF, $AF, $B7, $3B,$64         ; watakusi
    .byte $BF, $B7, $3B,$64              ; watasi
    .byte $BF, $EA, $4F,$4B, $4F,$4A     ; watari
    .byte $BF, $EB, $4F,$4A              ; wataru
    .byte $C0, $C1, $45,$32              ; wadati
    .byte $CA, $66,$2B                   ; wana
    .byte $CB, $4F,$4C                   ; wani
    .byte $D3, $4F,$4D                   ; wabi
    .byte $D3, $B7, $A4, $50,$4E         ; wabisii
    .byte $D3, $EB, $4F,$4D              ; wabiru
    .byte $E9, $4F,$4E                   ; wara
    .byte $E9, $A6, $3E,$50              ; warau
    .byte $E9, $B8, $70,$5E              ; warazi
    .byte $E9, $D3, $4F,$4F              ; warabi
    .byte $E9, $D9, $46,$38              ; warabe
    .byte $EA, $33,$64                   ; wari
    .byte $EB, $33,$64                   ; waru
    .byte $EB, $A4, $30,$2D              ; warui
    .byte $EC, $38,$63, $32,$66          ; ware
    .byte $F3, $4F,$51, $4F,$53, $4F,$52, $4F,$50                                            ; wan

;; Not used.
AfterDictionary:
    .res 786, $FF

;; Does a function of the converter of single kanji, as <RunConverter> describes. This is the entry for the calls from
;; elsewhere.
.proc KanjiConverter
    JP RunConverter
.endproc

;; Not used.
LastBytes:
    .res 13, $FF
