; retrocore: style=strict

;; The memory disk of an MSX2+ and after: files in 32K of RAM behind the ROMs, as the device `MEM:`.
;;
;; The RAM is in pages 0 and 1 of a slot, which <MeminiStatement> looks for, or in a turbo R always of slot 3-0. It has
;; a word with its end's address; from $0080 on a byte for each block, the number of the file's next one, $FF after the
;; last or 0 for a free block; from $0100 on 32 directory entries of 16 bytes, as <RamFile> has them; and from $0300 on
;; the blocks, 256 bytes each, from 1.

;; Runs the main ROM's calls for a device it doesn't know, for `MEM:`.
;; In: A = $FF to check the name in <StatementName>; otherwise twice the number of one of <MemoryDiskFunctions>, with
;;   DE, HL, BC as it takes them
;; Out: carry = set if the name isn't this disk's, zero = set if it is; otherwise what the function gives
.proc MemoryDevice
    EI
    INC A
    JR NZ,RunFunction
    CALL CheckDeviceName
    RET Z
    SCF
    RET
    RunFunction:
    PUSH HL
    LD HL,MemoryDiskFunctions - 1
    ADD A,L
    LD L,A
    JR NC,HaveEntry
    INC H
    HaveEntry:
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX [SP],HL
    RET                                 ; goes on at the function
.endproc

;; What a file does on the disk. Random access isn't one of them, and reports <ERROR_BAD_FILE_MODE>.
MemoryDiskFunctions:
    .word OpenMemoryFile
    .word CloseMemoryFile
    .word GetMemoryEof::WrongMode
    .word WriteMemoryFile
    .word ReadMemoryFile
    .word GetMemoryLoc
    .word GetMemoryLof
    .word GetMemoryEof
    .word GetMemoryFree
    .word PutBackMemoryByte

;; Runs `CALL MEMINI`: makes an empty memory disk of a size, or of the largest one, and takes it away for a small size.
;; In: HL = the text
;; Errors: a number from -32768 to -1, no RAM for it, or bit 5 of <MemoryDiskFlags> is set: illegal function call; one
;;   out of an integer's range: overflow; an open file: file still open
.proc MeminiStatement
    DEC HL
    RST $10
    LD DE,$7FFF
    JR Z,Make
    RST $08
    .byte '('
    CALL EvaluateInteger

    ; The number is the last address, up to 32767.
    JP M,IllegalFunctionCall
    RST $08
    .byte ')'
    RET NZ
    Make:
    PUSH HL
    PUSH DE
    LD A,[MemoryDiskFlags]
    AND A
    JR Z,FindRam
    BIT 5,A
    JR NZ,Illegal
    JR HaveRam

    ; Look in all the slots for RAM in the pages 0 and 1: 16 bytes of each of their 32K have to keep what is written.
    FindRam:
    .if MODEL = MODEL_FSA1WX
    LD HL,ExpandedSlots
    LD BC,4<<8 | 0
    XOR A
    NextSlot:
    AND %11
    OR [HL]
    NextSecondary:
    PUSH BC
    PUSH HL
    LD H,C
    NextKilobyte:
    LD L,16

    ; Write the byte turned over, read it back, and restore it.
    NextByte:
    PUSH AF
    CALL ReadAnySlot
    CPL
    LD E,A
    POP AF
    PUSH DE
    PUSH AF
    CALL WriteAnySlot
    POP AF
    POP DE
    PUSH AF
    PUSH DE
    CALL ReadAnySlot
    POP BC
    LD B,A
    LD A,C
    CPL
    LD E,A
    POP AF
    PUSH AF
    PUSH BC
    CALL WriteAnySlot
    POP BC
    LD A,C
    CP B
    JR NZ,NotRam
    POP AF
    DEC L
    JR NZ,NextByte
    INC H
    INC H
    INC H
    INC H
    JP P,NextKilobyte
    POP HL
    POP HL
    .else
    LD A,$83                            ; slot 3-0
    .endif
    LD [MemoryDiskFlags],A
    JR HaveRam
    .if MODEL = MODEL_FSA1WX
    NotRam:
    POP AF
    POP HL
    POP BC
    AND A
    JP P,SlotDone
    ADD A,4
    CP $90
    JR C,NextSecondary
    SlotDone:
    INC HL
    INC A
    DJNZ NextSlot
    .endif
    Illegal:
    JP IllegalFunctionCall

    ; No file of the disk before may be open.
    HaveRam:
    BIT 6,A
    JR Z,MakeDisk
    LD IX,RAM_DIRECTORY
    LD B,RAM_DISK_FILES
    CheckNextFile:
    CALL ReadMemoryFileEntry
    LD A,[RamFile+RAM_FILE_OPEN]
    AND A
    JP NZ,RequireClosedFile::StillOpen
    LD DE,RAM_FILE_ENTRY
    ADD IX,DE
    DJNZ CheckNextFile

    ; The first $300 bytes aren't for files. H = the blocks: what is left of the last one doesn't count.
    MakeDisk:
    POP HL
    XOR A
    LD DE,$03FF
    SBC HL,DE
    JR C,TakeAway
    INC H
    PUSH HL

    ; Of the 128 bytes for blocks, all get $FF, and then those of the disk's own blocks 0.
    LD B,128
    LD C,A
    DEC A
    NextLink:
    INC C
    CALL WriteMemoryLink
    DJNZ NextLink
    LD B,H
    XOR A
    LD C,A
    NextFreeLink:
    INC C
    CALL WriteMemoryLink
    DJNZ NextFreeLink

    ; Empty the directory.
    LD HL,RamFile
    LD DE,RamFile + 1
    LD C,RAM_FILE_ENTRY - 1
    LD [HL],B
    LDIR
    LD IX,RAM_DIRECTORY
    LD B,RAM_DISK_FILES
    ClearNextFile:
    CALL WriteMemoryFileEntry
    LD DE,RAM_FILE_ENTRY
    ADD IX,DE
    DJNZ ClearNextFile
    LD HL,MemoryDiskFlags
    SET 6,[HL]                          ; <MEMORY_DISK_READY>
    POP HL
    LD L,B
    PUSH HL
    CALL PrintInteger
    CALL PrintInlineText
    .byte " bytes allocated", $0D, $0A
    .byte 0

    ; The disk's first word is where it ends.
    POP HL
    INC H
    INC H
    INC H
    LD [LineWork],HL
    LD HL,LineWork
    LD DE,0
    LD BC,2
    CALL CopyWithRam
    POP HL
    RET
    TakeAway:
    XOR A
    LD [MemoryDiskFlags],A
    CALL PrintInlineText
    .byte "No RAM disk", $0D, $0A
    .byte 0
    POP HL
    RET
.endproc

;; Runs `CALL MFILES`: lists the memory disk's files, and shows the bytes free.
;; In: HL = the text
;; Errors: no files: file not found; no memory disk: RAM disk offline
.proc MfilesStatement
    CALL RequireMemoryDisk
    CALL StartNewLine
    PUSH HL
    LD IX,RAM_DIRECTORY
    LD BC,RAM_DISK_FILES << 8 | 0       ; C counts the files
    NextFile:
    CALL ReadMemoryFileEntry
    LD HL,RamFile
    LD A,[HL]
    AND A
    JR Z,EntryDone
    INC C
    PUSH IX
    PUSH BC
    LD B,8
    CALL PrintBytes
    LD A,[HL]
    CP ' '
    JR Z,HaveSeparator
    LD A,'.'
    HaveSeparator:
    RST $18
    LD B,3
    CALL PrintBytes

    ; Go to a new line if another name, of 12 columns, has no room.
    LD A,[LineLength]
    LD B,A
    LD A,[ScreenColumn]
    AND A
    JR Z,FileDone
    ADD A,12
    CP B
    JR NC,NoRoom
    LD A,' '
    RST $18
    NoRoom:
    CALL NC,StartNewLine
    FileDone:
    POP BC
    POP IX
    EntryDone:
    LD DE,RAM_FILE_ENTRY
    ADD IX,DE
    DJNZ NextFile
    LD A,C
    OR A
    JP Z,FileNotFoundError
    CALL StartNewLine
    CALL GetMemoryFree
    CALL PrintInteger
    CALL PrintInlineText
    .byte " bytes free", $0D, $0A
    .byte 0
    POP HL
    RET
.endproc

;; Prints characters.
;; In: HL = their address, B = how many
;; Out: HL = the address after them, B = 0
;; Keeps: C, DE
.proc PrintBytes
    LD A,[HL]
    INC HL
    RST $18
    DJNZ PrintBytes
    RET
.endproc

;; Prints the text after the call, up to a 0.
;; Out: A = 0
;; Keeps: BC, DE, HL
.proc PrintInlineText
    EX [SP],HL
    LD A,[HL]
    INC HL
    EX [SP],HL
    AND A
    RET Z
    RST $18
    JR PrintInlineText
.endproc

;; `LOC` for a file of the memory disk: the bytes read or written.
;; In: HL = the file's block
;; Out: Accumulator = the number
.proc GetMemoryLoc
    PUSH HL
    POP IY
    LD H,[IY + FILE_BLOCKS]
    LD L,[IY + FILE_OFFSET]
    JR GetMemoryFree::ReturnInteger
.endproc

;; `LOF` for a file of the memory disk: its size.
;; In: HL = the file's block
;; Out: Accumulator = the number
.proc GetMemoryLof
    CALL LoadOpenFile
    PUSH HL
    POP IY
    LD A,[HL]
    CP FILE_INPUT
    LD HL,[RamFile + RAM_FILE_SIZE]
    JR Z,GetMemoryFree::ReturnInteger

    ; While a file is written, the last block's bytes aren't in the directory yet.
    LD L,[IY + FILE_OFFSET]
    JR GetMemoryFree::ReturnInteger
.endproc

;; `EOF` for a file of the memory disk: -1 at the end, and 0 before it.
;; In: HL = the file's block
;; Out: Accumulator = the number
;; Errors: it isn't open for input: bad file mode
.proc GetMemoryEof
    LD A,[HL]
    CP FILE_INPUT
    ;; Random access goes on here too, with zero clear.
    WrongMode:
    LD E,ERROR_BAD_FILE_MODE
    JP NZ,RequireMemoryDisk::CloseAndReport
    PUSH HL
    POP IY
    CALL LoadOpenFile
    LD L,[IY + FILE_OFFSET]
    LD H,[IY + FILE_BLOCKS]
    LD DE,[RamFile + RAM_FILE_SIZE]
    RST $20
    LD HL,-1 & $FFFF
    JR NC,GetMemoryFree::ReturnInteger
    INC HL
    JR GetMemoryFree::ReturnInteger
.endproc

;; `FPOS` for the memory disk: the bytes free.
;; Out: Accumulator = the number, HL = the number
.proc GetMemoryFree
    LD BC,RAM_DISK_BLOCKS << 8 | 1
    LD HL,0
    NextBlock:
    CALL ReadMemoryLink
    JR NZ,NotFree
    INC H
    NotFree:
    INC C
    DJNZ NextBlock
    ;; Puts an integer into the <Accumulator>.
    ;; In: HL = the number
    ReturnInteger:
    LD [Accumulator + 2],HL
    LD A,2
    LD [ValueType],A
    RET
.endproc

;; Runs `CALL MKILL`: deletes a file of the memory disk.
;; In: HL = the text
;; Errors: no such file: file not found; it's open: file still open
.proc MkillStatement
    CALL ParseMemoryName
    RST $08
    .byte ')'
    CALL RequireClosedFile
.endproc

;; Deletes the file in <RamFile>, and frees its blocks.
;; In: A = 0, IX = its directory entry
;; Keeps: DE, HL
.proc DeleteMemoryFile
    LD [RamFile],A
    CALL WriteMemoryFileEntry
    LD A,[RamFile + RAM_FILE_FIRST]
    AND A
    RET Z
    NextBlock:
    LD C,A
    CALL ReadMemoryLink
    PUSH AF
    XOR A
    CALL WriteMemoryLink
    POP AF
    CP RAM_LAST_BLOCK
    JR NZ,NextBlock
    RET
.endproc

;; Reads "(" and the name of a file of the memory disk.
;; In: HL = the text
;; Out: FileName = the name, HL = the text after it
;; Errors: no memory disk: RAM disk offline; another device: bad file name
.proc ParseMemoryName
    RST $08
    .byte '('
    CALL RequireMemoryDisk
    ;; Reads the name alone.
    ParseName:
    CALL ParseFileName
    RET Z
    LD A,D
    CP $FC                              ; the devices of BASIC itself
    JR NC,BadName
    CP 9                                ; the disk drives
    JR C,BadName
    PUSH HL
    CALL CheckDeviceName
    POP HL
    RET Z
    BadName:
    JP BadFileNameError
.endproc

;; Checks if <StatementName> is `MEM` or `MEM0`.
;; Out: zero = set if it is
;; Keeps: BC
.proc CheckDeviceName
    LD HL,StatementName
    LD DE,MemoryDeviceName
    NextCharacter:
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    INC HL
    INC DE
    OR A
    JR NZ,NextCharacter
    RET

    ; At the "0" of the name here, the other one may end too.
    Different:
    SUB '0'
    RET NZ
    OR [HL]
    RET
.endproc

;; The device's name.
MemoryDeviceName:
    .asciiz "MEM0"

;; Runs `CALL MNAME`: renames a file of the memory disk.
;; In: HL = the text
;; Errors: no such file: file not found; it's open: file still open; the new name exists: file already exists
.proc MnameStatement
    CALL ParseMemoryName
    CALL RequireClosedFile
    PUSH IX
    RST $08
    .byte 'A'
    RST $08
    .byte 'S'
    CALL ParseMemoryName::ParseName
    RST $08
    .byte ')'
    CALL FindMemoryFile
    LD E,ERROR_FILE_ALREADY_EXISTS
    JP Z,RequireMemoryDisk::CloseAndReport
    POP IX
    CALL ReadMemoryFileEntry
    StoreName:
    PUSH HL
    LD DE,RamFile
    LD HL,FileName
    LD BC,8+3
    LDIR
    POP HL
    JR OpenMemoryFile::StoreEntry
.endproc

;; Opens a file of the memory disk.
;; In: HL = the file's block, E = the mode, FileName = the name
;; Errors: it's open: file already open; random access: sequential I/O only; no such file: file not found; all of the
;;   directory is used: too many files; no memory disk: RAM disk offline
.proc OpenMemoryFile
    CALL RequireMemoryDisk
    CALL FindMemoryFile

    ; Zero is set if the file exists, and A isn't 0 if it is open.
    PUSH AF
    LD A,E
    CP FILE_RANDOM
    JP Z,SequentialOnlyError
    CP FILE_OUTPUT
    JR Z,Output
    CP FILE_APPEND
    JR Z,Append
    POP AF
    JR NZ,CheckFound
    OR A
    JR NZ,CheckOpen
    CALL InitializeFileBlock
    ;; Writes the directory entry of an open file: <RAM_FILE_OPEN> gets $FF.
    ;; In: A = 0, IX = the entry
    MarkOpen:
    DEC A
    LD [RamFile + RAM_FILE_OPEN],A
    StoreEntry:
    JP WriteMemoryFileEntry

    ; An older file of the name is deleted.
    Output:
    POP AF
    JR NZ,FindEntry
    OR A
    JR NZ,CheckOpen
    CALL DeleteMemoryFile

    ; Find an unused entry of the directory.
    FindEntry:
    LD IX,RAM_DIRECTORY
    LD B,RAM_DISK_FILES
    NextEntry:
    CALL ReadMemoryFileEntry
    LD A,[RamFile]
    AND A
    JR Z,HaveEntry
    LD DE,RAM_FILE_ENTRY
    ADD IX,DE
    DJNZ NextEntry
    LD E,ERROR_TOO_MANY_FILES
    JP RequireMemoryDisk::CloseAndReport
    HaveEntry:
    LD E,FILE_OUTPUT
    CALL InitializeFileBlock
    LD HL,RamFile
    LD B,RAM_FILE_ENTRY
    ClearNext:
    LD [HL],A
    INC HL
    DJNZ ClearNext
    DEC A
    LD [RamFile + RAM_FILE_OPEN],A
    JP MnameStatement::StoreName
    Append:
    POP AF
    CheckFound:
    JP NZ,FileNotFoundError
    OR A
    CheckOpen:
    JP NZ,FileAlreadyOpenError
    CALL InitializeFileBlock

    ; Go on after the last byte, in the last block.
    LD HL,[RamFile + RAM_FILE_SIZE]
    LD [IY + FILE_BLOCKS],H
    LD [IY + FILE_OFFSET],L
    LD L,A
    LD [RamFile + RAM_FILE_SIZE],HL
    CALL MarkOpen
    LD A,[RamFile + RAM_FILE_FIRST]
    AND A
    RET Z
    LD A,[RamFile + RAM_FILE_LAST]
    LD [IY + FILE_BLOCK],A
    JP ReadMemoryBlock
.endproc

;; Closes a file of the memory disk, and writes the rest of an output file.
;; In: HL = the file's block
.proc CloseMemoryFile
    CALL LoadOpenFile
    XOR A
    LD [RamFile + RAM_FILE_OPEN],A
    CALL WriteMemoryFileEntry
    LD A,[HL]
    CP FILE_INPUT
    RET Z
    PUSH HL
    POP IY
    LD A,[IY + FILE_OFFSET]
    AND A
    RET Z
    CALL WriteMemoryBlock
    LD HL,[RamFile + RAM_FILE_SIZE]
    LD L,[IY + FILE_OFFSET]
    LD [RamFile + RAM_FILE_SIZE],HL
    JR WriteMemoryFile::StoreEntry
.endproc

;; Writes a byte to a file of the memory disk.
;; In: HL = the file's block, C = the byte
;; Errors: no block is free: RAM disk full
.proc WriteMemoryFile
    PUSH HL
    POP IY
    LD A,[IY + FILE_OFFSET]
    AND A
    JR NZ,Store

    ; A new block is needed: the first free one, which the file's last, if it has one, then links to.
    PUSH HL
    PUSH BC
    CALL LoadOpenFile
    LD BC,RAM_DISK_BLOCKS << 8 | 1
    NextBlock:
    CALL ReadMemoryLink
    JR Z,HaveBlock
    INC C
    DJNZ NextBlock
    LD E,ERROR_DISK_FULL
    JP RequireMemoryDisk::CloseAndReport
    HaveBlock:
    LD A,[RamFile + RAM_FILE_FIRST]
    AND A
    LD A,C
    JR NZ,Link
    LD [RamFile + RAM_FILE_FIRST],A
    Link:
    LD C,[IY + FILE_BLOCK]
    CALL NZ,WriteMemoryLink
    LD [RamFile + RAM_FILE_LAST],A
    LD [IY + FILE_BLOCK],A
    LD C,A
    LD A,RAM_LAST_BLOCK
    CALL WriteMemoryLink
    CALL WriteMemoryFileEntry
    POP BC
    POP HL
    Store:
    LD DE,FILE_BUFFER
    ADD HL,DE
    LD E,[IY + FILE_OFFSET]
    ADD HL,DE
    LD [HL],C
    INC [IY + FILE_OFFSET]
    RET NZ

    ; The block is full.
    CALL WriteMemoryBlock
    INC [IY + FILE_BLOCKS]
    PUSH IY
    POP HL
    CALL LoadOpenFile
    LD HL,RamFile + RAM_FILE_SIZE + 1
    INC [HL]
    StoreEntry:
    JR WriteMemoryFileEntry
.endproc

;; Reads a byte from a file of the memory disk.
;; In: HL = the file's block
;; Out: A = the byte, carry = set at the end of the file
.proc ReadMemoryFile
    PUSH HL
    PUSH HL
    POP IY
    CALL LoadOpenFile
    LD L,[IY + FILE_OFFSET]
    LD H,[IY + FILE_BLOCKS]
    LD DE,[RamFile + RAM_FILE_SIZE]
    RST $20
    POP HL
    CCF
    RET C

    ; A byte that was put back comes before the buffer's.
    LD A,[IY + FILE_PUT_BACK]
    AND A
    LD [IY + FILE_PUT_BACK],0
    RET NZ
    LD A,[IY + FILE_OFFSET]
    AND A
    JR Z,ReadBlock
    LD BC,FILE_BUFFER
    ADD HL,BC
    LD C,A
    ADD HL,BC
    LD A,[HL]
    INC [IY + FILE_OFFSET]
    RET NZ
    INC [IY + FILE_BLOCKS]
    RET
    ReadBlock:
    LD A,[IY + FILE_BLOCK]
    AND A
    LD C,A
    LD A,[RamFile + RAM_FILE_FIRST]
    CALL NZ,ReadMemoryLink
    LD [IY + FILE_BLOCK],A
    CALL ReadMemoryBlock
    LD A,[IY + FILE_BUFFER]
    INC [IY + FILE_OFFSET]
    AND A
    RET
.endproc

;; Keeps a byte that was read, for the next time.
;; In: HL = the file's block, C = the byte
;; Keeps: AF, BC, DE, HL
.proc PutBackMemoryByte
    PUSH HL
    POP IY
    LD [IY + FILE_PUT_BACK],C
    RET
.endproc

;; Reads the directory entry of an open file.
;; In: HL = the file's block
;; Out: IX = the entry
;; Keeps: DE, HL
.proc LoadOpenFile
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP IX
    DEC HL
    DEC HL
.endproc

;; Reads a directory entry into <RamFile>.
;; In: IX = the entry
;; Keeps: BC, DE, HL, IX
.proc ReadMemoryFileEntry
    .byte $F6                           ; OR n: clears carry and skips the next byte
.endproc

;; Writes <RamFile> to a directory entry.
;; In: IX = the entry
;; Keeps: BC, DE, HL, IX
.proc WriteMemoryFileEntry
    SCF
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH IX
    POP HL
    LD DE,RamFile
    JR NC,Copy
    EX DE,HL
    Copy:
    LD BC,RAM_FILE_ENTRY
    JR WriteMemoryLink::CopyAndTest
.endproc

;; Reads a block's byte of the table.
;; In: C = the block
;; Out: A = the byte, zero = set for a free block
;; Keeps: BC, DE, HL
.proc ReadMemoryLink
    .byte $F6                           ; OR n: clears carry and skips the next byte
.endproc

;; Writes a block's byte of the table.
;; In: C = the block, A = the byte
;; Out: zero = set if it is 0
;; Keeps: A, BC, DE, HL
.proc WriteMemoryLink
    SCF
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD HL,RAM_LINKS
    LD B,0
    ADD HL,BC
    LD DE,RamLink
    POP AF
    JR NC,Copy
    EX DE,HL
    LD [HL],A
    Copy:
    LD BC,1
    ;; Copies BC bytes from HL to DE with <CopyWithRam>, and pops BC, DE and HL.
    ;; Out: A = <RamLink>, zero = set if it is 0
    CopyAndTest:
    CALL CopyWithRam
    POP BC
    POP DE
    POP HL
    LD A,[RamLink]
    AND A
    RET
.endproc

;; Finds a file of the memory disk.
;; In: FileName = the name, whose small letters become capitals
;; Out: zero = set if it was found, with IX = its directory entry, which is in <RamFile>, A = not 0 if the entry says
;;   that the file is open
;; Keeps: DE, HL
.proc FindMemoryFile
    PUSH HL
    PUSH DE
    LD DE,FileName
    LD B,8+3
    NextLetter:
    LD A,[DE]
    CP 'a'
    JR C,LetterDone
    CP 'z' + 1
    JR NC,LetterDone
    AND %11011111
    LD [DE],A
    LetterDone:
    INC DE
    DJNZ NextLetter
    LD IX,RAM_DIRECTORY
    LD C,RAM_DISK_FILES
    NextEntry:
    CALL ReadMemoryFileEntry
    LD HL,RamFile
    LD A,[HL]
    AND A
    JR NZ,CheckName
    Different:
    LD DE,RAM_FILE_ENTRY
    ADD IX,DE
    DEC C
    JR NZ,NextEntry
    INC C                               ; clears zero
    JR Finish
    CheckName:
    LD DE,FileName
    LD B,8+3
    Compare:
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    INC DE
    INC HL
    DJNZ Compare
    Finish:
    POP DE
    POP HL
    LD A,[RamFile + RAM_FILE_OPEN]
    RET
.endproc

;; Reads the current block of an open file into the file's buffer.
;; In: IY = the file's block
;; Keeps: IX, IY
.proc ReadMemoryBlock
    .byte $F6                           ; OR n: clears carry and skips the next byte
.endproc

;; Writes the file's buffer to its current block.
;; In: IY = the file's block
;; Keeps: IX, IY
.proc WriteMemoryBlock
    SCF
    PUSH AF
    PUSH IY
    POP HL
    LD BC,FILE_BUFFER
    ADD HL,BC
    LD E,0
    LD A,[IY + FILE_BLOCK]
    ADD A,2                             ; block 1 is at $0300
    LD D,A
    POP AF
    JR C,Copy
    EX DE,HL
    Copy:
    LD BC,$0100
.endproc

;; Copies bytes with the memory disk's slot in page 0 or 1.
;;
;; Page 3 gets the slot for a moment, to change its secondary slot by <SecondarySlotRegister>.
;; In: HL = from, DE = to, BC = how many; one of the two addresses is the disk's, below $8000
;; Out: HL, DE = the addresses after the bytes, BC = 0
;; Keeps: IX, IY
.proc CopyWithRam
    LD A,H
    AND A
    JP P,HaveAddress
    LD A,D
    HaveAddress:
    CP >$4000                           ; is it in page 0?
    EXX
    LD HL,SecondarySlotRegister
    LD A,[MemoryDiskFlags]
    LD D,A
    JR C,InPage0

    ; Page 1: the slot goes into pages 1 and 3, and then page 3 gets its own back.
    RRCA
    RRCA
    AND %11000000
    LD C,A
    RRCA
    RRCA
    RRCA
    RRCA
    OR C
    LD C,A
    IN A,[SlotSelect]
    LD B,A
    AND %00110011
    OR C
    LD E,A
    DI
    OUT [SlotSelect],A
    LD A,D
    AND %00001100
    LD D,A
    LD A,[HL]
    CPL
    LD C,A
    AND %11110011
    OR D
    LD [HL],A
    LD A,E
    AND %00111111
    LD D,A
    LD A,B
    AND %11000000
    OR D
    EI
    OUT [SlotSelect],A
    EXX
    LDIR

    ; And back.
    EXX
    LD A,E
    DI
    OUT [SlotSelect],A
    LD A,C
    LD [HL],A
    LD A,B
    EI
    OUT [SlotSelect],A
    EXX
    RET

    ; Page 0 is this ROM's own, so a routine in the main ROM goes on.
    InPage0:
    RRCA
    RRCA
    AND %11000000
    LD C,A
    LD A,D
    AND %00000011
    OR C
    LD C,A
    IN A,[SlotSelect]
    LD B,A
    AND %00111100
    OR C
    LD E,A
    LD A,D
    RRCA
    RRCA
    AND %00000011
    LD D,A
    LD A,E
    DI
    CALL Basic::CopyInPage0
    EI
    EXX
    RET
.endproc

;; Fills a file's block in, for a file that is at its start.
;; In: HL = the block, E = the mode, IX = the directory entry
;; Out: A = 0, IY = the block, CurrentFile = the block
;; Keeps: DE, HL, IX
.proc InitializeFileBlock
    PUSH HL
    POP IY
    PUSH IX
    POP BC
    LD [IY + FILE_ENTRY],C
    LD [IY + FILE_ENTRY + 1],B
    XOR A
    LD [IY + FILE_PUT_BACK],A
    LD [IY + FILE_BLOCKS],A
    LD [IY + FILE_OFFSET],A
    LD [CurrentFile],HL
    LD [HL],E
    RET
.endproc

;; Finds a file of the memory disk that isn't open.
;; In: FileName = the name
;; Out: A = 0, and the rest as <FindMemoryFile>
;; Keeps: DE, HL
;; Errors: no such file: file not found; it's open: file still open
.proc RequireClosedFile
    CALL FindMemoryFile
    JP NZ,FileNotFoundError
    AND A
    RET Z
    StillOpen:
    LD E,ERROR_FILE_STILL_OPEN
    JR RequireMemoryDisk::CloseAndReport
.endproc

;; Checks if there is a memory disk.
;; Keeps: BC, DE, HL
;; Errors: there is none: RAM disk offline
.proc RequireMemoryDisk
    LD A,[MemoryDiskFlags]
    BIT 6,A                             ; <MEMORY_DISK_READY>
    RET NZ
    LD E,ERROR_DISK_OFFLINE
    ;; Closes file 0, which `LOAD` and `SAVE` use, and reports an error.
    ;; In: E = the error
    CloseAndReport:
    XOR A
    LD [LoadFlags],A
    PUSH DE
    CALL CloseFile
    POP DE
    JP ReportError
.endproc

;; Finds the text of a memory disk's error. BASIC comes here through <HookShowError> with every error that it shows.
;; In: E = the error
;; Out: for one of these, E = 1 and HL = <LineBuffer>, which has the text after a 0; for another both stay
.proc FindMemoryDiskError
    LD BC,MemoryDiskErrors
    NextError:
    LD A,[BC]
    INC BC
    OR A
    RET Z
    SUB E
    JR Z,Found
    INC BC
    INC BC
    JR NextError
    Found:
    LD L,C
    LD H,B
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,LineBuffer
    PUSH HL
    LD [HL],A
    NextCharacter:
    INC DE
    INC HL
    LD A,[DE]
    LD [HL],A
    OR A
    JR NZ,NextCharacter
    POP HL
    LD E,1
    RET
.endproc

;; The errors, each followed by the address before its text. A 0 ends them.
MemoryDiskErrors:
    .byte ERROR_BAD_FILE_MODE
    .word BadFileModeText - 1
    .byte ERROR_FILE_STILL_OPEN
    .word FileStillOpenText - 1
    .byte ERROR_FILE_ALREADY_EXISTS
    .word FileAlreadyExistsText - 1
    .byte ERROR_DISK_FULL
    .word DiskFullText - 1
    .byte ERROR_TOO_MANY_FILES
    .word TooManyFilesText - 1
    .byte ERROR_DISK_OFFLINE
    .word DiskOfflineText - 1
    .byte 0

;; For <ERROR_BAD_FILE_MODE>.
BadFileModeText:
    .byte "Bad file mode", 0

;; For <ERROR_FILE_STILL_OPEN>.
FileStillOpenText:
    .byte "File still open", 0

;; For <ERROR_FILE_ALREADY_EXISTS>.
FileAlreadyExistsText:
    .byte "File already exists", 0

;; For <ERROR_DISK_FULL>.
DiskFullText:
    .byte "RAM disk full", 0

;; For <ERROR_TOO_MANY_FILES>.
TooManyFilesText:
    .byte "Too many files", 0

;; For <ERROR_DISK_OFFLINE>.
DiskOfflineText:
    .byte "RAM disk offline", 0
