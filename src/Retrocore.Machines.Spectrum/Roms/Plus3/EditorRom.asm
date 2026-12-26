; retrocore: style=strict

;; What the +2A's and +3's ROM 1 and +3DOS call in the editor's ROM, and the macro that calls it.
;;
;; The addresses are those of the names in `Plus3Editor.asm`. A test checks them.
.scope EditorRom

;; NEW: starts BASIC again, but keeps what is above <LastRamByte>.
StartAgainKeepingUserArea = $01B0

;; Goes back to the editor after a report.
ContinueEditor = $067B

;; Does what a key says.
DoKey = $0716

;; Finds the line of the program before a number.
GetLineBefore = $1418

;; Takes the line with the machine's name from the screen.
ClearBanner = $1A8E

;; Shows a question of +3DOS on the lower screen, and waits for a key.
DosMessageEntry = $3FF0

.endscope

;; Calls a routine of the editor's ROM, which comes back with this ROM in place.
;; Parameters:
;; - routine: the routine, of <EditorRom>
.macro CallEditor routine
    .if ROM_NUMBER = 1
        CALL CallOtherRom
    .else
        CALL CallEditorRom
    .endif
    .word routine
.endmacro
