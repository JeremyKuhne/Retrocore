; retrocore: style=strict

;; What the +2A's and +3's editor ROM calls in ROM 1, and the macro that calls it.
;;
;; The addresses are those of the names in `Plus3Syntax.asm`. A test checks them.
.scope SyntaxRom

;; The item Loader: loads a program from the disk, or from the tape if there is none.
RunTapeLoader = $12E8

;; The item Print: lists the program on the printer.
RunListOnPrinter = $1451

;; The item 48 BASIC: goes to 48 BASIC, until a reset.
Start48Basic = $1488

;; Starts +3DOS, and prints which drives there are.
StartDrives = $2410

;; Checks the edited line, and puts it in the program or runs it.
RunEditedLine = $24F0

;; Goes on after an error, where <ErrorRoutine> says. <HandleError> goes here.
GoToErrorRoutine = $253A

;; Prints a report, and goes back to the editor.
Report = $25CB

.endscope

;; Calls a routine of ROM 1, which comes back with this ROM in place.
;; Parameters:
;; - routine: the routine, of <SyntaxRom>
.macro CallSyntax routine
    CALL CallOtherRom
    .word routine
.endmacro
