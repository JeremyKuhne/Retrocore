; retrocore: style=strict
;; APPLE II CHARACTER GENERATORS: THE IIE'S VIDEO ROM, ORIGINAL AND ENHANCED, THE II AND II PLUS'S, AND THE IIGS'S
;;
;; The IIe draws text from a 4 KiB video ROM: 342-0133 in the original IIe and 342-0265 in the Enhanced IIe.
;; The lower 2 KiB is the text font, 256 characters of eight bytes, one per scanline from the top of the
;; cell. Bits 6-0 of a row are its seven dots from right to left, so bit 0 is the leftmost dot. A normal
;; character stores a lit dot as 0 and sets bit 7; an inverse one stores a lit dot as 1 and clears bit 7, the
;; complement of the normal byte.
;;
;;   $00-$3F   inverse uppercase and symbols
;;   $40-$5F   original: inverse uppercase again; Enhanced: MouseText
;;   $60-$7F   inverse lowercase
;;   $80-$BF   normal uppercase and symbols
;;   $C0-$DF   normal uppercase again
;;   $E0-$FF   normal lowercase
;;
;; Codes $40-$7F read these glyphs only with ALTCHARSET on. With it off, the video circuit shows them as
;; $00-$3F, flashing between inverse and normal, so the original IIe's second inverse uppercase set is seen
;; only through ALTCHARSET.
;;
;; The upper 2 KiB is the same in both chips: a table of 256 eight-byte patterns, one for each byte value.
;; Rows 0, 1, 4 and 5 are the byte's seven low bits stored as normal dots, with bit 7 set; row 2 repeats the low
;; nibble's four bits twice across the row's eight, inverted as normal dots are, row 3 is that pattern rotated by
;; two dots, and rows 6 and 7 do the same with the high nibble. Retrocore's video reads only the text font.
;;
;; The Apple II and II Plus use a 2 KiB character generator, 7341-0036 on revision 7 and later boards, with the
;; same 64 glyphs as the IIe's uppercase and symbols but stored another way. Each glyph's top row is blank and
;; its seven rows follow, one scanline lower than the IIe's; bit 6 is the leftmost dot and a lit dot is 1, never
;; stored inverse. Only the underscore differs in shape: five dots on the bottom row rather than seven. The
;; 64 glyphs fill the chip four times, for codes $00-$3F, $40-$7F, $80-$BF and $C0-$FF, and those for $40-$7F
;; and $C0-$FF set bit 7. The board draws a code below $40 inverse and one from $40 to $7F flashing itself,
;; so the chip holds no inverse glyphs and no lowercase.
;;
;; The Apple IIgs's is the 16 KiB 344S0047, which the Mega II reads: eight text fonts, one for each language that
;; the Language register, $C02B, chooses. Each has the Enhanced IIe's 256 codes, stored as the complement: a lit
;; dot is 1 in a normal character, with bit 7 clear, and 0 in an inverse one, with bit 7 set. Its MouseText has two
;; other glyphs at $46 and $47, where the IIe's has the running man. <FontLanguage> says which font is being drawn: the
;; first is the United States', and the others have their own characters, as national versions of ASCII do, at up to
;; ten codes: $23, $40, $5B-$5D, $60 and $7B-$7E.
;;
;; Each glyph is drawn as dots, a row at a time, with the macros <Glyph> and <Row>; <UppercaseGlyphs>,
;; <SymbolGlyphs>, <LowercaseGlyphs> and <MouseTextGlyphs> each draw a set of 32 glyphs, and the end of the file
;; lays the sets out for the chip being built. The chips are data the video circuit reads, not code: there are no
;; routines.
;;
;; Assembles byte-identically to each chip. IIBOARD selects the II and II Plus's 7341-0036 (1; 0, the default,
;; for the IIe's); for the IIe, ENHANCED selects the model (1, the default, for the Enhanced IIe's 342-0265; 0
;; for the original's 342-0133), and IIGS the Apple IIgs's 344S0047 (1; 0 is the default). Maintained by hand; the
;; digests in SystemSourceTests (the IIe's), Apple2SourceTests (the II's) and Apple2gsRomSetTests (the IIgs's) check
;; that all four assemble byte-identically.

.ifndef IIBOARD
IIBOARD = 0
.endif
.ifndef ENHANCED
ENHANCED = 1
.endif
.ifndef IIGS
IIGS = 0
.endif

; Only the four builds the digest tests check: the II and II Plus's chip, the original and Enhanced IIe's, and the
; Apple IIgs's.
.assert IIBOARD = 0 || IIBOARD = 1, "IIBOARD is 1 for the II and II Plus's chip or 0 for the IIe's."
.assert ENHANCED = 0 || ENHANCED = 1, "ENHANCED is 1 for the Enhanced IIe or 0 for the original."
.assert IIGS = 0 || IIGS = 1, "IIGS is 1 for the Apple IIgs or 0 for the others."
.assert IIGS = 0 || (ENHANCED = 1 && IIBOARD = 0), "The Apple IIgs's build has ENHANCED as 1 and IIBOARD as 0."

;; The bytes in a glyph: one for each of its eight scanlines.
GLYPH_SIZE = 8

;; The glyphs in a set that <UppercaseGlyphs>, <SymbolGlyphs>, <LowercaseGlyphs> or <MouseTextGlyphs> draws.
GLYPHS_PER_SET = 32

;; The dots in a row.
DOTS_PER_ROW = 7

;; The fonts in the Apple IIgs's chip, one for each language; the others have the United States' alone.
.if IIGS
LANGUAGES = 8
.else
LANGUAGES = 1
.endif

; The languages, by the numbers that the Language register's bits 7-5 choose them with.
.enum
    UNITED_STATES     ;; The American font.
    UNITED_KINGDOM    ;; The British font.
    FRENCH            ;; The French font.
    DANISH            ;; The Danish font.
    SPANISH           ;; The Spanish font.
    ITALIAN           ;; The Italian font.
    GERMAN            ;; The German font.
    SWEDISH           ;; The Swedish font.
.endenum

;; A row's dots: bits 6-0.
DOT_BITS = $7F

;; Bit 7 of a row: set in the IIe's normal glyphs and in the II's glyphs for codes $40-$7F and $C0-$FF.
HIGH_BIT = $80

;; 1 while the glyphs being drawn are inverse ones, and 0 for normal ones, the complement. The IIe's inverse glyphs
;; store a lit dot as 1 and clear bit 7, as the Apple IIgs's normal ones do.
Inverse .set 0

;; The language of the font being drawn.
FontLanguage .set UNITED_STATES

;; <HIGH_BIT> while the II's glyphs being drawn set bit 7, as those for codes $40-$7F and $C0-$FF do; 0 otherwise.
HighBit .set 0

;; The row of the glyph being drawn, 0-7: <Glyph> starts it at 0 and each <Row> adds 1.
GlyphRow .set 0

;; The dots of the row being drawn, before bit 7 is added and before any inversion: a lit dot is 1.
Dots .set 0

;; The low four bits of the byte value whose pattern is being drawn, in the IIe's upper 2 KiB.
LowNibble .set 0

;; The high four bits of the byte value whose pattern is being drawn, in the IIe's upper 2 KiB.
HighNibble .set 0

;; Starts a glyph: checks that it lands in its place in its set of 32.
;;
;; For the II and II Plus's chip, it also stores the cell's blank top row, which moves the glyph down one row.
;; Parameters:
;;   code = the character's code, whose low five bits place it in its set
.macro Glyph code
    .assert (* / GLYPH_SIZE) .mod GLYPHS_PER_SET = (code) .mod GLYPHS_PER_SET, "A Glyph is out of order."
    .set GlyphRow, 0
    .if IIBOARD
        .byte HighBit
    .endif
.endmacro

;; One row of a glyph's dots, from the top: a lit dot is 0 and bit 7 is set in the IIe's normal glyphs and the Apple
;; IIgs's inverse ones, a lit dot is 1 and bit 7 clear in the IIe's inverse glyphs and the IIgs's normal ones, and on
;; the II's chip a lit dot is 1, with bit 7 as <HighBit> says.
;; The II's glyphs, a row lower, have no room for the eighth row, which must be blank.
;; Parameters:
;;   dots = seven characters from left to right, # for a lit dot and . for a dark one
.macro Row dots
    .assert .strlen(dots) = DOTS_PER_ROW, "A Row has seven dots."
    .set Dots, 0
    .if IIBOARD
        ; The II's chip: bit 6 is the leftmost dot.
        .repeat DOTS_PER_ROW, column
            .set Dots, Dots | ((.strat(dots, column) = '#') << (DOTS_PER_ROW - 1 - column))
        .endrepeat
    .else
        ; The IIe's chip and the Apple IIgs's: bit 0 is the leftmost dot. It is written out, not repeated, for the
        ; IIgs's 16,384 rows.
        .set Dots, (.strat(dots, 0) = '#') | ((.strat(dots, 1) = '#') << 1)
        .set Dots, Dots | ((.strat(dots, 2) = '#') << 2)
        .set Dots, Dots | ((.strat(dots, 3) = '#') << 3) | ((.strat(dots, 4) = '#') << 4)
        .set Dots, Dots | ((.strat(dots, 5) = '#') << 5) | ((.strat(dots, 6) = '#') << 6)
    .endif
    .if IIBOARD
        .if GlyphRow < GLYPH_SIZE - 1
            .byte Dots | HighBit
        .else
            .assert Dots = 0, "The II's glyphs have seven rows."
        .endif
    .elseif Inverse != IIGS
        .byte Dots
    .else
        ; The complement: a lit dot 0 and bit 7 set.
        .byte Dots ^ $FF
    .endif
    .set GlyphRow, GlyphRow + 1
.endmacro

;; The pound sign.
.macro PoundSign
    Row "...###."
    Row "..#...#"
    Row "..#...."
    Row ".###..."
    Row "..#...."
    Row "..#...."
    Row ".#.####"
    Row "......."
.endmacro

;; A small a with a grave accent.
.macro AGrave
    Row "....#.."
    Row ".....#."
    Row "..###.."
    Row ".....#."
    Row "..####."
    Row ".#...#."
    Row "..####."
    Row "......."
.endmacro

;; The section sign.
.macro SectionSign
    Row "..####."
    Row ".#....."
    Row "..###.."
    Row ".#...#."
    Row "..###.."
    Row ".....#."
    Row ".####.."
    Row "......."
.endmacro

;; The French and Italian degree sign.
.macro DegreeSign
    Row "...#..."
    Row "..#.#.."
    Row "...#..."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
.endmacro

;; A capital ae.
.macro CapitalAE
    Row "..####."
    Row ".#.#..."
    Row ".#.#..."
    Row ".#####."
    Row ".#.#..."
    Row ".#.#..."
    Row ".#.###."
    Row "......."
.endmacro

;; An inverted exclamation mark.
.macro InvertedExclamation
    Row "......."
    Row "...#..."
    Row "......."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
.endmacro

;; A capital A with a diaeresis.
.macro CapitalADiaeresis
    Row ".#...#."
    Row "...#..."
    Row "..#.#.."
    Row ".#...#."
    Row ".#####."
    Row ".#...#."
    Row ".#...#."
    Row "......."
.endmacro

;; A small c with a cedilla.
.macro CCedilla
    Row "......."
    Row "......."
    Row "..####."
    Row ".#....."
    Row ".#....."
    Row "..####."
    Row "....#.."
    Row "...#..."
.endmacro

;; A capital O with a stroke.
.macro CapitalOStroke
    Row ".....#."
    Row "..###.."
    Row ".#..##."
    Row ".#.#.#."
    Row ".#.#.#."
    Row ".##..#."
    Row "..###.."
    Row ".#....."
.endmacro

;; A capital N with a tilde.
.macro CapitalNTilde
    Row "..##.#."
    Row ".#.##.."
    Row "......."
    Row ".##..#."
    Row ".#.#.#."
    Row ".#..##."
    Row ".#...#."
    Row "......."
.endmacro

;; A capital O with a diaeresis.
.macro CapitalODiaeresis
    Row ".#...#."
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."
.endmacro

;; Denmark's capital A with a ring, drawn as a dot.
.macro CapitalARing
    Row "...#..."
    Row "......."
    Row "..###.."
    Row ".#...#."
    Row ".#####."
    Row ".#...#."
    Row ".#...#."
    Row "......."
.endmacro

;; An inverted question mark.
.macro InvertedQuestion
    Row "......."
    Row "...#..."
    Row "......."
    Row "...#..."
    Row "...#..."
    Row "..#...."
    Row ".#...#."
    Row "..###.."
.endmacro

;; A small e with an acute accent.
.macro EAcute
    Row ".....#."
    Row "....#.."
    Row "..###.."
    Row ".#...#."
    Row ".#####."
    Row ".#....."
    Row "..####."
    Row "......."
.endmacro

;; A capital U with a diaeresis.
.macro CapitalUDiaeresis
    Row ".#...#."
    Row "......."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."
.endmacro

;; Sweden's capital A with a ring, which is in the letter's top.
.macro CapitalASwedishRing
    Row "..###.."
    Row ".#...#."
    Row "..###.."
    Row ".#...#."
    Row ".#####."
    Row ".#...#."
    Row ".#...#."
    Row "......."
.endmacro

;; A small u with a grave accent.
.macro UGrave
    Row "..#...."
    Row "...#..."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#..##."
    Row "..##.#."
    Row "......."
.endmacro

;; A small ae.
.macro SmallAE
    Row "......."
    Row "......."
    Row ".##.#.."
    Row "...#.#."
    Row "..####."
    Row ".#.#..."
    Row "..####."
    Row "......."
.endmacro

;; The Spanish degree sign, larger than the French one.
.macro SpanishDegreeSign
    Row "..###.."
    Row ".#...#."
    Row "..###.."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
.endmacro

;; A small a with a diaeresis.
.macro ADiaeresis
    Row "......."
    Row ".#...#."
    Row "..###.."
    Row ".....#."
    Row "..####."
    Row ".#...#."
    Row "..####."
    Row "......."
.endmacro

;; A small o with a stroke.
.macro OStroke
    Row "......."
    Row ".....#."
    Row "..###.."
    Row ".#..##."
    Row ".#.#.#."
    Row ".##..#."
    Row "..###.."
    Row ".#....."
.endmacro

;; A small n with a tilde.
.macro NTilde
    Row "..##.#."
    Row ".#.##.."
    Row "......."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "......."
.endmacro

;; A small o with a grave accent.
.macro OGrave
    Row "...#..."
    Row "....#.."
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."
.endmacro

;; A small o with a diaeresis.
.macro ODiaeresis
    Row "......."
    Row ".#...#."
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."
.endmacro

;; A small e with a grave accent.
.macro EGrave
    Row "....#.."
    Row ".....#."
    Row "..###.."
    Row ".#...#."
    Row ".#####."
    Row ".#....."
    Row "..####."
    Row "......."
.endmacro

;; Denmark's small a with a ring, drawn as a dot.
.macro ARing
    Row "...#..."
    Row "......."
    Row "..###.."
    Row ".....#."
    Row "..####."
    Row ".#...#."
    Row "..####."
    Row "......."
.endmacro

;; A small u with a diaeresis.
.macro UDiaeresis
    Row "......."
    Row ".#...#."
    Row "......."
    Row ".#...#."
    Row ".#...#."
    Row ".#..##."
    Row "..##.#."
    Row "......."
.endmacro

;; Sweden's small a with a ring, drawn as one.
.macro ASwedishRing
    Row "...#..."
    Row "..#.#.."
    Row "..###.."
    Row ".....#."
    Row "..####."
    Row ".#...#."
    Row "..####."
    Row "......."
.endmacro

;; A diaeresis.
.macro Diaeresis
    Row ".#...#."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
.endmacro

;; A small i with a grave accent.
.macro IGrave
    Row "..#...."
    Row "...#..."
    Row "......."
    Row "..##..."
    Row "...#..."
    Row "...#..."
    Row "..###.."
    Row "......."
.endmacro

;; A German sharp s.
.macro SharpS
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".#.##.."
    Row ".#....."
.endmacro

;; @, A-Z and [ \ ] ^ _.
.macro UppercaseGlyphs
    Glyph $40    ; @ in the United States
    .if FontLanguage = FRENCH
        AGrave
    .elseif FontLanguage = SPANISH || FontLanguage = ITALIAN || FontLanguage = GERMAN
        SectionSign
    .else
        Row "..###.."
        Row ".#...#."
        Row ".#.#.#."
        Row ".#.###."
        Row ".#.##.."
        Row ".#....."
        Row "..####."
        Row "......."
    .endif

    Glyph $41    ; A
    Row "...#..."
    Row "..#.#.."
    Row ".#...#."
    Row ".#...#."
    Row ".#####."
    Row ".#...#."
    Row ".#...#."
    Row "......."

    Glyph $42    ; B
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row "......."

    Glyph $43    ; C
    Row "..###.."
    Row ".#...#."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $44    ; D
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row "......."

    Glyph $45    ; E
    Row ".#####."
    Row ".#....."
    Row ".#....."
    Row ".####.."
    Row ".#....."
    Row ".#....."
    Row ".#####."
    Row "......."

    Glyph $46    ; F
    Row ".#####."
    Row ".#....."
    Row ".#....."
    Row ".####.."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row "......."

    Glyph $47    ; G
    Row "..####."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row ".#..##."
    Row ".#...#."
    Row "..####."
    Row "......."

    Glyph $48    ; H
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#####."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "......."

    Glyph $49    ; I
    Row "..###.."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "..###.."
    Row "......."

    Glyph $4A    ; J
    Row ".....#."
    Row ".....#."
    Row ".....#."
    Row ".....#."
    Row ".....#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $4B    ; K
    Row ".#...#."
    Row ".#..#.."
    Row ".#.#..."
    Row ".##...."
    Row ".#.#..."
    Row ".#..#.."
    Row ".#...#."
    Row "......."

    Glyph $4C    ; L
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row ".#####."
    Row "......."

    Glyph $4D    ; M
    Row ".#...#."
    Row ".##.##."
    Row ".#.#.#."
    Row ".#.#.#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "......."

    Glyph $4E    ; N
    Row ".#...#."
    Row ".#...#."
    Row ".##..#."
    Row ".#.#.#."
    Row ".#..##."
    Row ".#...#."
    Row ".#...#."
    Row "......."

    Glyph $4F    ; O
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $50    ; P
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row "......."

    Glyph $51    ; Q
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#.#.#."
    Row ".#..#.."
    Row "..##.#."
    Row "......."

    Glyph $52    ; R
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row ".#.#..."
    Row ".#..#.."
    Row ".#...#."
    Row "......."

    Glyph $53    ; S
    Row "..###.."
    Row ".#...#."
    Row ".#....."
    Row "..###.."
    Row ".....#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $54    ; T
    Row ".#####."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "......."

    Glyph $55    ; U
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $56    ; V
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..#.#.."
    Row "...#..."
    Row "......."

    Glyph $57    ; W
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#.#.#."
    Row ".#.#.#."
    Row ".##.##."
    Row ".#...#."
    Row "......."

    Glyph $58    ; X
    Row ".#...#."
    Row ".#...#."
    Row "..#.#.."
    Row "...#..."
    Row "..#.#.."
    Row ".#...#."
    Row ".#...#."
    Row "......."

    Glyph $59    ; Y
    Row ".#...#."
    Row ".#...#."
    Row "..#.#.."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "......."

    Glyph $5A    ; Z
    Row ".#####."
    Row ".....#."
    Row "....#.."
    Row "...#..."
    Row "..#...."
    Row ".#....."
    Row ".#####."
    Row "......."

    Glyph $5B    ; [ in the United States
    .if FontLanguage = FRENCH || FontLanguage = ITALIAN
        DegreeSign
    .elseif FontLanguage = DANISH
        CapitalAE
    .elseif FontLanguage = SPANISH
        InvertedExclamation
    .elseif FontLanguage = GERMAN || FontLanguage = SWEDISH
        CapitalADiaeresis
    .else
        Row ".#####."
        Row ".##...."
        Row ".##...."
        Row ".##...."
        Row ".##...."
        Row ".##...."
        Row ".#####."
        Row "......."
    .endif

    Glyph $5C    ; \ in the United States
    .if FontLanguage = FRENCH || FontLanguage = ITALIAN
        CCedilla
    .elseif FontLanguage = DANISH
        CapitalOStroke
    .elseif FontLanguage = SPANISH
        CapitalNTilde
    .elseif FontLanguage = GERMAN || FontLanguage = SWEDISH
        CapitalODiaeresis
    .else
        Row "......."
        Row ".#....."
        Row "..#...."
        Row "...#..."
        Row "....#.."
        Row ".....#."
        Row "......."
        Row "......."
    .endif

    Glyph $5D    ; ] in the United States
    .if FontLanguage = FRENCH
        SectionSign
    .elseif FontLanguage = DANISH
        CapitalARing
    .elseif FontLanguage = SPANISH
        InvertedQuestion
    .elseif FontLanguage = ITALIAN
        EAcute
    .elseif FontLanguage = GERMAN
        CapitalUDiaeresis
    .elseif FontLanguage = SWEDISH
        CapitalASwedishRing
    .else
        Row ".#####."
        Row "....##."
        Row "....##."
        Row "....##."
        Row "....##."
        Row "....##."
        Row ".#####."
        Row "......."
    .endif

    Glyph $5E    ; ^
    Row "......."
    Row "......."
    Row "...#..."
    Row "..#.#.."
    Row ".#...#."
    Row "......."
    Row "......."
    Row "......."

    Glyph $5F    ; _
    .if IIBOARD
        ; The II's underscore is five dots wide, on the cell's bottom row.
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row ".#####."
        Row "......."
    .else
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "#######"
    .endif
.endmacro

;; Space, punctuation and digits.
.macro SymbolGlyphs
    Glyph $20    ; space
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."

    Glyph $21    ; !
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "......."
    Row "...#..."
    Row "......."

    Glyph $22    ; "
    Row "..#.#.."
    Row "..#.#.."
    Row "..#.#.."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."

    Glyph $23    ; # in the United States
    .if FontLanguage = UNITED_KINGDOM || FontLanguage = FRENCH || FontLanguage = SPANISH || FontLanguage = ITALIAN
        PoundSign
    .else
        Row "..#.#.."
        Row "..#.#.."
        Row ".#####."
        Row "..#.#.."
        Row ".#####."
        Row "..#.#.."
        Row "..#.#.."
        Row "......."
    .endif

    Glyph $24    ; $
    Row "...#..."
    Row "..####."
    Row ".#.#..."
    Row "..###.."
    Row "...#.#."
    Row ".####.."
    Row "...#..."
    Row "......."

    Glyph $25    ; %
    Row ".##...."
    Row ".##..#."
    Row "....#.."
    Row "...#..."
    Row "..#...."
    Row ".#..##."
    Row "....##."
    Row "......."

    Glyph $26    ; &
    Row "..#...."
    Row ".#.#..."
    Row ".#.#..."
    Row "..#...."
    Row ".#.#.#."
    Row ".#..#.."
    Row "..##.#."
    Row "......."

    Glyph $27    ; '
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."

    Glyph $28    ; (
    Row "...#..."
    Row "..#...."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row "..#...."
    Row "...#..."
    Row "......."

    Glyph $29    ; )
    Row "...#..."
    Row "....#.."
    Row ".....#."
    Row ".....#."
    Row ".....#."
    Row "....#.."
    Row "...#..."
    Row "......."

    Glyph $2A    ; *
    Row "...#..."
    Row ".#.#.#."
    Row "..###.."
    Row "...#..."
    Row "..###.."
    Row ".#.#.#."
    Row "...#..."
    Row "......."

    Glyph $2B    ; +
    Row "......."
    Row "...#..."
    Row "...#..."
    Row ".#####."
    Row "...#..."
    Row "...#..."
    Row "......."
    Row "......."

    Glyph $2C    ; ,
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "...#..."
    Row "...#..."
    Row "..#...."
    Row "......."

    Glyph $2D    ; -
    Row "......."
    Row "......."
    Row "......."
    Row ".#####."
    Row "......."
    Row "......."
    Row "......."
    Row "......."

    Glyph $2E    ; .
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "...#..."
    Row "......."

    Glyph $2F    ; /
    Row "......."
    Row ".....#."
    Row "....#.."
    Row "...#..."
    Row "..#...."
    Row ".#....."
    Row "......."
    Row "......."

    Glyph $30    ; 0
    Row "..###.."
    Row ".#...#."
    Row ".#..##."
    Row ".#.#.#."
    Row ".##..#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $31    ; 1
    Row "...#..."
    Row "..##..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "..###.."
    Row "......."

    Glyph $32    ; 2
    Row "..###.."
    Row ".#...#."
    Row ".....#."
    Row "...##.."
    Row "..#...."
    Row ".#....."
    Row ".#####."
    Row "......."

    Glyph $33    ; 3
    Row ".#####."
    Row ".....#."
    Row "....#.."
    Row "...##.."
    Row ".....#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $34    ; 4
    Row "....#.."
    Row "...##.."
    Row "..#.#.."
    Row ".#..#.."
    Row ".#####."
    Row "....#.."
    Row "....#.."
    Row "......."

    Glyph $35    ; 5
    Row ".#####."
    Row ".#....."
    Row ".####.."
    Row ".....#."
    Row ".....#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $36    ; 6
    Row "...###."
    Row "..#...."
    Row ".#....."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $37    ; 7
    Row ".#####."
    Row ".....#."
    Row "....#.."
    Row "...#..."
    Row "..#...."
    Row "..#...."
    Row "..#...."
    Row "......."

    Glyph $38    ; 8
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $39    ; 9
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row "..####."
    Row ".....#."
    Row "....#.."
    Row ".###..."
    Row "......."

    Glyph $3A    ; :
    Row "......."
    Row "......."
    Row "...#..."
    Row "......."
    Row "...#..."
    Row "......."
    Row "......."
    Row "......."

    Glyph $3B    ; ;
    Row "......."
    Row "......."
    Row "...#..."
    Row "......."
    Row "...#..."
    Row "...#..."
    Row "..#...."
    Row "......."

    Glyph $3C    ; <
    Row "....#.."
    Row "...#..."
    Row "..#...."
    Row ".#....."
    Row "..#...."
    Row "...#..."
    Row "....#.."
    Row "......."

    Glyph $3D    ; =
    Row "......."
    Row "......."
    Row ".#####."
    Row "......."
    Row ".#####."
    Row "......."
    Row "......."
    Row "......."

    Glyph $3E    ; >
    Row "..#...."
    Row "...#..."
    Row "....#.."
    Row ".....#."
    Row "....#.."
    Row "...#..."
    Row "..#...."
    Row "......."

    Glyph $3F    ; ?
    Row "..###.."
    Row ".#...#."
    Row "....#.."
    Row "...#..."
    Row "...#..."
    Row "......."
    Row "...#..."
    Row "......."
.endmacro

;; ` a-z { | } ~ and DEL.
.macro LowercaseGlyphs
    Glyph $60    ; ` in the United States
    .if FontLanguage = ITALIAN
        UGrave
    .else
        Row "..#...."
        Row "...#..."
        Row "....#.."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
    .endif

    Glyph $61    ; a
    Row "......."
    Row "......."
    Row "..###.."
    Row ".....#."
    Row "..####."
    Row ".#...#."
    Row "..####."
    Row "......."

    Glyph $62    ; b
    Row ".#....."
    Row ".#....."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row "......."

    Glyph $63    ; c
    Row "......."
    Row "......."
    Row "..####."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row "..####."
    Row "......."

    Glyph $64    ; d
    Row ".....#."
    Row ".....#."
    Row "..####."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..####."
    Row "......."

    Glyph $65    ; e
    Row "......."
    Row "......."
    Row "..###.."
    Row ".#...#."
    Row ".#####."
    Row ".#....."
    Row "..####."
    Row "......."

    Glyph $66    ; f
    Row "...##.."
    Row "..#..#."
    Row "..#...."
    Row ".####.."
    Row "..#...."
    Row "..#...."
    Row "..#...."
    Row "......."

    Glyph $67    ; g
    Row "......."
    Row "......."
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row "..####."
    Row ".....#."
    Row "..###.."

    Glyph $68    ; h
    Row ".#....."
    Row ".#....."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "......."

    Glyph $69    ; i
    Row "...#..."
    Row "......."
    Row "..##..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "..###.."
    Row "......."

    Glyph $6A    ; j
    Row "....#.."
    Row "......."
    Row "...##.."
    Row "....#.."
    Row "....#.."
    Row "....#.."
    Row ".#..#.."
    Row "..##..."

    Glyph $6B    ; k
    Row ".#....."
    Row ".#....."
    Row ".#...#."
    Row ".#..#.."
    Row ".###..."
    Row ".#..#.."
    Row ".#...#."
    Row "......."

    Glyph $6C    ; l
    Row "..##..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "..###.."
    Row "......."

    Glyph $6D    ; m
    Row "......."
    Row "......."
    Row ".##.##."
    Row ".#.#.#."
    Row ".#.#.#."
    Row ".#.#.#."
    Row ".#...#."
    Row "......."

    Glyph $6E    ; n
    Row "......."
    Row "......."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "......."

    Glyph $6F    ; o
    Row "......."
    Row "......."
    Row "..###.."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..###.."
    Row "......."

    Glyph $70    ; p
    Row "......."
    Row "......."
    Row ".####.."
    Row ".#...#."
    Row ".#...#."
    Row ".####.."
    Row ".#....."
    Row ".#....."

    Glyph $71    ; q
    Row "......."
    Row "......."
    Row "..####."
    Row ".#...#."
    Row ".#...#."
    Row "..####."
    Row ".....#."
    Row ".....#."

    Glyph $72    ; r
    Row "......."
    Row "......."
    Row ".#.###."
    Row ".##...."
    Row ".#....."
    Row ".#....."
    Row ".#....."
    Row "......."

    Glyph $73    ; s
    Row "......."
    Row "......."
    Row "..####."
    Row ".#....."
    Row "..###.."
    Row ".....#."
    Row ".####.."
    Row "......."

    Glyph $74    ; t
    Row "..#...."
    Row "..#...."
    Row ".####.."
    Row "..#...."
    Row "..#...."
    Row "..#..#."
    Row "...##.."
    Row "......."

    Glyph $75    ; u
    Row "......."
    Row "......."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row ".#..##."
    Row "..##.#."
    Row "......."

    Glyph $76    ; v
    Row "......."
    Row "......."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..#.#.."
    Row "...#..."
    Row "......."

    Glyph $77    ; w
    Row "......."
    Row "......."
    Row ".#...#."
    Row ".#...#."
    Row ".#.#.#."
    Row ".#.#.#."
    Row ".##.##."
    Row "......."

    Glyph $78    ; x
    Row "......."
    Row "......."
    Row ".#...#."
    Row "..#.#.."
    Row "...#..."
    Row "..#.#.."
    Row ".#...#."
    Row "......."

    Glyph $79    ; y
    Row "......."
    Row "......."
    Row ".#...#."
    Row ".#...#."
    Row ".#...#."
    Row "..####."
    Row ".....#."
    Row "..###.."

    Glyph $7A    ; z
    Row "......."
    Row "......."
    Row ".#####."
    Row "....#.."
    Row "...#..."
    Row "..#...."
    Row ".#####."
    Row "......."

    Glyph $7B    ; { in the United States
    .if FontLanguage = FRENCH
        EAcute
    .elseif FontLanguage = DANISH
        SmallAE
    .elseif FontLanguage = SPANISH
        SpanishDegreeSign
    .elseif FontLanguage = ITALIAN
        AGrave
    .elseif FontLanguage = GERMAN || FontLanguage = SWEDISH
        ADiaeresis
    .else
        Row "...###."
        Row "..##..."
        Row "..##..."
        Row ".##...."
        Row "..##..."
        Row "..##..."
        Row "...###."
        Row "......."
    .endif

    Glyph $7C    ; | in the United States
    .if FontLanguage = FRENCH
        UGrave
    .elseif FontLanguage = DANISH
        OStroke
    .elseif FontLanguage = SPANISH
        NTilde
    .elseif FontLanguage = ITALIAN
        OGrave
    .elseif FontLanguage = GERMAN || FontLanguage = SWEDISH
        ODiaeresis
    .else
        Row "...#..."
        Row "...#..."
        Row "...#..."
        Row "...#..."
        Row "...#..."
        Row "...#..."
        Row "...#..."
        Row "...#..."
    .endif

    Glyph $7D    ; } in the United States
    .if FontLanguage = FRENCH || FontLanguage = ITALIAN
        EGrave
    .elseif FontLanguage = DANISH
        ARing
    .elseif FontLanguage = SPANISH
        CCedilla
    .elseif FontLanguage = GERMAN
        UDiaeresis
    .elseif FontLanguage = SWEDISH
        ASwedishRing
    .else
        Row ".###..."
        Row "...##.."
        Row "...##.."
        Row "....##."
        Row "...##.."
        Row "...##.."
        Row ".###..."
        Row "......."
    .endif

    Glyph $7E    ; ~ in the United States
    .if FontLanguage = FRENCH
        Diaeresis
    .elseif FontLanguage = ITALIAN
        IGrave
    .elseif FontLanguage = GERMAN
        SharpS
    .else
        Row "..##.#."
        Row ".#.##.."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
        Row "......."
    .endif

    Glyph $7F    ; DEL
    Row "......."
    Row ".#.#.#."
    Row "..#.#.."
    Row ".#.#.#."
    Row "..#.#.."
    Row ".#.#.#."
    Row "......."
    Row "......."
.endmacro

;; The Enhanced IIe's 32 MouseText glyphs, for codes $40-$5F, which the layout draws normal: Apple's symbols for
;; menus, windows and the mouse. Each comment gives the symbol's usual name.
.macro MouseTextGlyphs
    Glyph $40    ; closed apple
    Row "....#.."
    Row "...#..."
    Row ".##.##."
    Row "#######"
    Row "######."
    Row "######."
    Row ".######"
    Row ".##.##."

    Glyph $41    ; open apple
    Row "....#.."
    Row "...#..."
    Row ".##.##."
    Row "#.....#"
    Row "#....#."
    Row "#....#."
    Row ".#.#..#"
    Row ".##.##."

    Glyph $42    ; mouse pointer
    Row "......."
    Row "......."
    Row ".#....."
    Row ".##...."
    Row ".###..."
    Row ".####.."
    Row ".##.##."
    Row ".#....#"

    Glyph $43    ; hourglass
    Row "#######"
    Row ".#...#."
    Row "..#.#.."
    Row "...#..."
    Row "...#..."
    Row "..#.#.."
    Row ".#.#.#."
    Row "#######"

    Glyph $44    ; checkmark
    Row "......."
    Row "......#"
    Row ".....#."
    Row "#...#.."
    Row ".#.#..."
    Row "..#...."
    Row "..#...."
    Row "......."

    Glyph $45    ; inverse checkmark
    Row "#######"
    Row "######."
    Row "#####.#"
    Row "..##.##"
    Row "#.#.###"
    Row "##.####"
    Row "##.####"
    Row "#######"

    Glyph $46    ; running man; on the Apple IIgs, inverse return arrow
    .if IIGS
        Row "######."
        Row "######."
        Row "######."
        Row "##.###."
        Row "#..###."
        Row "......."
        Row "#..####"
        Row "##.####"
    .else
        Row "....###"
        Row ".....##"
        Row ".######"
        Row "#...##."
        Row "#..####"
        Row "....##."
        Row "######."
        Row ".#....."
    .endif

    Glyph $47    ; running man, second half; on the Apple IIgs, title bar
    .if IIGS
        Row "#######"
        Row "......."
        Row "#######"
        Row "......."
        Row "#######"
        Row "......."
        Row "......."
        Row "#######"
    .else
        Row "......."
        Row "...##.."
        Row "###...."
        Row "......."
        Row "###...."
        Row "..##..."
        Row "...#..."
        Row "....###"
    .endif

    Glyph $48    ; left arrow
    Row "...#..."
    Row "..#...."
    Row ".#....."
    Row "#######"
    Row ".#....."
    Row "..#...."
    Row "...#..."
    Row "......."

    Glyph $49    ; ellipsis
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row ".#.#.#."

    Glyph $4A    ; down arrow
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "#..#..#"
    Row ".#.#.#."
    Row "..###.."
    Row "...#..."

    Glyph $4B    ; up arrow
    Row "...#..."
    Row "..###.."
    Row ".#.#.#."
    Row "#..#..#"
    Row "...#..."
    Row "...#..."
    Row "...#..."
    Row "...#..."

    Glyph $4C    ; top bar
    Row "#######"
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."

    Glyph $4D    ; return arrow
    Row "......#"
    Row "......#"
    Row "......#"
    Row "..#...#"
    Row ".##...#"
    Row "#######"
    Row ".##...."
    Row "..#...."

    Glyph $4E    ; solid block
    Row "######."
    Row "######."
    Row "######."
    Row "######."
    Row "######."
    Row "######."
    Row "######."
    Row "######."

    Glyph $4F    ; scroll left
    Row "##..#.."
    Row "...##.."
    Row "..###.."
    Row ".######"
    Row "..###.."
    Row "...##.."
    Row "....#.."
    Row "####.##"

    Glyph $50    ; scroll right
    Row "..#..##"
    Row "..##..."
    Row "..###.."
    Row "######."
    Row "..###.."
    Row "..##..."
    Row "..#...."
    Row "##.####"

    Glyph $51    ; scroll down
    Row "......#"
    Row "...#..#"
    Row "...#..."
    Row "#######"
    Row ".#####."
    Row "..###.."
    Row "...#..#"
    Row "......#"

    Glyph $52    ; scroll up
    Row "......#"
    Row "...#..#"
    Row "..###.."
    Row ".#####."
    Row "#######"
    Row "...#..."
    Row "...#..#"
    Row "......#"

    Glyph $53    ; middle bar
    Row "......."
    Row "......."
    Row "......."
    Row "#######"
    Row "......."
    Row "......."
    Row "......."
    Row "......."

    Glyph $54    ; lower-left corner
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#######"

    Glyph $55    ; right arrow
    Row "...#..."
    Row "....#.."
    Row ".....#."
    Row "#######"
    Row ".....#."
    Row "....#.."
    Row "...#..."
    Row "......."

    Glyph $56    ; checkerboard
    Row ".#.#.#."
    Row "#.#.#.#"
    Row ".#.#.#."
    Row "#.#.#.#"
    Row ".#.#.#."
    Row "#.#.#.#"
    Row ".#.#.#."
    Row "#.#.#.#"

    Glyph $57    ; checkerboard, shifted
    Row "#.#.#.#"
    Row ".#.#.#."
    Row "#.#.#.#"
    Row ".#.#.#."
    Row "#.#.#.#"
    Row ".#.#.#."
    Row "#.#.#.#"
    Row ".#.#.#."

    Glyph $58    ; folder, left half
    Row "......."
    Row ".#####."
    Row "#.....#"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#######"
    Row "......."

    Glyph $59    ; folder, right half
    Row "......."
    Row "......."
    Row "######."
    Row "......#"
    Row "......#"
    Row "......#"
    Row "#######"
    Row "......."

    Glyph $5A    ; right bar
    Row "......#"
    Row "......#"
    Row "......#"
    Row "......#"
    Row "......#"
    Row "......#"
    Row "......#"
    Row "......#"

    Glyph $5B    ; diamond
    Row "...#..."
    Row "..###.."
    Row ".#####."
    Row "#######"
    Row ".#####."
    Row "..###.."
    Row "...#..."
    Row "......."

    Glyph $5C    ; top and bottom bars
    Row "#######"
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "......."
    Row "#######"

    Glyph $5D    ; crossing
    Row "..#.#.."
    Row "..#.#.."
    Row "###.###"
    Row "......."
    Row "###.###"
    Row "..#.#.."
    Row "..#.#.."
    Row "......."

    Glyph $5E    ; box
    Row "#######"
    Row "......#"
    Row "......#"
    Row "..##..#"
    Row "..##..#"
    Row "......#"
    Row "......#"
    Row "#######"

    Glyph $5F    ; left bar
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
    Row "#......"
.endmacro

.org $0000

.if IIBOARD
; The II and II Plus: the 64 glyphs four times, bit 7 set in the second and fourth.
.repeat 2
    .set HighBit, 0
    UppercaseGlyphs
    SymbolGlyphs
    .set HighBit, HIGH_BIT
    UppercaseGlyphs
    SymbolGlyphs
.endrepeat
.else
; The IIe's font, or the Apple IIgs's eight.
.repeat LANGUAGES, number
    .set FontLanguage, number

    ; $00-$3F: inverse.
    .set Inverse, 1
    UppercaseGlyphs
    SymbolGlyphs

    .if ENHANCED
    ; $40-$5F: MouseText.
    .set Inverse, 0
    MouseTextGlyphs
    .else
    ; $40-$5F: inverse uppercase again.
    UppercaseGlyphs
    .endif

    ; $60-$7F: inverse lowercase.
    .set Inverse, 1
    LowercaseGlyphs

    ; $80-$FF: normal.
    .set Inverse, 0
    UppercaseGlyphs
    SymbolGlyphs
    UppercaseGlyphs
    LowercaseGlyphs
.endrepeat

.if IIGS = 0
; $800-$FFF: a pattern for each byte value. Multiplying a nibble by $11 repeats its four bits across the row's eight;
; in rows 3 and 7 the nibble is rotated by two first, which rotates that row's pattern two dots. Each row is inverted,
; as a normal glyph's is, so a 1 bit in the value is a lit dot.
.repeat 256, value
    .set LowNibble, value & $0F
    .set HighNibble, value >> 4
    .byte HIGH_BIT | (~value & DOT_BITS), HIGH_BIT | (~value & DOT_BITS)
    .byte ~(LowNibble * $11) & $FF, ~((((LowNibble << 2) | (LowNibble >> 2)) & $0F) * $11) & $FF
    .byte HIGH_BIT | (~value & DOT_BITS), HIGH_BIT | (~value & DOT_BITS)
    .byte ~(HighNibble * $11) & $FF, ~((((HighNibble << 2) | (HighNibble >> 2)) & $0F) * $11) & $FF
.endrepeat
.endif
.endif
