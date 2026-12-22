; retrocore: style=strict
; A directory's blocks and entries, and the stages of a catalog's lines.

;; Reading a directory as catalog lines, for `CATALOG` and for `INPUT#` from a directory opened as a file.
;;
;; A directory is a file of 512-byte blocks: each starts with two link words, to the blocks before and after it, then
;; 13 entries of 39 bytes; the first block's first entry is the directory's header. The catalog's control block
;; counts the stage it has reached in <FileControlBlock::FLAGS> and the lines in <FileControlBlock::RECORD_NUMBER>, and,
;; for a volume, keeps the volume's blocks in <FileControlBlock::RECORD_LENGTH> and those used in
;; <FileControlBlock::BLOCKS_USED>.
.scope Directory

;; Where each read of the directory goes, in the name buffer.
;; Also: CTPL (BB13)
EntryBuffer = NameBuffer

;; The column <WriteTwoDigits> writes from, kept in <EntryBuffer>'s third byte while the line is made.
DigitColumn = EntryBuffer+2

;; The size of a block's two link words.
BLOCK_LINKS = 4

;; The low byte of the control block's offset at a block's last byte, after its links and 13 entries.
BLOCK_LAST_BYTE = $FF

;; The bits of an entry's first byte that hold the name's length; the storage type is in the others.
NAME_LENGTH_MASK = $0F

;; The length of a catalog line, which a 0 ends.
LINE_LENGTH = 69

;; The length of a date as <WriteDate> writes it, MM/DD/YY.
DATE_LENGTH = 8

;; The length of each name in <TypeNames>.
TYPE_NAME_LENGTH = 6

;; The count of names in <TypeNames>: the SOS file types from 0 to 21, or to 15 before 1.2 and 17 in 1.2.
.if VERSION < 120
TYPE_NAME_COUNT = 16
.elseif VERSION = 120
TYPE_NAME_COUNT = 18
.else
TYPE_NAME_COUNT = 22
.endif

;; The catalog's control block's index from <FileControlBlocks>: <CatalogControlBlock>, after the ten files'.
CATALOG_INDEX = FILE_CONTROL_BLOCK_SIZE*FILE_COUNT

;; The stage that makes the directory's name line.
STAGE_NAME = 0

;; The stage that makes the blank line after it.
STAGE_BLANK = 1

;; The stage that makes the headings.
STAGE_HEADINGS = 2

;; The stage that makes the files' lines.
STAGE_FILES = 3

;; The stage that makes a volume's summary line.
STAGE_SUMMARY = 4

;; The last stage, whose line is never printed.
STAGE_END = 5

;; The stage the catalog is done at.
STAGE_DONE = 6

;; A directory's file entry.
.struct FileEntry
    ;; The storage type in the high four bits, the name's length in the low four; 0 for a deleted entry.
    STORAGE_AND_NAME_LENGTH .byte
    NAME .res 15                            ;; The name.
    FILE_TYPE .byte                         ;; The file type.
    KEY_POINTER .word                       ;; The file's key block.
    BLOCKS_USED .word                       ;; The blocks the file takes.
    END_OF_FILE .res 3                      ;; The end of file, low byte first.
    CREATED_DATE .word                      ;; The date it was created.
    CREATED_TIME .word                      ;; The time it was created: the minute, then the hour.
    VERSION .byte                           ;; The version of SOS that made it.
    MINIMUM_VERSION .byte                   ;; The lowest version that can read it.
    ACCESS .byte                            ;; Its access: read, write, rename and destroy.
    AUXILIARY_TYPE .word                    ;; Its auxiliary type: a data file's record length.
    MODIFIED_DATE .word                     ;; The date it was last changed.
    MODIFIED_TIME .word                     ;; The time it was last changed.
    HEADER_POINTER .word                    ;; The block of its directory's header.
.endstruct
.assert .sizeof(FileEntry) = 39, "A directory's entries are 39 bytes."

;; A directory's header, its first entry.
.struct HeaderEntry
    ;; The storage type in the high four bits, the name's length in the low four.
    STORAGE_AND_NAME_LENGTH .byte
    NAME .res 15                            ;; The directory's name.
    RESERVED .res 8                         ;; Not used.
    CREATED_DATE .word                      ;; The date it was created.
    CREATED_TIME .word                      ;; The time it was created.
    VERSION .byte                           ;; The version of SOS that made it.
    MINIMUM_VERSION .byte                   ;; The lowest version that can read it.
    ACCESS .byte                            ;; Its access.
    ENTRY_LENGTH .byte                      ;; The length of its entries, which the catalog takes as 39.
    ENTRIES_PER_BLOCK .byte                 ;; The entries in each block, which the catalog takes as 13.
    FILE_COUNT .word                        ;; The files in it.
    BIT_MAP_POINTER .word                   ;; A volume's: the block of its bit map.
    TOTAL_BLOCKS .word                      ;; A volume's: its blocks.
.endstruct
.assert .sizeof(HeaderEntry) = 39, "A directory's header is an entry's size."

;; What the catalog's first read takes: the first block's links and the header.
.struct FirstRead
    LINKS .res BLOCK_LINKS                  ;; The blocks before and after.
    HEADER .tag HeaderEntry                 ;; The directory's header.
.endstruct

.endscope
