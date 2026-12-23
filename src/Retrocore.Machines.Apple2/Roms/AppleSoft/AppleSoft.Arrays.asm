; retrocore: style=strict
; APPLESOFT: VARIABLES AND ARRAYS
;
; Simple variables occupy seven-byte entries from VariablesStart to ArraysStart; arrays follow up to ArraysEnd. The
; first two bytes encode the significant characters and the variable type. A read of an absent simple variable can
; use ZeroVariable instead of allocating it; assignment creates an entry and moves the array table. Arrays carry their
; own lengths and dimension bounds, followed by values: five bytes per floating-point value, two per integer, or three
; per string descriptor. The tables are searched sequentially, not sorted.

.include "../Microsoft6502Basic/MsBasic.IntegerConversion.asm"
.include "../Microsoft6502Basic/MsBasic.VariableLookup.asm"
.include "../Microsoft6502Basic/MsBasic.Dim.asm"
.include "../Microsoft6502Basic/MsBasic.Arrays.asm"

    ; The unused byte before the search is $C4 in the enhanced IIe's ROM and 0 in the others.
    VariableSearch 1, ((ENHNCD - APPLE2GS) * $C4), 0, 1, 0, 0
    LetterTest
    SimpleVariableLookup 1, 1, 1, 0, 0, 0, 0, 1

    IntegerConversionBoundary
    IntegerConversion EvaluateNumber, 0
    ExistingArrayEntry
    ArrayLookup 1, 0, 1
