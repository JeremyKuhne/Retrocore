; retrocore: style=strict
;; TOS: THE VDI'S DATA
;;
;; The tables of the VDI: patterns, markers, what the VDI tells of the screen, colors, the sine, and the addresses of
;; its routines.

;; The most points in a call, a word: 512, or 128 in TOS 1.00. It is copied to <DeviceMostPoints>.
MostPoints:
    .if TOS_VERSION < $102
    .dbyt 128
    .else
    .dbyt 512
    .endif

;; The patterns of the six line styles, the first of them solid, and a seventh that nothing uses. Words, the first dot
;; in bit 15.
LineStyles:
    .dbyt %1111111111111111
    .dbyt %1111111111110000
    .dbyt %1100000011000000
    .dbyt %1111111100011000
    .dbyt %1111111100000000
    .dbyt %1111000110010001
    .dbyt %0000000000001111

;; What a workstation has as its own fill pattern until the program sets one: 16 words.
OwnPatternAtFirst:
    .dbyt %0000000000000000
    .dbyt %0000010110100000
    .dbyt %0000010110100000
    .dbyt %0000010110100000
    .dbyt %0000010110100000
    .dbyt %0000110110110000
    .dbyt %0000110110110000
    .dbyt %0001110110111000
    .dbyt %0011100110011100
    .dbyt %0111100110011110
    .dbyt %0111000110001110
    .dbyt %0111000110001110
    .dbyt %0110000110000110
    .dbyt %0100000110000010
    .dbyt %0000000000000000
    .dbyt %0000000000000000

;; The number of lines less 1 of each of the <LaterPatterns>, a word.
LaterPatternsMask:
    .dbyt 7

;; The fill patterns behind the first eight, of 8 words each: <Workstation::FILL_INDEX> from 8 on.
LaterPatterns:
    .dbyt %1111111111111111
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1111111111111111
    .dbyt %0000100000001000
    .dbyt %0000100000001000
    .dbyt %0000100000001000

    .dbyt %0010000000100000
    .dbyt %0100000001000000
    .dbyt %1000000010000000
    .dbyt %0100000101000001
    .dbyt %0010001000100010
    .dbyt %0001010000010100
    .dbyt %0000100000001000
    .dbyt %0001000000010000

    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0001000000010000
    .dbyt %0010100000101000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000100000001
    .dbyt %1000001010000010

    .dbyt %0000001000000010
    .dbyt %0000001000000010
    .dbyt %1010101010101010
    .dbyt %0101000001010000
    .dbyt %0010000000100000
    .dbyt %0010000000100000
    .dbyt %1010101010101010
    .dbyt %0000010100000101

    .dbyt %0100000001000000
    .dbyt %1000000010000000
    .dbyt %0000000000000000
    .dbyt %0000100000001000
    .dbyt %0000010000000100
    .dbyt %0000001000000010
    .dbyt %0000000000000000
    .dbyt %0010000000100000

    .dbyt %0110011000000110
    .dbyt %1100011011000110
    .dbyt %1101100011011000
    .dbyt %0001100000011000
    .dbyt %1000000110000001
    .dbyt %1000110110110001
    .dbyt %0000110000110011
    .dbyt %0110000000000000

    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000010000000000
    .dbyt %0000000000000000
    .dbyt %0000000000010000
    .dbyt %0000000000000000
    .dbyt %1000000000000000
    .dbyt %0000000000000000

    .dbyt %1111100011111000
    .dbyt %0110110001101100
    .dbyt %1100011011000110
    .dbyt %1000111110001111
    .dbyt %0001111100011111
    .dbyt %0011011000110110
    .dbyt %0110001101100011
    .dbyt %1111000111110001

    .dbyt %1010101010101010
    .dbyt %0000000000000000
    .dbyt %1000100010001000
    .dbyt %0001010000010100
    .dbyt %0010001000100010
    .dbyt %0100000101000001
    .dbyt %1000100010001000
    .dbyt %0000000000000000

    .dbyt %0000100000001000
    .dbyt %0000000000000000
    .dbyt %1010101010101010
    .dbyt %0000000000000000
    .dbyt %0000100000001000
    .dbyt %0000000000000000
    .dbyt %1000100010001000
    .dbyt %0000000000000000

    .dbyt %0111011101110111
    .dbyt %1001100010011000
    .dbyt %1111100011111000
    .dbyt %1111100011111000
    .dbyt %0111011101110111
    .dbyt %1000100110001001
    .dbyt %1000111110001111
    .dbyt %1000111110001111

    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %0100000101000001
    .dbyt %0011111000111110
    .dbyt %0000100000001000
    .dbyt %0000100000001000
    .dbyt %0001010000010100
    .dbyt %1110001111100011

    .dbyt %1000000110000001
    .dbyt %0100001001000010
    .dbyt %0010010000100100
    .dbyt %0001100000011000
    .dbyt %0000011000000110
    .dbyt %0000000100000001
    .dbyt %1000000010000000
    .dbyt %1000000010000000

    .dbyt %1111000011110000
    .dbyt %1111000011110000
    .dbyt %1111000011110000
    .dbyt %1111000011110000
    .dbyt %0000111100001111
    .dbyt %0000111100001111
    .dbyt %0000111100001111
    .dbyt %0000111100001111

    .dbyt %0000100000001000
    .dbyt %0001110000011100
    .dbyt %0011111000111110
    .dbyt %0111111101111111
    .dbyt %1111111111111111
    .dbyt %0111111101111111
    .dbyt %0011111000111110
    .dbyt %0001110000011100

    .dbyt %0001000100010001
    .dbyt %0010001000100010
    .dbyt %0100010001000100
    .dbyt %1111111111111111
    .dbyt %1000100010001000
    .dbyt %0100010001000100
    .dbyt %0010001000100010
    .dbyt %1111111111111111

;; The number of lines less 1 of each of the <FirstPatterns>, a word.
FirstPatternsMask:
    .dbyt 3

;; The eight shades that come first among the fill patterns, of 4 words each.
FirstPatterns:
    .dbyt %0000000000000000
    .dbyt %0100010001000100
    .dbyt %0000000000000000
    .dbyt %0001000100010001

    .dbyt %0000000000000000
    .dbyt %0101010101010101
    .dbyt %0000000000000000
    .dbyt %0101010101010101

    .dbyt %1000100010001000
    .dbyt %0101010101010101
    .dbyt %0010001000100010
    .dbyt %0101010101010101

    .dbyt %1010101010101010
    .dbyt %0101010101010101
    .dbyt %1010101010101010
    .dbyt %0101010101010101

    .dbyt %1010101010101010
    .dbyt %1101110111011101
    .dbyt %1010101010101010
    .dbyt %0111011101110111

    .dbyt %1010101010101010
    .dbyt %1111111111111111
    .dbyt %1010101010101010
    .dbyt %1111111111111111

    .dbyt %1110111011101110
    .dbyt %1111111111111111
    .dbyt %1011101110111011
    .dbyt %1111111111111111

    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111

;; The number of lines less 1 of each of the <FirstHatches>, a word.
FirstHatchesMask:
    .dbyt 7

;; The first six hatches, of 8 words each.
FirstHatches:
    .dbyt %0000000100000001
    .dbyt %0000001000000010
    .dbyt %0000010000000100
    .dbyt %0000100000001000
    .dbyt %0001000000010000
    .dbyt %0010000000100000
    .dbyt %0100000001000000
    .dbyt %1000000010000000

    .dbyt %0110000001100000
    .dbyt %1100000011000000
    .dbyt %1000000110000001
    .dbyt %0000001100000011
    .dbyt %0000011000000110
    .dbyt %0000110000001100
    .dbyt %0001100000011000
    .dbyt %0011000000110000

    .dbyt %0100001001000010
    .dbyt %1000000110000001
    .dbyt %1000000110000001
    .dbyt %0100001001000010
    .dbyt %0010010000100100
    .dbyt %0001100000011000
    .dbyt %0001100000011000
    .dbyt %0010010000100100

    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000

    .dbyt %1111111111111111
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000

    .dbyt %1111111111111111
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000

;; The number of lines less 1 of each of the <LaterHatches>, a word.
LaterHatchesMask:
    .dbyt 15

;; The other six hatches, of 16 words each.
LaterHatches:
    .dbyt %0000000000000001
    .dbyt %0000000000000010
    .dbyt %0000000000000100
    .dbyt %0000000000001000
    .dbyt %0000000000010000
    .dbyt %0000000000100000
    .dbyt %0000000001000000
    .dbyt %0000000010000000
    .dbyt %0000000100000000
    .dbyt %0000001000000000
    .dbyt %0000010000000000
    .dbyt %0000100000000000
    .dbyt %0001000000000000
    .dbyt %0010000000000000
    .dbyt %0100000000000000
    .dbyt %1000000000000000

    .dbyt %1000000000000011
    .dbyt %0000000000000111
    .dbyt %0000000000001110
    .dbyt %0000000000011100
    .dbyt %0000000000111000
    .dbyt %0000000001110000
    .dbyt %0000000011100000
    .dbyt %0000000111000000
    .dbyt %0000001110000000
    .dbyt %0000011100000000
    .dbyt %0000111000000000
    .dbyt %0001110000000000
    .dbyt %0011100000000000
    .dbyt %0111000000000000
    .dbyt %1110000000000000
    .dbyt %1100000000000001

    .dbyt %1000000000000001
    .dbyt %0100000000000010
    .dbyt %0010000000000100
    .dbyt %0001000000001000
    .dbyt %0000100000010000
    .dbyt %0000010000100000
    .dbyt %0000001001000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000001001000000
    .dbyt %0000010000100000
    .dbyt %0000100000010000
    .dbyt %0001000000001000
    .dbyt %0010000000000100
    .dbyt %0100000000000010
    .dbyt %1000000000000001

    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000
    .dbyt %1000000000000000

    .dbyt %1111111111111111
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000

    .dbyt %1111111111111111
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1111111111111111
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000
    .dbyt %1000000010000000

;; The pattern of a hollow shape, a word of 0.
HollowPattern:
    .dbyt 0

;; The pattern of a solid one, a word of ones.
SolidPattern:
    .dbyt %1111111111111111

;; For 1 to 4 planes, the bits of a color's number. Words.
PlaneMasks:
    .dbyt $0001, $0003, $0007, $000F

;; What <DeviceTable> starts out with: 45 words, for the low resolution.
DeviceTableAtFirst:
    .dbyt 319, 199 ; the last column and the last line
    .dbyt 0 ; 0: pictures can be scaled to an exact size
    .dbyt 338, 372 ; the width and the height of a pixel, in thousandths of a millimeter
    .dbyt 1 ; the sizes of text
    .dbyt 7 ; the styles of lines
    .dbyt 0 ; the widths of lines, 0 for any
    .dbyt 6 ; the kinds of markers
    .dbyt 8 ; the sizes of markers
    .dbyt 1 ; the typefaces
    .dbyt 24 ; the patterns
    .dbyt 12 ; the hatches
    .dbyt 16 ; the colors
    .dbyt 10 ; the shapes of <ShapeParts>
    .dbyt 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 ; their numbers
    .dbyt 3, 0, 3, 3, 3, 0, 3, 0, 3, 2 ; their settings: 0 lines', 1 markers', 2 text's, 3 filled shapes', 4 none
    .dbyt 1 ; there are colors
    .dbyt 1 ; text can be turned
    .dbyt 1 ; shapes can be filled
    .dbyt 0 ; an array of colors can't be drawn
    .if TOS_VERSION >= $206
    ; The colors to choose from: the start sets them in high resolution, else the first <SetPaletteColor> or <AskColor>.
    .dbyt 0
    .elseif TOS_VERSION >= $106
    .dbyt 4096 ; the colors to choose from
    .else
    .dbyt 512 ; the colors to choose from
    .endif
    .dbyt 2 ; the ways to place the pointer
    .dbyt 1 ; the ways to enter a number
    .dbyt 1 ; the ways to choose
    .dbyt 1 ; the ways to enter text
    .dbyt 2 ; the kind of workstation: for input and output

;; What <DeviceSizes> starts out with: 12 words.
DeviceSizesAtFirst:
    .dbyt 0, 7, 0, 7 ; the smallest and the largest characters: widths and heights
    .dbyt 1, 0, 40, 0 ; the thinnest and the thickest lines, a 0 after each
    .dbyt 15, 11, 120, 88 ; the smallest and the largest markers: widths and heights

;; What <DeviceDetails> starts out with: 45 words.
DeviceDetailsAtFirst:
    .dbyt 4 ; the kind of screen: one memory for text and graphics
    .if TOS_VERSION >= $206
    .dbyt 0 ; <DeviceBackgrounds>, set in the same way
    .elseif TOS_VERSION >= $106
    .dbyt 4096 ; <DeviceBackgrounds>
    .else
    .dbyt 512 ; <DeviceBackgrounds>
    .endif
    .dbyt 31 ; <DeviceEffects>
    .dbyt 0 ; pictures can't be scaled
    .dbyt 4 ; <DevicePlanes>
    .dbyt 1 ; <DeviceHasPalette>
    .dbyt 1000 ; how many operations it does in a second
    .dbyt 1 ; areas can be filled up to a color
    .dbyt 1 ; how text can be turned: by right angles
    .dbyt 4 ; the modes of writing
    .dbyt 2 ; the modes of input
    .dbyt 1 ; text can be aligned
    .dbyt 0, 0 ; no inking, and no rubber bands
    .dbyt 0 ; <DeviceMostPoints>, which a start sets
    .dbyt -1 & $FFFF ; the most words of a call, -1 for any number
    .dbyt 2 ; the mouse's buttons
    .dbyt 0, 0 ; no styles and no modes of writing for wide lines
    .dbyt 0 ; <DeviceClips>
    .dbyt 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0

;; A point: a line from a place to itself. First the number of lines, and for each line the number of its points and
;; their distances from the marker's place, across and down.
PointMarker:
    .dbyt 1 ; lines
    .dbyt 2, 0, 0, 0, 0

;; A plus sign.
PlusMarker:
    .dbyt 2 ; lines
    .dbyt 2, 0, -3 & $FFFF, 0, 3
    .dbyt 2, -4 & $FFFF, 0, 4, 0

;; A star.
StarMarker:
    .dbyt 3 ; lines
    .dbyt 2, 0, -3 & $FFFF, 0, 3
    .dbyt 2, 3, 2, -3 & $FFFF, -2 & $FFFF
    .dbyt 2, 3, -2 & $FFFF, -3 & $FFFF, 2

;; A square.
SquareMarker:
    .dbyt 1 ; lines
    .dbyt 5, -4 & $FFFF, -3 & $FFFF, 4, -3 & $FFFF, 4, 3, -4 & $FFFF, 3, -4 & $FFFF, -3 & $FFFF

;; A diagonal cross.
CrossMarker:
    .dbyt 2 ; lines
    .dbyt 2, -4 & $FFFF, -3 & $FFFF, 4, 3
    .dbyt 2, -4 & $FFFF, 3, 4, -3 & $FFFF

;; A diamond.
DiamondMarker:
    .dbyt 1 ; lines
    .dbyt 5, -4 & $FFFF, 0, 0, -3 & $FFFF, 4, 0, 0, 3, -4 & $FFFF, 0

;; For each color of a program, its number on the screen, whose bits are the planes'. Words.
ColorNumbers:
    .dbyt 0, 15, 1, 2, 4, 6, 3, 5, 7, 8, 9, 10, 12, 14, 11, 13

;; The way back: for each number on the screen, the program's color. Words.
ProgramColors:
    .dbyt 0, 2, 3, 6, 4, 7, 5, 8, 9, 10, 11, 14, 12, 15, 13, 1

;; The routines of the VDI's functions from 1 on: longs.
LowVdiCalls:
    Long OpenScreen ; 1
    Long CloseScreen ; 2
    Long ClearPicture ; 3
    Long AskShiftKeys::DoNothing ; 4
    Long Escape ; 5
    Long DrawLines ; 6
    Long DrawMarkers ; 7
    Long DrawTextCall ; 8
    Long FillPolygonCall ; 9
    Long AskShiftKeys::DoNothing ; 10
    Long DrawShape ; 11
    Long SetTextHeight ; 12
    Long SetTextAngle ; 13
    Long SetPaletteColor ; 14
    Long SetLineStyle ; 15
    Long SetLineWidth ; 16
    Long SetLineColor ; 17
    Long SetMarkerKind ; 18
    Long SetMarkerHeight ; 19
    Long SetMarkerColor ; 20
    Long SetTypeface ; 21
    Long SetTextColor ; 22
    Long SetFillKind ; 23
    Long SetFillPattern ; 24
    Long SetFillColor ; 25
    Long AskColor ; 26
    Long AskShiftKeys::DoNothing ; 27
    Long GetLocator ; 28
    Long GetValuator ; 29
    Long GetChoice ; 30
    Long GetText ; 31
    Long SetWriteMode ; 32
    Long SetInputMode ; 33
    Long AskShiftKeys::DoNothing ; 34
    Long GetLineSettings ; 35
    Long GetMarkerSettings ; 36
    Long GetFillSettings ; 37
    Long GetTextSettings ; 38
    Long SetTextAlignment ; 39

;; The routines of the functions from 100 on: longs.
HighVdiCalls:
    Long OpenWorkstation ; 100
    Long CloseWorkstation ; 101
    Long GetDetails ; 102
    Long FillContourCall ; 103
    Long SetFillOutline ; 104
    Long AskPixel ; 105
    Long SetTextEffects ; 106
    Long SetTextPoints ; 107
    Long SetLineEnds ; 108
    Long CopyForm ; 109
    Long TransformForm ; 110
    Long SetPointerForm ; 111
    Long SetOwnPattern ; 112
    Long SetOwnLineStyle ; 113
    Long FillRectangle ; 114
    Long GetInputMode ; 115
    Long GetTextExtent ; 116
    Long GetCharacterWidth ; 117
    Long ExchangeTimerRoutine ; 118
    Long LoadFonts ; 119
    Long UnloadFonts ; 120
    Long CopyFormInColors ; 121
    Long ShowPointerCall ; 122
    Long HidePointerCall ; 123
    Long SampleMouse ; 124
    Long ExchangeButtonRoutine ; 125
    Long ExchangeMotionRoutine ; 126
    Long ExchangePointerRoutine ; 127
    Long GetShiftKeysCall ; 128
    Long SetClip ; 129
    Long GetTypefaceName ; 130
    Long GetFontDistances ; 131

;; The sine of each degree from 0 to 90 and one more, 32,767 standing for 1: words.
SineTable:
    .dbyt 0, 572, 1144, 1716, 2286, 2856, 3425, 3993, 4560, 5126
    .dbyt 5690, 6252, 6813, 7371, 7927, 8481, 9032, 9580, 10126, 10668
    .dbyt 11207, 11743, 12275, 12803, 13328, 13848, 14364, 14876, 15383, 15886
    .dbyt 16383, 16876, 17364, 17846, 18323, 18794, 19260, 19720, 20173, 20621
    .dbyt 21062, 21497, 21925, 22347, 22762, 23170, 23571, 23964, 24351, 24730
    .dbyt 25101, 25465, 25821, 26169, 26509, 26841, 27165, 27481, 27788, 28087
    .dbyt 28377, 28659, 28932, 29196, 29451, 29697, 29934, 30162, 30381, 30591
    .dbyt 30791, 30982, 31163, 31335, 31498, 31650, 31794, 31927, 32051, 32165
    .dbyt 32269, 32364, 32448, 32523, 32587, 32642, 32687, 32722, 32747, 32762
    .dbyt 32767, 32767

;; The parts of <GetSine> for the quarters of the circle: longs.
AngleParts:
    Long GetSine::FirstQuarter ; 0
    Long GetSine::SecondQuarter ; 1
    Long GetSine::ThirdQuarter ; 2
    Long GetSine::FourthQuarter ; 3
    Long GetSine::FullTurn ; 4

;; The parts of <SetInputMode> for the devices 0 to 4: longs.
InputModeParts:
    Long SetInputMode::NoDevice ; 0
    Long SetInputMode::SetLocator ; 1
    Long SetInputMode::SetValuator ; 2
    Long SetInputMode::SetChoice ; 3
    Long SetInputMode::SetKeyboard ; 4

;; The parts of <GetInputMode> for them.
InputModeAnswers:
    Long GetInputMode::NoDevice ; 0
    Long GetInputMode::TellLocator ; 1
    Long GetInputMode::TellValuator ; 2
    Long GetInputMode::TellChoice ; 3
    Long GetInputMode::TellKeyboard ; 4

;; For each kind of marker, the address of its lines: longs. A list starts with the number of lines, and each line with
;; the number of its points.
MarkerLists:
    Long PointMarker ; 1
    Long PlusMarker ; 2
    Long StarMarker ; 3
    Long SquareMarker ; 4
    Long CrossMarker ; 5
    Long DiamondMarker ; 6

;; The parts of <DrawShape> for the shapes 1 to 10: longs.
ShapeParts:
    Long DrawShape::Bar ; 1
    Long DrawShape::Arc ; 2
    Long DrawShape::Arc ; 3
    Long DrawShape::Circle ; 4
    Long DrawShape::Ellipse ; 5
    Long DrawShape::EllipseArc ; 6
    Long DrawShape::EllipseArc ; 7
    Long DrawShape::RoundedBox ; 8
    Long DrawShape::RoundedBar ; 9
    Long DrawShape::Text ; 10

;; The parts of <ChoosePattern> for each <FillKind>: longs.
PatternParts:
    Long ChoosePattern::Hollow ; <FillKind::HOLLOW>
    Long ChoosePattern::Solid ; <FillKind::SOLID>
    Long ChoosePattern::Pattern ; <FillKind::PATTERN>
    Long ChoosePattern::Hatch ; <FillKind::HATCH>
    Long ChoosePattern::Own ; <FillKind::OWN>

;; The parts of <DrawTextCall> for the places of the line in the characters, 0 to 5: longs.
LineParts:
    Long DrawTextCall::OnBaseLine ; 0
    Long DrawTextCall::OnHalfLine ; 1
    Long DrawTextCall::OnAscentLine ; 2
    Long DrawTextCall::OnBottomLine ; 3
    Long DrawTextCall::OnDescentLine ; 4
    Long DrawTextCall::OnTopLine ; 5
