;; DUP.SYS: ITS STORAGE
;;
;; The memory between DOS.SYS and DUP.SYS, none of it on the disk: the file manager's buffers and the program area below
;; MEMSAV_START, then what DUP.SYS keeps while it runs. Its options use some places for more than one thing.

    .res MEMSAV_START-*

;; The names an option works on, one after the other, each with the character that ended it: a comma, an end
;; of line or what comes after an option letter.
NAMES:
    .res NAMES_SIZE

;; The line of parameters or the answer the user typed.
LINE:
    .res LINE_SIZE

;; The buffer for copies that must leave the user's memory alone; also the VTOC's sector, a line of the directory, and
;; the start of the file <LOAD_FILE> loads.
COPY_BUFFER:
    .res COPY_BUFFER_SIZE
    .res 6

;; How many options there are, <OPTION_COUNT>.
OPTION_LIMIT:
    .res 1

;; Bit 7 set when BREAK was pressed or what the user typed was wrong.
INPUT_FAILED:
    .res 1

;; The drive to read, or the one an option is for.
SOURCE_DRIVE:
    .res 1

;; The tries left of a disk command, or the length of a typed answer.
COUNTER:
    .res 1

;; The status of the last read of a copy.
READ_STATUS:
    .res 1

;; Where the pass that isn't running of <DUPLICATE_DISK_OPTION> is: its DAUX1, DAUX2, MAP_PLACE, MAP_BITS and MAP_BYTE.
OTHER_PASS:
    .res PASS_SIZE

;; The offset of the IOCB to copy from.
SOURCE_IOCB:
    .res 1
MAP_BYTE = SOURCE_IOCB              ;; the VTOC map's byte being shifted through, for <NEXT_IN_MAP>

;; The offset of the IOCB to copy to.
DESTINATION_IOCB:
    .res 1
DESTINATION_DRIVE = DESTINATION_IOCB ;; the drive to write a disk's copy in

;; Where the second name starts in <NAMES>.
SECOND_NAME:
    .res 1
NAME_LENGTH = SECOND_NAME           ;; the length of the name <DELETE_OPTION> asks about

;; Where the next name goes in <NAMES>.
NAME_PLACE:
    .res 1
MAP_PLACE = NAME_PLACE              ;; the place of <MAP_BYTE> in the VTOC's map
LINES_READ = NAME_PLACE             ;; the files' lines <DELETE_OPTION> has read of the directory

;; Where the next parameter is in <LINE>.
LINE_PLACE:
    .res 1
MAP_BITS = LINE_PLACE               ;; the bits left in <MAP_BYTE>, with the current one
LINES_KEPT = LINE_PLACE             ;; the line <DELETE_OPTION> goes on from after it has deleted a file

;; The characters or digits a name or number can still have.
CHARACTERS_LEFT:
    .res 1

;; The copy buffer's size.
BUFFER_SIZE:
    .res 2
HEX_VALUE = BUFFER_SIZE             ;; the number <READ_ADDRESS> is reading, its high byte first (2 bytes)
DUPLICATE_LIMIT = BUFFER_SIZE       ;; the last address a sector fits at in <DUPLICATE_DISK_OPTION>'s buffer (2 bytes)

;; The start of <DUPLICATE_DISK_OPTION>'s buffer.
BUFFER_START:
    .res 2
ROUNDED_SIZE = BUFFER_START         ;; the buffer size <CHOOSE_BUFFER> is counting up (2 bytes)

;; The size of the disk's sectors, 128 or 256. For 128, bit 7 of the low byte is set.
SECTOR_SIZE:
    .res 2

;; Nonzero once <SWAP_COPY> has read all of the file.
FILE_ENDED:
    .res 1

;; Nonzero once <SWAP_COPY> has started the new file.
FILE_STARTED:
    .res 1
TWO_DRIVES = FILE_STARTED           ;; $FF when <DUPLICATE_DISK_OPTION> has a drive for each disk
