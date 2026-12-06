; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE ROM'S TABLES ($E000-$E03F)

;; The commands' letters, IVDMBUCRSN; the parser's command number is the index.
CommandLetters:
    .byte "IVDMBUCRSN"
    .assert * = CommandLetters + Commands::COUNT, "The command table has Commands::COUNT letters."

;; Each command's routine, low bytes.
CommandRoutinesLow:
    .byte <Commands::Initialize, <Directory::Validate, <Commands::Duplicate, <Commands::Memory, <Commands::Block
    .byte <Commands::User, <Commands::Copy, <Commands::Rename, <Commands::Scratch, <Commands::New
    .assert * = CommandRoutinesLow + Commands::COUNT, "A routine for each of the command table's letters."

;; And high bytes.
CommandRoutinesHigh:
    .byte >Commands::Initialize, >Directory::Validate, >Commands::Duplicate, >Commands::Memory, >Commands::Block
    .byte >Commands::User, >Commands::Copy, >Commands::Rename, >Commands::Scratch, >Commands::New
    .assert * = CommandRoutinesHigh + Commands::COUNT, "A routine for each of the command table's letters."

;; The patterns of the commands that take names: copy, rename, scratch and new; LOAD "$" takes scratch's. Each byte
;; holds the bits of <Commands::Structure> that the command forbids.
CommandPatterns:
    .byte %11011001
    .byte %11011101
    .byte %00011100
    .byte %10011110
    .assert * = CommandPatterns + Commands::COUNT - Commands::FIRST_PARSED, "A pattern for each parsed command."

;; Where <CommandPatterns> would start if it held a pattern for command 0, so that the command's number indexes it.
PATTERN_ORIGIN = CommandPatterns - Commands::FIRST_PARSED

;; The sectors on a track in each zone, outermost first: 21, 20, 18 and 17.
ZoneSectorCounts:
    .byte 21, 20, 18, 17

;; The last track of each zone, 17, 24, 30 and 35.
ZoneLastTracks:
    .byte 17, 24, 30, 35

;; The last of an empty track's three BAM bit bytes in each zone, outermost first: the bits of sectors 16 and up.
ZoneHighSectorBits:
    .byte %00011111, %00001111, %00000011, %00000001

;; OPEN's modes: R, W, M.
FileModes:
    .byte "RWM"
    .assert * = FileModes + Files::MODE_COUNT, "Files::MODE_COUNT modes."

;; The types' names' first letters, DSPU (DEL, SEQ, PRG, USR), which OPEN and the type after "=" look up too...
TypeFirstLetters:
    .byte "DSPU"
    .assert * = TypeFirstLetters + TYPE_COUNT, "TYPE_COUNT types."

;; ...second, EERS...
TypeSecondLetters:
    .byte "EERS"

;; ...and third, LQGR.
TypeThirdLetters:
    .byte "LQGR"

;; TODO
LowRomSpare:
    .byte $AA, $AA, $DA
