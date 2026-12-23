; retrocore: style=strict
;; The Apple IIgs's SANE, its arithmetic for floating point, ROM 03 ($1AE7-$4764 of bank $FC)
;;
;; Tool set 10 assembles byte-identically from these files of the Toolbox's
;; source, in address order. ROM 01 has it in bank $FE, where Apple2gsToolbox.asm builds it from the same files, so the
;; addresses at the top of each are ROM 01's.
;;
;; - Apple2gsToolbox/SaneStart.asm, $1AE7-$1CF7: <SANEFP816> and what it knows of each format.
;; - Apple2gsToolbox/SaneOperations.asm, $1CF8-$207C: <CompareNumbers>, <ClassifyNumber> and <NextAfter>.
;; - Apple2gsToolbox/SaneNumbers.asm, $207D-$24D1: <UnpackNumber> and <RoundResult>.
;; - Apple2gsToolbox/SaneArithmetic.asm, $24D2-$292D: <AddNumbers>, <DivideNumbers> and <FindSquareRoot>.
;; - Apple2gsToolbox/SaneDecimal.asm, $292E-$318C: <BinaryToDecimal> and back.
;; - Apple2gsToolbox/SaneText.asm, $318D-$375A: <SANEDecStr816>.
;; - Apple2gsToolbox/SaneElementary.asm, $375B-$3BEE: <SANEElems816> and <EvaluatePolynomial>.
;; - Apple2gsToolbox/SaneLogarithms.asm, $3BEF-$4187: <Logarithm>, <Exponential>, <PowerOfNumber> and <Annuity>.
;; - Apple2gsToolbox/SaneConstants.asm, $4188-$44ED: the numbers that the functions need.
;; - Apple2gsToolbox/SaneAngles.asm, $44EE-$4764: <Sine>, <Tangent>, <Arctangent> and <NextRandom>.
;;
;; The *Apple Numerics Manual* describes the calls.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; Maintained by hand. Apple2gsToolSetSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 3
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 3, "ROM_VERSION is 3."
.cpu W65C816

; The calls run in native mode with 16-bit registers.
.a16
.i16

;; The bank that the code runs in, for the addresses that need it.
FIRMWARE_BANK = $FC0000

;; Inherit: <Apple2gsToolbox:ToolDispatcher>
ToolDispatcher = $E10000

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; Inherit: <Apple2gsToolbox:EXTENDED_EXPONENT_BIAS>
EXTENDED_EXPONENT_BIAS = $3FFF

;; Inherit: <Apple2gsToolbox:TOOL_SET_WAP>
TOOL_SET_WAP = $0D01

;; Inherit: <Apple2gsToolbox:Return0>
Return0 = $FEFBDF

;; Inherit: <Apple2gsToolbox:Return2>
Return2 = $FEFBF7

.include "Apple2gsToolbox/SaneEquates.asm"

.org $1AE7

.include "Apple2gsToolbox/SaneStart.asm"
.include "Apple2gsToolbox/SaneOperations.asm"
.include "Apple2gsToolbox/SaneNumbers.asm"
.include "Apple2gsToolbox/SaneArithmetic.asm"
.include "Apple2gsToolbox/SaneDecimal.asm"
.include "Apple2gsToolbox/SaneText.asm"
.include "Apple2gsToolbox/SaneElementary.asm"
.include "Apple2gsToolbox/SaneLogarithms.asm"
.include "Apple2gsToolbox/SaneConstants.asm"
.include "Apple2gsToolbox/SaneAngles.asm"
