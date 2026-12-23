; retrocore: style=strict
;; The Monitor's command keys and their routines ($F987-$F9D0), which <CommandLine> searches.

;; The Monitor's commands: their keys, their routines, and what those share.
;;
;; <CommandLine> reads each number and the character after it with <ReadCommandNumber>, finds the character in
;; <Commands::Keys>, and runs its routine through <Commands::RunCommand>. Each routine's address minus one must be in
;; page $FE (<Commands::Routines>). It is entered with A = <CommandMode>, the command that was waiting for this number,
;; or 0 for none, and the byte itself cleared; X = 1 when a number came before the command and 0 when none did; and
;; Y = 0.
.scope Commands

;; The page of every command routine's address minus one, which <Commands::RunCommand> pushes.
COMMAND_PAGE = $FE

;; Added to a character EOR "0" when it is not a decimal digit, so that "A" to "F" become $FA to $FF and the command
;; characters the codes <Commands::Keys> holds.
KEY_CODE_OFFSET = $89

;; Control-N, with its high bit set.
KEY_CONTROL_N = Ascii::SO | $80

;; Control-R, with its high bit set.
KEY_CONTROL_R = Ascii::DC2 | $80

;; Control-T, with its high bit set.
KEY_CONTROL_T = Ascii::DC4 | $80

;; The commands <Command> has added so far: at the end, the length of <Commands::Keys> and <Commands::Routines>.
.set CommandCount, 0

;; One command of the key table: its key and the routine that runs it.
;; Parameters:
;;   key = the key, with its high bit set
;;   handler = the routine, in page $FE after its first byte
.macro Command key, handler
    .ident(.sprintf("COMMAND_KEY_%d", CommandCount)) = (((key) ^ '0') + KEY_CODE_OFFSET) & $FF
    .ident(.sprintf("COMMAND_SUB_%d", CommandCount)) = <(handler - 1)
    .assert >(handler - 1) = COMMAND_PAGE, "A Monitor command handler must follow the first byte of page $FE."
    .set CommandCount, CommandCount + 1
.endmacro

    ; The commands.
    Command KEY_CONTROL_C, ContinueBasic
    Command KEY_CONTROL_Y, User
    Command KEY_CONTROL_E, Registers
    Command '!', Assemble
    Command 'V', Verify
    Command KEY_CONTROL_K, SetInput::FromA2
    Command 'P', FindPattern
    Command KEY_CONTROL_P, SetOutput::FromA2
    Command KEY_CONTROL_B, StartBasic
    Command '-', SetMode
    Command '+', SetMode
    Command 'M', Move
    Command '<', Destination
    Command 'N', SetNormal
    Command 'I', SetInverse
    Command 'L', List
    Command 'G', Go
    Command 'X', Execute
    Command 'R', Resume
    Command ':', SetMode
    Command '.', SetMode
    Command KEY_RETURN, Return
    Command ' ', Blank
    Command '=', SetValue
    Command 'T', Trace
    Command 'S', Step
    Command $A2, StoreText
    Command '\', StartPattern
    Command 'Z', Fill
    Command 'Q', Quit
    Command 'U', CallTool
    Command KEY_CONTROL_R, ResetRegisters
    Command KEY_CONTROL_T, ToggleText
    Command '*', SetMode
    Command '_', SetMode
.if ROM_VERSION != 0
    Command '#', InstallAccessories
    Command KEY_CONTROL_N, NativeMode
.endif

;; The command keys, as <ReadCommandNumber> returns them.
;; Also: CHRTBL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Keys:
.repeat CommandCount, index
    .byte .ident(.sprintf("COMMAND_KEY_%d", index))
.endrepeat

;; Each command's routine: the low byte of its address minus one, in <Commands::COMMAND_PAGE>.
;; Also: SUBTBL (A2RM78, A2RM79, IIEROM82, IIETRM85)
Routines:
.repeat CommandCount, index
    .byte .ident(.sprintf("COMMAND_SUB_%d", index))
.endrepeat

.endscope
