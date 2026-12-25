; retrocore: style=strict

; The operating system in the GROMs of the TI-99/4A's P-Code card: SofTech's UCSD p-System IV.0 of 1982, in p-code,
; for the interpreter in Ti99PcodeInterpreter.asm. These files are a disassembly of the card's eight GROMs, and
; assemble to the same bytes.
;
; The system was written in Pascal, whose source SofTech didn't publish. Each statement here has a comment in Pascal
; above its p-code, which was worked out from the p-code: the names of variables and most procedures are ours.
; SofTech's guide [PSYSIA83] documents the instructions, the files' formats, and the records and calls that a program
; can use; where it has a name, that is given. The names in capitals before what a procedure does, such as FOPEN, are
; the guide's or those of Apple Pascal, whose system is an earlier version (see Pascal/Pcode.asm). In the comments a
; variable's type is Pascal's, and WORD stands for one that isn't known better.
;
; A procedure's variables are words with numbers from 1: first its own, then its parameters, the last one first, and
; a function's result, for which a 0 goes on the stack before the parameters. The compiler's own variables, such as
; With1, come after the program's.
;
; The GROMs are a volume of the p-System, OS on unit 14, with a table of its blocks because each GROM has only 6K of
; its 8K addresses. The kernel (KERNEL) runs forever from the start on; it calls INITIALI, PRINTERR and GETCMD, which
; has the command line; most of the other segments are units for the system's programs and the user's.
;
; The last GROM has the interpreter's part for the memory expansion too, which comes from its own source.
;
; Maintained by hand. Ti99PcodeSourceTests check that it assembles byte-identically to the GROMs.

.cpu Pcode

.include "Ti99Pcode.asm"
.include "Ti99PcodeEquates.asm"

;; What each segment starts with: a <Segment>.
;; Parameters:
;;   name = its name, of eight characters
;;   relocation = where its list of relocations ends, or its start for none
;;   part, part2 = SofTech's part number
.macro SegmentHeader name, relocation, part, part2
    .assert .strlen(name) = 8
    .dbyt (ProcedureCount - SegmentStart) / 2, (relocation - SegmentStart) / 2
    .byte name
    .dbyt 1, (ConstantPool - SegmentStart) / 2, 4, part, part2
.endmacro

;; What comes before each procedure.
;; Parameters:
;;   exit = where its end starts, for EXIT
;;   words = the words of its variables
.macro ProcedureHeader exit, words
    .dbyt exit - SegmentStart, words
.endmacro

;; A string of the constant pool, which takes full words.
;; Parameters:
;;   text = its characters
;;   filler = what the last byte is if the text leaves one, or nothing for 0
.macro String text, filler
    .byte .strlen(text), text
    .if (.strlen(text) & 1) = 0
        .if .paramcount > 1
            .byte filler
        .else
            .byte 0
        .endif
    .endif
.endmacro

;; An entry of a segment's list of the segments that it uses.
;; Parameters:
;;   name = the segment's name, of eight characters
;;   number = its number in the environment
;;   filler = a byte that isn't used
.macro SegmentReference name, number, filler
    .assert .strlen(name) = 8
    .byte name, number, filler
.endmacro

;; An entry of a CASE's table: how far its part is from after the <XJP>.
;; Parameters:
;;   part = the part's label
;;   after = the label after the <XJP>
.macro CaseEntry part, after
    .dbyt (part - after) & $FFFF
.endmacro

;; How far a GROM's end is from the next GROM's start, with the checksum.
GROM_HOLE = $802

;; The end of a GROM, whose last two bytes are a checksum, and the 2K addresses after it that have no memory.
;; Parameters:
;;   checksum = the checksum
.macro NextGrom checksum
    .dbyt checksum
    .res GROM_HOLE - 2
.endmacro

;; The bytes of a GROM without its checksum.
GROM_BYTES = $17FE

;; The addresses of a file's blocks in the GROMs, each 512 bytes after the one before. The blocks leave out the
;; checksums and the holes between the GROMs.
;; Parameters:
;;   start = the first one's address
;;   count = how many
.macro BlockPlaces start, count
    .repeat count, block
        .dbyt (start) + block * 512 + (((start) & $1FFF) + block * 512) / GROM_BYTES * GROM_HOLE
    .endrepeat
.endmacro

;; A segment dictionary's entry for a segment's place: a <DiskPlace>.
;; Parameters:
;;   block = the first block, counted from the file's start
;;   code = the segment's scope
.macro SegmentPlace block, code
    .local holes
    holes = code::SegmentEnd / $2000 - code::SegmentStart / $2000
    .dbyt block, (code::SegmentEnd - code::SegmentStart - holes * GROM_HOLE) / 2
.endmacro

;; A segment dictionary's entry for a segment's number: a <SegmentNumber>.
;; Parameters:
;;   number = the number in its own environment
;;   machine = 0 for p-code alone, 8 for one with a TMS 9900's machine code
.macro SegmentInformation number, machine
    .dbyt number | (machine) << SegmentNumberBits::MACHINE_BIT | 4 << SegmentNumberBits::VERSION_BIT
.endmacro

;; A <Date>.
;; Parameters:
;;   day = the day
;;   month = the month
;;   year = the year, without the century
.macro DateWord day, month, year
    .dbyt month | (day) << DateBits::DAY_BIT | (year) << DateBits::YEAR_BIT
.endmacro

;; A file in the directory: a <DirectoryEntry>.
;; Parameters:
;;   first = its first block
;;   end = the block after its last one
;;   kind = its <FileKind>
;;   name = its name
;;   last = the bytes in its last block
;;   filler = two bytes that aren't used, because the names have 13 characters or 15
.macro DirectoryFile first, end, kind, name, last, filler
    .dbyt first, end, kind
    .byte .strlen(name), name
    .if .strlen(name) = 13
        .dbyt filler
    .endif
    .dbyt last
.endmacro

.org 0

;; What the interpreter looks for in a GROM with a volume.
VolumeHeader:
    .byte $FA, 1                   ; the mark
    .dbyt LAST_BLOCK

    ; Where the blocks 0 to 5 are: none for 0 and 1, the directory at 2, what comes after it at 3, as it is a short one,
    ; and none for 4 and 5.
    .dbyt 0, 0
    .dbyt VolumeDirectory
    .dbyt SystemPascal
    .dbyt 0, 0

;; The volume's last block.
LAST_BLOCK = $67

;; Where the volume's blocks are, from block 6 on, the first one after the directory. A segment starts a block of its
;; own, but not at a distance of 512 bytes: the files are stored without what fills up their last blocks.
BlockTable:
    BlockPlaces SystemPascal, 1
    BlockPlaces KernelCode::SegmentStart, 7
    BlockPlaces PrintErrorsCode::SegmentStart, 1
    BlockPlaces InitializationCode::SegmentStart, 5
    BlockPlaces GetCommandCode::SegmentStart, 16
    BlockPlaces FileOpsCode::SegmentStart, 9
    BlockPlaces PascalIoCode::SegmentStart, 4
    BlockPlaces ExtraIoCode::SegmentStart, 2
    BlockPlaces SoftOpsCode::SegmentStart, 3
    BlockPlaces HeapOpsCode::SegmentStart, 2
    BlockPlaces ExtraHeapCode::SegmentStart, 4
    BlockPlaces PermHeapCode::SegmentStart, 1
    BlockPlaces ScreenOpsCode::SegmentStart, 4
    BlockPlaces ScreenStartCode::SegmentStart, 2
    BlockPlaces ConcurrencyCode::SegmentStart, 1
    BlockPlaces OsUtilitiesCode::SegmentStart, 2
    BlockPlaces UserProgramCode::SegmentStart, 6
    BlockPlaces StringOpsCode::SegmentStart, 1
    BlockPlaces GotoXyCode::SegmentStart, 1
    BlockPlaces SmallCommandCode::SegmentStart, 1
    BlockPlaces CommandIoCode::SegmentStart, 4
    BlockPlaces RealOpsCode::SegmentStart, 9
    BlockPlaces LongOpsCode::SegmentStart, 8
    BlockPlaces SecondDictionary, 1
    BlockPlaces SystemMiscinfo, 1
    BlockPlaces SystemCharac, 3
    .res 12

;; The volume's directory: its own entry, a <VolumeEntry>, and one for each file.
VolumeDirectory:
    .dbyt 0, 6, FileKind::UNTYPED
    .byte 2, "OS", 0, 0, 0, 0, 0
    .dbyt LAST_BLOCK + 1
    .dbyt 3                        ; the files
    .dbyt $E0CD                    ; when it was read
    DateWord 4, 8, 81
    .dbyt 0, 0

    DirectoryFile 6, 101, FileKind::CODE, "SYSTEM.PASCAL", 512, $FBA2
    DateWord 4, 8, 81
    DirectoryFile 101, 102, FileKind::DATA, "SYSTEM.MISCINFO", 104, 0
    DateWord 22, 7, 81
    DirectoryFile 102, 104, FileKind::DATA, "SYSTEM.CHARAC", 512, $FBA2
    DateWord 22, 5, 81

;; SYSTEM.PASCAL, the file with the system's segments. It starts with a <SegmentDictionary>.
SystemPascal:
    ; Where each segment is, and its length without the list of the segments that it uses.
    SegmentPlace 1, KernelCode
    SegmentPlace 8, PrintErrorsCode
    SegmentPlace 9, InitializationCode
    SegmentPlace 14, GetCommandCode
    SegmentPlace 30, FileOpsCode
    SegmentPlace 39, PascalIoCode
    SegmentPlace 43, ExtraIoCode
    SegmentPlace 45, SoftOpsCode
    SegmentPlace 48, HeapOpsCode
    SegmentPlace 50, ExtraHeapCode
    SegmentPlace 54, PermHeapCode
    SegmentPlace 55, ScreenOpsCode
    SegmentPlace 59, ScreenStartCode
    SegmentPlace 61, ConcurrencyCode
    SegmentPlace 62, OsUtilitiesCode
    SegmentPlace 64, UserProgramCode

    ; Their names.
    .byte "KERNEL  "
    .byte "PRINTERR"
    .byte "INITIALI"
    .byte "GETCMD  "
    .byte "FILEOPS "
    .byte "PASCALIO"
    .byte "EXTRAIO "
    .byte "SOFTOPS "
    .byte "HEAPOPS "
    .byte "EXTRAHEA"
    .byte "PERMHEAP"
    .byte "SCREENOP"
    .byte "SEGSCINI"
    .byte "CONCURRE"
    .byte "OSUTIL  "
    .byte "USERPROG"

    ; Their kinds.
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; KERNEL
    .dbyt SegmentKind::SUBSIDIARY | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; PRINTERR
    .dbyt SegmentKind::SUBSIDIARY | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; INITIALI
    .dbyt SegmentKind::SUBSIDIARY | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; GETCMD
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; FILEOPS
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; PASCALIO
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; EXTRAIO
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; SOFTOPS
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; HEAPOPS
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; EXTRAHEA
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; PERMHEAP
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; SCREENOP
    .dbyt SegmentKind::SUBSIDIARY | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; SEGSCINI
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; CONCURRE
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; OSUTIL
    .dbyt SegmentKind::SUBSIDIARY | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; USERPROG

    ; No interfaces.
    .res 16 * 2

    ; Their numbers in their own environment.
    SegmentInformation 1, 0      ; KERNEL
    SegmentInformation 7, 0      ; PRINTERR
    SegmentInformation 8, 0      ; INITIALI
    SegmentInformation 9, 0      ; GETCMD
    SegmentInformation 2, 0      ; FILEOPS
    SegmentInformation 2, 0      ; PASCALIO
    SegmentInformation 2, 0      ; EXTRAIO
    SegmentInformation 2, 0      ; SOFTOPS
    SegmentInformation 2, 0      ; HEAPOPS
    SegmentInformation 2, 0      ; EXTRAHEA
    SegmentInformation 2, 0      ; PERMHEAP
    SegmentInformation 2, 0      ; SCREENOP
    SegmentInformation 3, 0      ; SEGSCINI
    SegmentInformation 2, 0      ; CONCURRE
    SegmentInformation 2, 0      ; OSUTIL
    SegmentInformation 10, 0     ; USERPROG

    ; Units: the words of their variables and of their lists, their segments, and their interfaces' texts in
    ; blocks. Others: the program that they belong to.
    .dbyt 446, 65, 17, 27      ; KERNEL
    .byte "KERNEL  "           ; PRINTERR
    .byte "KERNEL  "           ; INITIALI
    .byte "KERNEL  "           ; GETCMD
    .dbyt 0, 40, 9, 3          ; FILEOPS
    .dbyt 0, 40, 9, 3          ; PASCALIO
    .dbyt 0, 15, 4, 1          ; EXTRAIO
    .dbyt 0, 20, 5, 1          ; SOFTOPS
    .dbyt 0, 15, 4, 1          ; HEAPOPS
    .dbyt 0, 10, 3, 1          ; EXTRAHEA
    .dbyt 0, 15, 4, 1          ; PERMHEAP
    .dbyt 161, 25, 7, 5        ; SCREENOP
    .byte "SCREENOP"           ; SEGSCINI
    .dbyt 0, 15, 4, 1          ; CONCURRE
    .dbyt 0, 20, 5, 1          ; OSUTIL
    .byte "KERNEL  "           ; USERPROG

    .dbyt 94                       ; the block of the next dictionary
    .res 7 * 2
    .byte 10, "IV.0 [a.3]]"        ; the version, where a copyright could be
    .res 39 * 2 - 12
    .dbyt 1

.include "Ti99PcodeKernel.asm"
.include "Ti99PcodeGetCommand.asm"
.include "Ti99PcodeFiles.asm"
.include "Ti99PcodeInputOutput.asm"
.include "Ti99PcodeHeap.asm"
.include "Ti99PcodeScreen.asm"
.include "Ti99PcodeUser.asm"
.include "Ti99PcodeStrings.asm"
.include "Ti99PcodeReals.asm"
.include "Ti99PcodeLongIntegers.asm"

;; The second <SegmentDictionary>, for the last segments.
SecondDictionary:
    ; Where each segment is, and its length without the list of the segments that it uses.
    SegmentPlace 70, StringOpsCode
    SegmentPlace 71, GotoXyCode
    SegmentPlace 72, SmallCommandCode
    SegmentPlace 73, CommandIoCode
    SegmentPlace 77, RealOpsCode
    SegmentPlace 86, LongOpsCode
    .res 40

    ; Their names.
    .byte "STRINGOP"
    .byte "GOTOXY  "
    .byte "SMALLCOM"
    .byte "COMMANDI"
    .byte "REALOPS "
    .byte "LONGOPS "
    .res 80, $20

    ; Their kinds.
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; STRINGOP
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; GOTOXY
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; SMALLCOM
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; COMMANDI
    .dbyt SegmentKind::UNIT | 1 << CodeInformationBits::IS_RELOCATABLE_BIT ; REALOPS
    .dbyt SegmentKind::UNIT  ; LONGOPS
    .res 20

    ; No interfaces.
    .res 16 * 2

    ; Their numbers in their own environment.
    SegmentInformation 2, 0      ; STRINGOP
    SegmentInformation 2, 0      ; GOTOXY
    SegmentInformation 2, 0      ; SMALLCOM
    SegmentInformation 2, 0      ; COMMANDI
    SegmentInformation 2, 0      ; REALOPS
    SegmentInformation 2, 8      ; LONGOPS
    .res 20

    ; Units: the words of their variables and of their lists, their segments, and their interfaces' texts in
    ; blocks. Others: the program that they belong to.
    .dbyt 0, 5, 2, 1           ; STRINGOP
    .dbyt 0, 5, 2, 1           ; GOTOXY
    .dbyt 8, 25, 6, 1          ; SMALLCOM
    .dbyt 13, 35, 8, 3         ; COMMANDI
    .dbyt 0, 20, 5, 2          ; REALOPS
    .dbyt 0, 25, 6, 1          ; LONGOPS
    .res 80

    .dbyt 0                        ; no more
    .res 6 * 2 + 40 * 2
    .dbyt 1

;; SYSTEM.MISCINFO: what the machine has. It is laid out as a <Syscom>, of which
;; <InitializationCode::ReadSettings> takes the parts from <Syscom::STAMP> on.
SystemMiscinfo:
    ; Left over from a directory.
    .byte $45, $00, $FC, $22, $02, $00, $A2, $42, $00, $1B, $00, $27, $00, $02, $0B, $42
    .byte $49, $4E, $44, $45, $52, $2E, $43, $4F, $44, $45, $09, $F4, $FC, $22, $02, $00
    .byte $A2, $E1, $00, $27, $00, $43, $00, $02, $0B, $44, $45, $43, $4F, $44, $45, $2E

    .dbyt $8483, $F2F1, $8493      ; the stamp
    .dbyt 0, 0                     ; the clock

; A clock, small letters and a cursor, and a bit that the system doesn't know.
.scope
    .using MiscellaneousFlagsBits
    .dbyt 1 << HAS_CLOCK_BIT | 1 << HAS_LOWER_CASE_BIT | 1 << HAS_CURSOR_BIT | 1 << 9
.endscope

    .dbyt 0                        ; the terminal

    ; The screen: two characters in each word, the second one first.
    .byte $82, 0                   ; HOME, no lead-in
    .byte $8D, $8E                 ; ERASE_LINE, ERASE_SCREEN
    .byte $8B, $89                 ; UP, RIGHT
    .byte 0, 8                     ; no fill, LEFT
    .byte 0, 0                     ; no CLEAR_SCREEN or CLEAR_LINE
    .dbyt 0                        ; none has a lead-in

    ; The keys.
    .dbyt 24, 40                   ; rows and columns
    .byte $8A, $8B                 ; DOWN, UP
    .byte $89, $88                 ; RIGHT, LEFT
    .byte $87, 3                   ; FLUSH, the end of a file
    .byte $8E, $82                 ; STOP, BREAK
    .byte '?', 8                   ; for a bad character, BACKSPACE
    .byte $1B, $8F                 ; ESCAPE, DELETE
    .byte 3, 0                     ; ETX, no lead-in
    .byte $8C, 0                   ; the alpha lock, the mask
    .dbyt 0                        ; none has a lead-in

    ; Not used.
    .byte 0, "PLK.TEX"

;; SYSTEM.CHARAC: the characters' patterns, which <InitializationCode::FindCharacters> loads.
SystemCharac:
    .byte $00, $7C, $7C, $7C, $7C, $7C, $7C, $7C ; $00
    .byte $01, $03, $03, $03, $03, $03, $03, $03 ; $01
    .byte $FC, $04, $05, $05, $04, $06, $02, $0C ; $02
    .byte $00, $80, $40, $40, $80, $00, $0C, $12 ; $03
    .byte $FF, $80, $C0, $40, $60, $38, $1C, $0E ; $04
    .byte $19, $21, $21, $3D, $05, $05, $05, $C4 ; $05
    .byte $BA, $8A, $8A, $BA, $A1, $A1, $A1, $22 ; $06
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $07
    .byte $03, $01, $00, $00, $00, $00, $00, $00 ; $08
    .byte $E2, $31, $10, $18, $0C, $07, $03, $00 ; $09
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $0A
    .byte $4C, $90, $20, $40, $40, $20, $E0, $00 ; $0B
    .byte $18, $18, $18, $18, $18, $18, $18, $18 ; $0C
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $0D
    .byte $18, $18, $18, $FF, $FF, $18, $18, $18 ; $0E
    .byte $00, $00, $00, $1F, $1F, $18, $18, $18 ; $0F
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $10
    .byte $18, $18, $18, $F8, $F8, $00, $00, $00 ; $11
    .byte $18, $18, $18, $1F, $1F, $00, $00, $00 ; $12
    .byte $18, $18, $18, $FF, $FF, $00, $00, $00 ; $13
    .byte $00, $00, $00, $FF, $FF, $18, $18, $18 ; $14
    .byte $18, $18, $18, $F8, $F8, $18, $18, $18 ; $15
    .byte $18, $18, $18, $1F, $1F, $18, $18, $18 ; $16
    .byte $C3, $C3, $66, $3C, $3C, $66, $C3, $C3 ; $17
    .byte $00, $00, $00, $FF, $FF, $00, $00, $00 ; $18
    .byte $00, $08, $10, $3E, $10, $08, $00, $00 ; $19
    .byte $00, $08, $04, $3E, $04, $08, $00, $00 ; $1A
    .byte $00, $08, $08, $08, $2A, $1C, $08, $00 ; $1B
    .byte $00, $08, $1C, $2A, $08, $08, $08, $00 ; $1C
    .byte $00, $00, $00, $F8, $F8, $18, $18, $18 ; $1D
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $1E
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $1F
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $20
    .byte $00, $10, $10, $10, $10, $10, $00, $10 ; $21 !
    .byte $00, $28, $28, $28, $00, $00, $00, $00 ; $22 "
    .byte $00, $28, $28, $7C, $28, $7C, $28, $28 ; $23 #
    .byte $00, $38, $54, $50, $38, $14, $54, $38 ; $24 $
    .byte $00, $60, $64, $08, $10, $20, $4C, $0C ; $25 %
    .byte $00, $20, $50, $50, $20, $54, $48, $34 ; $26 &
    .byte $00, $08, $08, $10, $00, $00, $00, $00 ; $27 '
    .byte $00, $08, $10, $20, $20, $20, $10, $08 ; $28 (
    .byte $00, $20, $10, $08, $08, $08, $10, $20 ; $29 )
    .byte $00, $00, $28, $10, $7C, $10, $28, $00 ; $2A *
    .byte $00, $00, $10, $10, $7C, $10, $10, $00 ; $2B +
    .byte $00, $00, $00, $00, $00, $30, $10, $20 ; $2C ,
    .byte $00, $00, $00, $00, $7C, $00, $00, $00 ; $2D -
    .byte $00, $00, $00, $00, $00, $00, $30, $30 ; $2E .
    .byte $00, $00, $04, $08, $10, $20, $40, $00 ; $2F /
    .byte $00, $38, $44, $44, $44, $44, $44, $38 ; $30 0
    .byte $00, $10, $30, $10, $10, $10, $10, $38 ; $31 1
    .byte $00, $38, $44, $04, $08, $10, $20, $7C ; $32 2
    .byte $00, $38, $44, $04, $18, $04, $44, $38 ; $33 3
    .byte $00, $08, $18, $28, $48, $7C, $08, $08 ; $34 4
    .byte $00, $7C, $40, $78, $04, $04, $44, $38 ; $35 5
    .byte $00, $18, $20, $40, $78, $44, $44, $38 ; $36 6
    .byte $00, $7C, $04, $08, $10, $20, $20, $20 ; $37 7
    .byte $00, $38, $44, $44, $38, $44, $44, $38 ; $38 8
    .byte $00, $38, $44, $44, $3C, $04, $08, $30 ; $39 9
    .byte $00, $00, $30, $30, $00, $30, $30, $00 ; $3A :
    .byte $00, $00, $30, $30, $00, $30, $10, $20 ; $3B ;
    .byte $00, $08, $10, $20, $40, $20, $10, $08 ; $3C <
    .byte $00, $00, $00, $7C, $00, $7C, $00, $00 ; $3D =
    .byte $00, $20, $10, $08, $04, $08, $10, $20 ; $3E >
    .byte $00, $38, $44, $04, $08, $10, $00, $10 ; $3F ?
    .byte $00, $38, $44, $5C, $54, $5C, $40, $38 ; $40 @
    .byte $00, $38, $44, $44, $7C, $44, $44, $44 ; $41 A
    .byte $00, $78, $24, $24, $38, $24, $24, $78 ; $42 B
    .byte $00, $38, $44, $40, $40, $40, $44, $38 ; $43 C
    .byte $00, $78, $24, $24, $24, $24, $24, $78 ; $44 D
    .byte $00, $7C, $40, $40, $78, $40, $40, $7C ; $45 E
    .byte $00, $7C, $40, $40, $78, $40, $40, $40 ; $46 F
    .byte $00, $3C, $40, $40, $5C, $44, $44, $38 ; $47 G
    .byte $00, $44, $44, $44, $7C, $44, $44, $44 ; $48 H
    .byte $00, $38, $10, $10, $10, $10, $10, $38 ; $49 I
    .byte $00, $04, $04, $04, $04, $04, $44, $38 ; $4A J
    .byte $00, $44, $48, $50, $60, $50, $48, $44 ; $4B K
    .byte $00, $40, $40, $40, $40, $40, $40, $7C ; $4C L
    .byte $00, $44, $6C, $54, $54, $44, $44, $44 ; $4D M
    .byte $00, $44, $64, $64, $54, $4C, $4C, $44 ; $4E N
    .byte $00, $7C, $44, $44, $44, $44, $44, $7C ; $4F O
    .byte $00, $78, $44, $44, $78, $40, $40, $40 ; $50 P
    .byte $00, $38, $44, $44, $44, $54, $48, $34 ; $51 Q
    .byte $00, $78, $44, $44, $78, $50, $48, $44 ; $52 R
    .byte $00, $38, $44, $40, $38, $04, $44, $38 ; $53 S
    .byte $00, $7C, $10, $10, $10, $10, $10, $10 ; $54 T
    .byte $00, $44, $44, $44, $44, $44, $44, $38 ; $55 U
    .byte $00, $44, $44, $44, $28, $28, $10, $10 ; $56 V
    .byte $00, $44, $44, $44, $54, $54, $54, $28 ; $57 W
    .byte $00, $44, $44, $28, $10, $28, $44, $44 ; $58 X
    .byte $00, $44, $44, $28, $10, $10, $10, $10 ; $59 Y
    .byte $00, $7C, $04, $08, $10, $20, $40, $7C ; $5A Z
    .byte $00, $38, $20, $20, $20, $20, $20, $38 ; $5B [
    .byte $00, $00, $40, $20, $10, $08, $04, $00 ; $5C \
    .byte $00, $38, $08, $08, $08, $08, $08, $38 ; $5D ]
    .byte $00, $00, $10, $28, $44, $00, $00, $00 ; $5E ^
    .byte $00, $00, $00, $00, $00, $00, $00, $7C ; $5F _
    .byte $00, $00, $20, $10, $08, $00, $00, $00 ; $60 `
    .byte $00, $00, $00, $38, $44, $7C, $44, $44 ; $61 a
    .byte $00, $00, $00, $78, $24, $38, $24, $78 ; $62 b
    .byte $00, $00, $00, $3C, $40, $40, $40, $3C ; $63 c
    .byte $00, $00, $00, $78, $24, $24, $24, $78 ; $64 d
    .byte $00, $00, $00, $7C, $40, $78, $40, $7C ; $65 e
    .byte $00, $00, $00, $7C, $40, $78, $40, $40 ; $66 f
    .byte $00, $00, $00, $3C, $40, $5C, $44, $38 ; $67 g
    .byte $00, $00, $00, $44, $44, $7C, $44, $44 ; $68 h
    .byte $00, $00, $00, $38, $10, $10, $10, $38 ; $69 i
    .byte $00, $00, $00, $08, $08, $08, $48, $30 ; $6A j
    .byte $00, $00, $00, $24, $28, $30, $28, $24 ; $6B k
    .byte $00, $00, $00, $40, $40, $40, $40, $7C ; $6C l
    .byte $00, $00, $00, $44, $6C, $54, $44, $44 ; $6D m
    .byte $00, $00, $00, $44, $64, $54, $4C, $44 ; $6E n
    .byte $00, $00, $00, $7C, $44, $44, $44, $7C ; $6F o
    .byte $00, $00, $00, $78, $44, $78, $40, $40 ; $70 p
    .byte $00, $00, $00, $38, $44, $54, $48, $34 ; $71 q
    .byte $00, $00, $00, $78, $44, $78, $48, $44 ; $72 r
    .byte $00, $00, $00, $3C, $40, $38, $04, $78 ; $73 s
    .byte $00, $00, $00, $7C, $10, $10, $10, $10 ; $74 t
    .byte $00, $00, $00, $44, $44, $44, $44, $38 ; $75 u
    .byte $00, $00, $00, $44, $44, $28, $28, $10 ; $76 v
    .byte $00, $00, $00, $44, $44, $54, $54, $28 ; $77 w
    .byte $00, $00, $00, $44, $28, $10, $28, $44 ; $78 x
    .byte $00, $00, $00, $44, $28, $10, $10, $10 ; $79 y
    .byte $00, $00, $00, $7C, $08, $10, $20, $7C ; $7A z
    .byte $00, $18, $20, $20, $40, $20, $20, $18 ; $7B {
    .byte $00, $10, $10, $10, $00, $10, $10, $10 ; $7C |
    .byte $00, $30, $08, $08, $04, $08, $08, $30 ; $7D }
    .byte $00, $00, $20, $54, $08, $00, $00, $00 ; $7E ~
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $7F

    ; The rest of a block: not used.
    .byte $A3, $68, $61, $F2, $81, $4E, $61, $F3, $C2, $F4, $8B, $12, $00, $20, $03, $A3
    .byte $68, $61, $F2, $81, $52, $61, $F3, $C2, $F4, $8B, $03, $00, $D6, $81, $F8, $61
    .byte $07, $08, $61, $07, $08, $C9, $20, $04, $8D, $A2, $CA, $84, $1A, $61, $F3, $F4
    .byte $96, $19, $00, $05, $05, $96, $00, $19, $84, $0A, $84, $1E, $F3, $E3, $F4, $65
    .byte $84, $1A

;; The interpreter's part for the memory expansion, which the interpreter's start copies. The GROMs' image gets it from
;; Ti99PcodeInterpreter.asm.
InterpreterPart:
    .res $F7FC - InterpreterPart
    .dbyt 0
    .dbyt $FA69                    ; the last GROM's checksum
