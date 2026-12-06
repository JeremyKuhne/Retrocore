; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE ROM'S TABLES ($E000-$E03F)
;
; The tables the command channel, OPEN and NEW read: the commands' letters and routines, the patterns of names each
; command accepts, the zones' sectors for an empty BAM, and the modes' and types' letters. The controller's format
; routine follows them, at $E040 (Dos2040.Format.asm).

;; The commands' letters, IVDMBUCRSN; the parser's command number is the index (<Commands::Execute>): I initialize, V
;; validate, D duplicate, M memory, B block, U user, C copy, R rename, S scratch, N new. DOS 1.2 has no P, which DOS
;; 2.0 adds for its relative files.
CommandLetters:
    .byte "IVDMBUCRSN"
    .assert * = CommandLetters + Commands::COUNT, "The command table has Commands::COUNT letters."

;; Each command's routine, low bytes, in <CommandLetters>' order: <Commands::Execute> jumps through the pair.
CommandRoutinesLow:
    .byte <Commands::Initialize, <Directory::Validate, <Commands::Duplicate, <Commands::Memory, <Commands::Block
    .byte <Commands::User, <Commands::Copy, <Commands::Rename, <Commands::Scratch, <Commands::New
    .assert * = CommandRoutinesLow + Commands::COUNT, "A routine for each of the command table's letters."

;; And high bytes.
CommandRoutinesHigh:
    .byte >Commands::Initialize, >Directory::Validate, >Commands::Duplicate, >Commands::Memory, >Commands::Block
    .byte >Commands::User, >Commands::Copy, >Commands::Rename, >Commands::Scratch, >Commands::New
    .assert * = CommandRoutinesHigh + Commands::COUNT, "A routine for each of the command table's letters."

;; The patterns of the commands that take names: copy, rename, scratch and new; LOAD "$" takes scratch's
;; (<Commands::LOAD_STRUCTURE>). Each byte holds the bits of <Commands::Structure> that the command forbids, which the
;; parser checks (<Commands::ParseNames>). The bits are: 7 a pattern in the first names, 6 more than one first name, 5
;; first names given; 3 a pattern in the second names, 2 more than one second name, 1 second names given; 0 no second
;; names. Bit 4, set in some patterns, is never set in the structure.
;;
;; DOS 1.2 checks the pattern only for a command with "=": without one the parser tests A, which is 0 then, where DOS
;; 2.0 loads the structure first. So `N0:A*`, a pattern where NEW forbids one, passes.
CommandPatterns:
    .byte %11011001
    .byte %11011101
    .byte %00011100
    .byte %10011110
    .assert * = CommandPatterns + Commands::COUNT - Commands::FIRST_PARSED, "A pattern for each parsed command."

;; Where <CommandPatterns> would start if it held a pattern for command 0, so that the command's number indexes it: the
;; table's address less <Commands::FIRST_PARSED>, copy's number. Its bytes there are the end of <CommandRoutinesHigh>.
PATTERN_ORIGIN = CommandPatterns - Commands::FIRST_PARSED

;; The sectors on a track in each zone, outermost first: 21, 20, 18 and 17, as an empty track's free count in the BAM
;; that NEW builds (<Bam::BuildEmpty>). DOS 2.0 has 19 sectors on tracks 18 to 24, where DOS 1.2 has 20.
ZoneSectorCounts:
    .byte 21, 20, 18, 17

;; The last track of each zone, 17, 24, 30 and 35, where <Bam::BuildEmpty> moves on to the next zone's entries.
ZoneLastTracks:
    .byte 17, 24, 30, 35

;; The last of an empty track's three BAM bit bytes in each zone, outermost first: the bits of sectors 16 and up, set
;; for the sectors the zone has (16 to 20, 16 to 19, 16 and 17, and 16).
ZoneHighSectorBits:
    .byte %00011111, %00001111, %00000011, %00000001

;; OPEN's modes, read, write and modify, as the letter after the name's second comma: R, W, M. The index is
;; <Files::Mode>. DOS 1.2 has no A (append), which DOS 2.0 adds.
FileModes:
    .byte "RWM"
    .assert * = FileModes + Files::MODE_COUNT, "Files::MODE_COUNT modes."

;; The types' names' first letters, DSPU (DEL, SEQ, PRG, USR), which OPEN's type letter and the type after "=" are
;; looked up in too; the listing prints each type's three letters from this table and the two after it.
TypeFirstLetters:
    .byte "DSPU"
    .assert * = TypeFirstLetters + TYPE_COUNT, "TYPE_COUNT types."

;; ...second, EERS...
TypeSecondLetters:
    .byte "EERS"

;; ...and third, LQGR.
TypeThirdLetters:
    .byte "LQGR"

;; Three bytes no code uses as data, before the format routine: two $AA, as fill, and $DA. The start-up's sum of the
;; chip (<Startup::SumRom>) reads them and must come to 0, and these bytes bring it there; the $DA is likely the chip's
;; checksum byte. The $F000 chip has no spare bytes, and its sum comes to 0 all the same.
LowRomSpare:
    .byte $AA, $AA, $DA
