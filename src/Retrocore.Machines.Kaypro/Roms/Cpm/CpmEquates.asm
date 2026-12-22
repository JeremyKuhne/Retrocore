; retrocore: style=strict
;; CP/M 2.2: what the command processor, the BDOS and the BIOS share
;;
;; Page zero, where a program finds CP/M; the BDOS's functions; the file control block; and where the three parts lie.
;; A CP/M system is built for one memory size: <CCP_BASE> moves all three together. The names are Retrocore's; the
;; functions' follow the CP/M manual's (CPM22OSM).

.include <ascii.inc>

; Where CP/M's parts lie, for the Kaypro II's 64K system. Another machine's build defines CCP_BASE itself.

.ifndef CCP_BASE
;; Where the command processor (CCP) starts, the highest address a program can use if it lets go of the CCP.
;; Also: ccploc (DRICPM22), tranm (DRICPM22)
CCP_BASE = $E400
.endif

;; The command processor's size.
CCP_SIZE = $0800

;; The BDOS's size.
BDOS_SIZE = $0E00

;; Where the BDOS starts: its serial number, then its entry.
;; Also: bdosl (DRICPM22), base (DRICPM22)
BDOS_BASE = CCP_BASE + CCP_SIZE

;; The BDOS's entry, which the jump at <BdosJump> goes to.
BDOS_ENTRY = BDOS_BASE + SERIAL_NUMBER_SIZE

;; Where the machine's BIOS starts, with its jump table.
;; Also: bios (DRICPM22)
BIOS_BASE = BDOS_BASE + BDOS_SIZE

;; The serial number's size. The CCP and the BDOS each hold it, and the CCP refuses to load a program when they differ.
SERIAL_NUMBER_SIZE = 6

; Page zero.

;; The jump to the BIOS's warm boot. A program ends by jumping here, and finds the BIOS by the address it holds.
;; Also: reboot (DRICPM22)
WarmBootJump = $0000

;; The IOBYTE: which device each of CP/M's logical devices is, two bits each: the console in bits 0-1, the reader in
;; 2-3, the punch in 4-5 and the printer (LST) in 6-7.
;; Also: ioloc (DRICPM22)
IoByte = $0003

;; The drive the CCP is on, in bits 0-3, and the user number, in bits 4-7.
;; Also: diska (DRICPM22)
CurrentDisk = $0004

;; The jump to the BDOS's entry. A program calls here with the function in C and its parameter in DE; the address the
;; jump holds is also the end of the memory a program may use.
;; Also: bdos (DRICPM22)
BdosJump = $0005

;; The file control block the CCP makes of a command's first argument, with the second's name 16 bytes on. DRI's CCP
;; calls it fcb, and its BDOS tfcb.
DefaultFcb = $005C

;; The 128-byte buffer that records are read to until a program sets another, where the CCP leaves the command's tail.
;; DRI's CCP calls it buff, and its BDOS tbuff.
DefaultBuffer = $0080

;; Where programs load and start, the transient program area.
;; Also: tran (DRICPM22)
ProgramBase = $0100

; Files.

;; The size of a record, which every read and write moves.
;; Also: recsiz (DRICPM22)
RECORD_SIZE = 128

;; The first byte of a directory entry that is free.
;; Also: empty (DRICPM22)
EMPTY_ENTRY = $E5

;; What the BDOS returns in A when a file or an entry isn't found.
NOT_FOUND = $FF

;; The file control block, FCB: how a program names a file, and the BDOS keeps its place in it. The first 32 bytes are
;; also what an entry of the directory holds, with the user number in place of the drive.
;;
;; An entry covers an extent: up to 128 records, 16K, for each extent number (a disk with large blocks puts several
;; extents in one entry). A longer file has an entry for each.
.struct FileControlBlock
    ;; In a program's FCB, the drive: 0 for the current one, 1 for A: and so on. In the directory, the user number.
    DRIVE .byte
    ;; The name, padded with spaces. The characters' high bits are attributes, which searches ignore.
    NAME .res 8
    ;; The type, padded with spaces. The high bit of the first character marks a read-only file, and of the second a
    ;; system file, which DIR doesn't list.
    TYPE .res 3
    ;; The extent number, 0 to 31.
    ;; Also: extnum (DRICPM22)
    EXTENT .byte
    ;; Reserved. Digital Research's source calls it the unfilled bytes, but nothing counts any.
    ;; Also: ubytes (DRICPM22)
    RESERVED .byte
    ;; The module: how many times 32 extents come before this one. In an open file's FCB, bit 7 is set while the
    ;; directory entry needs no update.
    ;; Also: modnum (DRICPM22)
    MODULE .byte
    ;; The records in this extent, 0 to 128.
    ;; Also: reccnt (DRICPM22)
    RECORD_COUNT .byte
    ;; The disk map: the file's blocks, 16 one-byte numbers, or 8 two-byte ones on a disk of more than 256 blocks. 0 is
    ;; none.
    ;; Also: dskmap (DRICPM22)
    DISK_MAP .res 16
    ;; The record in the extent that the next sequential read or write is of.
    ;; Also: nxtrec (DRICPM22)
    CURRENT_RECORD .byte
    ;; The record in the file that a random read or write is of: two bytes, then one that is 0 but for an overflow.
    ;; Also: ranrec (DRICPM22)
    RANDOM_RECORD .res 3
.endstruct

;; The byte of an FCB whose high bit marks a read-only file. The CCP and the BDOS both define it in DRI's source, as
;; rofile.
READ_ONLY_ATTRIBUTE = FileControlBlock::TYPE

;; The byte of an FCB whose high bit marks a system file.
;; Also: sysfile (DRICPM22), invis (DRICPM22)
SYSTEM_ATTRIBUTE = FileControlBlock::TYPE + 1

;; The size of a directory entry, which is the FCB up to its current record.
;; Also: fcblen (DRICPM22)
ENTRY_SIZE = FileControlBlock::CURRENT_RECORD

;; The length of a file's name and type together.
FILE_NAME_SIZE = FileControlBlock::EXTENT - FileControlBlock::NAME

;; The BDOS's functions: what a program puts in C before it calls <BdosJump>, with a parameter in DE (or E for a byte).
;; Results come back in A, or HL for an address.
.enum BdosFunction
    SYSTEM_RESET ;; Warm boots.
    ;; Waits for a character and echoes it.
    ;; Also: rcharf (DRICPM22)
    CONSOLE_INPUT
    ;; Writes E to the console.
    ;; Also: pcharf (DRICPM22)
    CONSOLE_OUTPUT
    READER_INPUT ;; Reads a character from the reader.
    PUNCH_OUTPUT ;; Writes E to the punch.
    LIST_OUTPUT ;; Writes E to the printer.
    DIRECT_CONSOLE_IO ;; Reads (E = $FF) or writes the console with no echo and no control keys.
    GET_IO_BYTE ;; Returns <IoByte>.
    SET_IO_BYTE ;; Sets <IoByte> to E.
    ;; Prints the text at DE up to a dollar sign.
    ;; Also: pbuff (DRICPM22)
    PRINT_STRING
    ;; Reads an edited line into the buffer at DE.
    ;; Also: rbuff (DRICPM22)
    READ_CONSOLE_BUFFER
    ;; Returns 1 when a key is waiting.
    ;; Also: breakf (DRICPM22)
    GET_CONSOLE_STATUS
    ;; Returns the version, $22. In CP/M 1 it lifted the disk's head, for which the CCP's source still names it.
    ;; Also: liftf (DRICPM22)
    RETURN_VERSION_NUMBER
    ;; Forgets every disk's state and selects A:.
    ;; Also: initf (DRICPM22)
    RESET_DISK_SYSTEM
    ;; Selects drive E, 0 for A:.
    ;; Also: self (DRICPM22)
    SELECT_DISK
    ;; Opens a file.
    ;; Also: openf (DRICPM22)
    OPEN_FILE
    ;; Closes a file, writing its directory entry.
    ;; Also: closef (DRICPM22)
    CLOSE_FILE
    ;; Finds the first directory entry that matches.
    ;; Also: searf (DRICPM22)
    SEARCH_FOR_FIRST
    ;; Finds the next one.
    ;; Also: searnf (DRICPM22)
    SEARCH_FOR_NEXT
    ;; Deletes every file that matches.
    ;; Also: delf (DRICPM22)
    DELETE_FILE
    ;; Reads the next record.
    ;; Also: dreadf (DRICPM22)
    READ_SEQUENTIAL
    ;; Writes the next record.
    ;; Also: dwritf (DRICPM22)
    WRITE_SEQUENTIAL
    ;; Creates a file and opens it.
    ;; Also: makef (DRICPM22)
    MAKE_FILE
    ;; Renames a file.
    ;; Also: renf (DRICPM22)
    RENAME_FILE
    ;; Returns a bit for each drive that is logged in.
    ;; Also: logf (DRICPM22)
    RETURN_LOGIN_VECTOR
    ;; Returns the current drive.
    ;; Also: cself (DRICPM22)
    RETURN_CURRENT_DISK
    ;; Sets where records are read to and written from.
    ;; Also: dmaf (DRICPM22)
    SET_DMA_ADDRESS
    GET_ALLOCATION_ADDRESS ;; Returns the address of the drive's allocation bits.
    WRITE_PROTECT_DISK ;; Makes the drive read-only until a warm boot.
    GET_READ_ONLY_VECTOR ;; Returns a bit for each read-only drive.
    SET_FILE_ATTRIBUTES ;; Copies the name's high bits to the directory.
    GET_DISK_PARAMETERS ;; Returns the address of the drive's parameter block.
    ;; Sets the user number to E, or returns it when E is $FF.
    ;; Also: userf (DRICPM22)
    SET_USER_CODE
    READ_RANDOM ;; Reads the record the FCB's random record names.
    WRITE_RANDOM ;; Writes it.
    COMPUTE_FILE_SIZE ;; Sets the random record to the record after the file's last.
    SET_RANDOM_RECORD ;; Sets the random record to the sequential one.
    RESET_DRIVE ;; Logs out each drive that has a bit in DE.
    ;; Writes a random record, filling a new block with zeros first. 38 and 39 do nothing.
    WRITE_RANDOM_ZERO_FILL = 40
.endenum
