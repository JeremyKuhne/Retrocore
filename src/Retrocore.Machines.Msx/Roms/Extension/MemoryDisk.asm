; retrocore: style=strict

;; The memory disk: files in the RAM below BASIC's, as the device `MEM:`.
;;
;; The RAM behind this ROM and the main one has it: the memory mapper brings its segments into page 1 one at a time,
;; while the routine that copies is in page 0. The segments come in the order 3, 2, 4, 5, 6, 7.
;;
;; The disk has blocks of 256 bytes. From 256 on it has a table with a word for each block, from 1: 0 for a free one,
;; $FFFF for a file's last one, and otherwise the file's next block. From $1100 on follow 64 directory entries of 32
;; bytes, and from $1900 on the blocks. An entry goes through <MemoryFile>, and a word of the table through
;; <MemoryLink>.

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
    PUSH AF
    CALL RequireMemoryDisk
    POP AF

    ; The mapper's page 1 gets its segment back at the end.
    LD IX,CopyWithMemory::RestorePage1
    PUSH IX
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

;; The RAM's slot, 3-2, as <ReadSlot> takes it.
MemorySlot:
    .byte $8B

;; The segments that the disk may have.
MemorySegments:
    .byte MEMORY_DISK_SEGMENTS

;; The blocks that they have room for.
MemoryBlocks:
    .word MEMORY_DISK_SEGMENTS*64 - MEMORY_DISK_FIRST_BLOCK

;; Runs `CALL MEMINI`: makes an empty memory disk of a size, or of the largest one, and takes it away for a small size.
;; In: HL = the text
;; Errors: too much, or bit 5 of <MemoryDiskFlags> is set: illegal function call; more than 32767 segments: overflow; an
;;   open file: file still open
.proc MeminiStatement
    LD A,[MemoryDiskFlags]
    BIT 5,A
    JR NZ,CheckRange
    AND MEMORY_DISK_READY|MEMORY_DISK_REFUSED|MEMORY_DISK_ASKED
    LD B,A
    LD A,[MemorySlot]
    OR MEMORY_DISK_ASKED
    OR B
    LD [MemoryDiskFlags],A
    BIT 6,A
    JR Z,GetSize
    LD B,MEMORY_DISK_FILES
    NextOldFile:
    CALL ReadMemoryFileEntry
    LD A,[MemoryFile + MEMORY_FILE_OPEN]
    OR A
    JP NZ,RequireClosedFile::StillOpen
    DJNZ NextOldFile
    GetSize:
    LD A,[MemorySegments]
    LD C,A
    LD DE,0
    DEC HL
    RST $10
    LD A,C
    JR Z,Make
    RST $08
    .byte '('
    PUSH BC
    CALL EvaluateMemorySize

    ; A = the 16K segments, DE = the bytes past them.
    POP BC
    LD B,A
    PUSH BC
    RST $08
    .byte ')'
    POP BC
    RET NZ
    LD A,B
    CP C
    JR C,HaveSize
    JR NZ,CheckRange
    LD A,D
    OR E
    CheckRange:
    JP NZ,IllegalFunctionCall
    LD A,B
    HaveSize:
    OR A
    JR NZ,Make
    PUSH HL

    ; Is there a block for a file?
    LD HL,(-((MEMORY_DISK_FIRST_BLOCK + 1) << 8)) & $FFFF
    ADD HL,DE
    POP HL
    JR C,Make
    PUSH HL
    LD HL,MemoryDiskFlags
    RES 6,[HL]
    CALL PrintInlineText
    .byte "No RAM disk", $0D, $0A
    .byte 0
    POP HL
    RET
    Make:
    PUSH HL
    PUSH DE
    PUSH AF

    ; The disk begins with its size, as a word that is at most $7FFF, and in full. For one segment the word gets $1000
    ; and not the $4000 that it stands for. Nothing here reads them.
    LD HL,LineBuffer + 4
    LD [HL],A
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    OR A
    JR Z,StoreHeader
    SET 4,D                             ; $4000 would take bit 6
    CP 1
    JR Z,StoreHeader
    LD DE,$7FFF
    StoreHeader:
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    LD DE,MemoryWindow
    LD BC,5
    CALL SelectFirstSegment
    CALL CopyWithMemory
    POP AF
    POP DE

    ; HL = the size in blocks, less those for the header, the table and the directory.
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD E,D
    LD D,0
    ADD HL,DE
    LD DE,-MEMORY_DISK_FIRST_BLOCK & $FFFF
    ADD HL,DE
    PUSH HL
    LD HL,MEMORY_LAST_BLOCK
    LD [MemoryLink],HL
    LD BC,[MemoryBlocks]

    ; No block can be had at first, and then those that the disk has.
    NextOfAll:
    CALL WriteMemoryLink
    DEC BC
    LD A,B
    OR C
    JR NZ,NextOfAll
    POP BC
    PUSH BC
    INC HL
    LD [MemoryLink],HL
    NextFree:
    CALL WriteMemoryLink
    DEC BC
    LD A,B
    OR C
    JR NZ,NextFree
    CALL ClearMemoryFile
    LD B,MEMORY_DISK_FILES
    NextFile:
    CALL WriteMemoryFileEntry
    DJNZ NextFile
    LD HL,MemoryDiskFlags
    SET 6,[HL]
    POP HL
    CALL PrintBlocksAsBytes
    CALL PrintInlineText
    .byte " bytes allocated", $0D, $0A
    .byte 0
    POP HL
    RET
.endproc

;; Clears <MemoryFile>.
;; Out: A = 0
;; Keeps: BC, DE
.proc ClearMemoryFile
    PUSH BC
    XOR A
    LD B,32
    LD HL,MemoryFile
    NextByte:
    LD [HL],A
    INC HL
    DJNZ NextByte
    POP BC
    RET
.endproc

;; Runs `CALL MFILES`: lists the memory disk's files, and shows the bytes free.
;; In: HL = the text
;; Errors: no files: file not found; no memory disk: RAM disk offline
.proc MfilesStatement
    CALL RequireMemoryDisk
    CALL StartNewLine
    PUSH HL
    LD BC,MEMORY_DISK_FILES << 8
    NextFile:
    CALL ReadMemoryFileEntry
    LD HL,MemoryFile
    LD A,[HL]
    AND A
    JR Z,Skip
    INC C
    PUSH BC
    LD DE,LineBuffer
    PUSH DE
    LD BC,11
    LDIR
    POP HL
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

    ; Is there room for another in the line?
    LD A,[ScreenColumn]
    AND A
    JR Z,FileDone
    ADD A,12
    LD HL,LineLength
    CP [HL]
    JR NC,NoRoom
    LD A,' '
    RST $18
    NoRoom:
    CALL NC,StartNewLine
    FileDone:
    POP BC
    Skip:
    DJNZ NextFile
    LD A,C
    OR A
    JP Z,FileNotFoundError
    CALL StartNewLine
    CALL GetMemoryFree
    CALL PrintBlocksAsBytes::PrintAccumulator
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
    CALL LoadOpenFile
    LD HL,[MemoryFile + MEMORY_FILE_RECORD]
    LD C,[IY+FILE_POSITION]
    LD B,L
    LD L,H
    LD H,0
    JR GetMemoryLof::ReturnLong
.endproc

;; `LOF` for a file of the memory disk: its size.
;; In: HL = the file's block
;; Out: Accumulator = the number
.proc GetMemoryLof
    CALL LoadOpenFile
    LD BC,[MemoryFile + MEMORY_FILE_SIZE]
    LD A,[HL]
    RRCA                                ; only an input file has its last block's size there
    JR C,GetHigh
    LD C,[IY+FILE_POSITION]
    GetHigh:
    LD HL,[MemoryFile + MEMORY_FILE_SIZE + 2]
    ;; Puts a long number into the <Accumulator>.
    ;; In: HL = its high word, BC = its low one
    ReturnLong:
    PUSH BC
    LD IX,Basic::FloatLine
    CALL Extension::CallSlot

    ; Times 65536.
    LD BC,$6545
    LD DE,$6053
    LD IX,Basic::MultiplySingle
    CALL Extension::CallSlot
    LD HL,Accumulator
    LD DE,Argument
    LD BC,8
    LDIR
    POP HL
    LD IX,Basic::FloatLine
    CALL Extension::CallSlot
    LD IX,Basic::SingleToDouble
    CALL Extension::CallSlot
    LD IX,Basic::AddDouble
    JP Extension::CallSlot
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
    CALL CheckMemoryEnd
    LD HL,$FFFF
    JR C,ReturnInteger
    INC HL
    ReturnInteger:
    LD [Accumulator + 2],HL
    LD A,2                              ; an integer
    LD [ValueType],A
    RET
.endproc

;; Checks if a file of the memory disk is at its end.
;;
;; A last block that is full has the size 0 here. So its file ends after the first byte of that block, or at once if it
;; is the only one; and an empty file doesn't end.
;; In: HL = the file's block
;; Out: carry = set at the end, IY = the file's block
;; Keeps: BC, DE, HL
.proc CheckMemoryEnd
    PUSH HL
    POP IY
    LD A,[IY+FILE_FLAGS]
    AND FILE_IN_LAST_BLOCK
    RET Z
    LD A,[IY+FILE_POSITION]
    CP [IY+FILE_LAST_SIZE]
    CCF
    RET
.endproc

;; `FPOS` for the memory disk: the bytes free.
;; Out: Accumulator = the number
.proc GetMemoryFree
    LD BC,[MemoryBlocks]
    LD HL,0
    NextBlock:
    CALL ReadMemoryLink
    JR NZ,NotFree
    INC HL
    NotFree:
    DEC BC
    LD A,B
    OR C
    JR NZ,NextBlock
    LD B,L
    LD L,H
    LD H,C
    JR GetMemoryLof::ReturnLong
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

;; Deletes the file in <MemoryFile>, and frees its blocks.
;; In: B = its directory entry
;; Keeps: HL
.proc DeleteMemoryFile
    XOR A
    LD [MemoryFile],A
    CALL WriteMemoryFileEntry
    LD DE,[MemoryFile + MEMORY_FILE_FIRST]
    LD A,D
    OR E
    RET Z
    PUSH HL
    NextBlock:
    LD B,D
    LD C,E
    CALL ReadMemoryLink
    LD DE,[MemoryLink]
    LD HL,0
    LD [MemoryLink],HL
    CALL WriteMemoryLink
    LD A,D
    AND E
    INC A
    JR NZ,NextBlock
    POP HL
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
    CP DEVICE_GRAPHICS
    JR NC,BadName
    CP 8 + 1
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

    ; The 0 at the end may be missing.
    Different:
    SUB '0'
    RET NZ
    OR [HL]
    RET
.endproc

;; The name of the memory disk's device.
MemoryDeviceName:
    .asciiz "MEM0"

;; Runs `CALL MNAME`: renames a file of the memory disk.
;; In: HL = the text
;; Errors: no such file: file not found; it's open: file still open; the new name exists: file already exists
.proc MnameStatement
    CALL ParseMemoryName
    CALL RequireClosedFile
    PUSH BC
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
    POP BC
    CALL ReadMemoryFileEntry
    PUSH HL
    CALL OpenMemoryFile::SetName
    POP HL
    JP WriteMemoryFileEntry
.endproc

;; Ends <OpenMemoryFile>: the directory entry says that the file is open.
;; In: IY = the file's block; the file's mode is on the stack
;; Out: DE = the mode
.proc MarkOpen
    POP DE
    LD A,$FF
    LD B,[IY+FILE_ENTRY]
    LD [MemoryFile + MEMORY_FILE_OPEN],A
    JP WriteMemoryFileEntry
.endproc

;; Opens a file of the memory disk.
;; In: HL = the file's block, E = the mode, FileName = the name
;; Errors: it's open: file already open; random access: sequential I/O only; no such file: file not found; all of the
;;   directory is used: too many files
.proc OpenMemoryFile
    PUSH DE
    CALL FindMemoryFile
    LD IX,MarkOpen
    PUSH IX
    PUSH AF
    OR A                                ; for a new name, this is what the first entry says
    JP NZ,FileAlreadyOpenError

    ; For output, input and output at the end.
    LD A,E
    RRCA
    RRCA
    JR C,Output
    RRCA
    JP C,SequentialOnlyError
    POP AF
    JP NZ,FileNotFoundError
    CALL InitializeFileBlock
    BIT 0,E
    JR NZ,Input

    ; At the end: the place is after the last byte. The last block, if there is one, comes back into the buffer.
    LD HL,[MemoryFile + MEMORY_FILE_SIZE + 1]
    LD [MemoryFile + MEMORY_FILE_RECORD],HL
    LD HL,MemoryFile + MEMORY_FILE_SIZE
    LD A,[HL]
    LD [IY+FILE_POSITION],A
    XOR A
    LD [HL],A
    LD HL,[MemoryFile + MEMORY_FILE_FIRST]
    LD A,H
    OR L
    RET Z
    LD HL,[MemoryFile + MEMORY_FILE_LAST]
    LD [MemoryFile + MEMORY_FILE_CURRENT],HL
    JP ReadMemoryBlock
    Input:
    LD H,A
    LD L,A
    LD [MemoryFile + MEMORY_FILE_CURRENT],HL
    LD [MemoryFile + MEMORY_FILE_RECORD],HL
    LD HL,[MemoryFile + MEMORY_FILE_SIZE]
    LD [IY+FILE_LAST_SIZE],L
    DEC HL
    LD A,H
    OR A
    RET NZ
    LD A,[MemoryFile + MEMORY_FILE_SIZE + 2]
    OR A
    RET NZ
    SET 0,[IY+FILE_FLAGS]
    RET
    Output:
    POP AF
    JR NZ,FindEntry
    CALL DeleteMemoryFile
    FindEntry:
    LD B,MEMORY_DISK_FILES
    NextEntry:
    CALL ReadMemoryFileEntry
    LD A,[MemoryFile]
    AND A
    JR Z,HaveEntry
    DJNZ NextEntry
    LD E,ERROR_TOO_MANY_FILES
    JP RequireMemoryDisk::CloseAndReport
    HaveEntry:
    LD E,FILE_OUTPUT
    CALL InitializeFileBlock
    CALL ClearMemoryFile
    ;; Copies <FileName> to <MemoryFile>.
    ;; Keeps: BC
    SetName:
    PUSH BC
    LD DE,MemoryFile
    LD HL,FileName
    LD BC,11
    LDIR
    POP BC
    RET
.endproc

;; Closes a file of the memory disk, and writes the rest of an output file.
;; In: HL = the file's block
.proc CloseMemoryFile
    CALL LoadOpenFile
    PUSH BC
    XOR A
    LD [MemoryFile + MEMORY_FILE_OPEN],A
    LD A,[HL]
    RRCA
    JR C,Store
    LD A,[IY+FILE_POSITION]
    LD [MemoryFile + MEMORY_FILE_SIZE],A
    AND A
    CALL NZ,WriteMemoryBlock
    Store:
    POP BC
    JP WriteMemoryFileEntry
.endproc

;; Writes a byte to a file of the memory disk.
;; In: HL = the file's block, C = the byte
;; Errors: no block is free: RAM disk full
.proc WriteMemoryFile
    PUSH HL
    POP IY
    LD A,[IY+FILE_POSITION]
    AND A
    JR NZ,Store

    ; A new block: find a free one.
    PUSH HL
    PUSH BC
    CALL LoadOpenFile
    LD BC,1
    LD HL,[MemoryBlocks]
    NextBlock:
    CALL ReadMemoryLink
    JR Z,HaveBlock
    DEC HL
    INC BC
    LD A,H
    OR L
    JR NZ,NextBlock
    LD E,ERROR_DISK_FULL
    JP RequireMemoryDisk::CloseAndReport
    HaveBlock:
    LD HL,[MemoryFile + MEMORY_FILE_FIRST]
    LD A,H
    OR L
    JR NZ,Link
    LD [MemoryFile + MEMORY_FILE_FIRST],BC

    ; The block before, if there is one, gets its number.
    Link:
    LD [MemoryLink],BC
    PUSH BC
    LD BC,[MemoryFile + MEMORY_FILE_CURRENT]
    CALL NZ,WriteMemoryLink
    POP BC
    LD [MemoryFile + MEMORY_FILE_LAST],BC
    LD [MemoryFile + MEMORY_FILE_CURRENT],BC
    LD HL,MEMORY_LAST_BLOCK
    LD [MemoryLink],HL
    CALL WriteMemoryLink
    LD B,[IY+FILE_ENTRY]
    CALL WriteMemoryFileEntry
    POP BC
    POP HL
    Store:
    PUSH HL
    LD DE,FILE_BUFFER
    ADD HL,DE
    LD E,[IY+FILE_POSITION]
    ADD HL,DE
    LD [HL],C
    INC [IY+FILE_POSITION]
    POP HL
    RET NZ

    ; The buffer is full.
    CALL LoadOpenFile
    PUSH BC
    CALL WriteMemoryBlock
    POP BC
    LD HL,[MemoryFile + MEMORY_FILE_SIZE + 1]
    INC HL
    LD [MemoryFile + MEMORY_FILE_SIZE + 1],HL
    ;; Counts a block that was read or written, and writes the directory entry.
    ;; In: B = the entry
    CountRecord:
    LD HL,[MemoryFile + MEMORY_FILE_RECORD]
    INC HL
    LD [MemoryFile + MEMORY_FILE_RECORD],HL
    JP WriteMemoryFileEntry
.endproc

;; Reads a byte from a file of the memory disk.
;; In: HL = the file's block
;; Out: A = the byte, carry = set at the end of the file
.proc ReadMemoryFile
    CALL CheckMemoryEnd
    RET C
    LD A,[IY+FILE_PUT_BACK]
    OR A
    LD C,0
    LD [IY+FILE_PUT_BACK],C
    RET NZ
    LD A,[IY+FILE_POSITION]
    AND A
    JR Z,ReadBlock
    LD BC,FILE_BUFFER
    ADD HL,BC
    LD C,A
    ADD HL,BC
    LD A,[HL]
    INC [IY+FILE_POSITION]
    RET NZ

    ; That was the buffer's last byte.
    PUSH AF
    LD B,[IY+FILE_ENTRY]
    CALL ReadMemoryFileEntry
    CALL WriteMemoryFile::CountRecord
    POP AF
    RET
    ReadBlock:
    CALL LoadOpenFile
    PUSH BC
    LD BC,[MemoryFile + MEMORY_FILE_CURRENT]
    LD A,B
    OR C
    LD HL,[MemoryFile + MEMORY_FILE_FIRST]
    LD [MemoryLink],HL
    CALL NZ,ReadMemoryLink
    LD HL,[MemoryLink]
    LD [MemoryFile + MEMORY_FILE_CURRENT],HL
    PUSH HL
    CALL ReadMemoryBlock
    INC [IY+FILE_POSITION]
    POP DE
    LD HL,[MemoryFile + MEMORY_FILE_LAST]
    RST $20
    JR NZ,Finish
    SET 0,[IY+FILE_FLAGS]
    Finish:
    POP BC
    CALL WriteMemoryFileEntry
    LD A,[IY+FILE_BUFFER]
    RET
.endproc

;; Keeps a byte that was read, for the next time.
;; In: HL = the file's block, C = the byte
;; Keeps: AF, BC, DE, HL
.proc PutBackMemoryByte
    PUSH HL
    POP IY
    LD [IY+FILE_PUT_BACK],C
    RET
.endproc

; retrocore: ignore=keeps:HL -- the DEC HL takes back the INC HL
;; Reads the directory entry of an open file.
;; In: HL = the file's block
;; Out: IY = the file's block, B = the entry
;; Keeps: C, DE, HL
.proc LoadOpenFile
    INC HL
    LD B,[HL]
    DEC HL
    PUSH HL
    POP IY
.endproc

;; Reads a directory entry into <MemoryFile>.
;; In: B = the entry, 1 to 64
;; Out: zero = set if <MemoryLink> is 0
;; Keeps: BC, DE, HL
.proc ReadMemoryFileEntry
    .byte $F6                           ; OR n: clears carry and skips the next byte
.endproc

;; Writes <MemoryFile> to a directory entry.
;; In: B = the entry, 1 to 64
;; Out: zero = set if <MemoryLink> is 0
;; Keeps: BC, DE, HL
.proc WriteMemoryFileEntry
    SCF
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,B
    OR A
    JR Z,WriteMemoryLink::BadTable
    CP MEMORY_DISK_FILES + 1
    JR NC,WriteMemoryLink::BadTable
    LD L,B
    LD H,0
    DEC HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,MemoryWindow + $1100
    ADD HL,DE
    LD DE,MemoryFile
    POP AF
    JR NC,Copy
    EX DE,HL
    Copy:
    LD BC,32
    JR WriteMemoryLink::CopyAndTest
.endproc

;; Reads a block's word of the table into <MemoryLink>.
;; In: BC = the block
;; Out: MemoryLink = the word, zero = set for a free block
;; Keeps: BC, DE, HL
.proc ReadMemoryLink
    .byte $F6                           ; OR n: clears carry and skips the next byte
.endproc

;; Writes <MemoryLink> to a block's word of the table.
;; In: BC = the block
;; Out: zero = set if the word is 0
;; Keeps: BC, DE, HL
.proc WriteMemoryLink
    SCF
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL CheckBlock
    LD HL,MemoryWindow + $0100 - 2
    ADD HL,BC
    ADD HL,BC
    LD DE,MemoryLink
    POP AF
    JR NC,Copy2                         ; retrocore: ignore=never-taken -- the reading entry skips the SCF
    EX DE,HL
    Copy2:
    LD BC,2
    ;; Copies BC bytes from HL to DE, with the disk's first segment in page 1, and pops BC, DE and HL.
    ;; Out: zero = set if <MemoryLink> is 0
    CopyAndTest:
    CALL SelectFirstSegment
    CALL CopyWithMemory
    LD HL,[MemoryLink]
    LD A,H
    OR L
    POP BC
    POP DE
    POP HL
    RET
    ;; Checks a block's number.
    ;; In: BC = the block
    ;; Keeps: BC, DE
    ;; Errors: there is no such block: bad FAT
    CheckBlock:
    LD A,B
    OR C
    JR Z,BadTable
    LD HL,[MemoryBlocks]
    SBC HL,BC
    RET NC
    BadTable:
    LD E,ERROR_BAD_FAT
    JP RequireMemoryDisk::CloseAndReport
.endproc

;; Finds a file of the memory disk.
;; In: FileName = the name, whose small letters become capitals
;; Out: zero = set if it was found, with B = its directory entry, which is in <MemoryFile>, A = not 0 if the entry says
;;   that the file is open
;; Keeps: DE, HL
.proc FindMemoryFile
    PUSH HL
    PUSH DE
    LD DE,FileName
    LD B,11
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
    LD B,MEMORY_DISK_FILES
    NextEntry:
    CALL ReadMemoryFileEntry
    PUSH BC
    LD HL,MemoryFile
    LD A,[HL]
    AND A
    JR Z,Different
    LD DE,FileName
    LD B,11
    Compare:
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    INC DE
    INC HL
    DJNZ Compare
    XOR A
    POP BC
    JR Finish
    Different:
    POP BC
    DJNZ NextEntry

    ; Not found: zero is clear.
    INC B
    Finish:
    LD A,[MemoryFile + MEMORY_FILE_OPEN]
    POP DE
    POP HL
    RET
.endproc

;; Reads the current block of an open file into the file's buffer.
;; In: IY = the file's block, MemoryFile = its directory entry
;; Keeps: IX, IY
.proc ReadMemoryBlock
    .byte $F6                           ; OR n: clears carry and skips the next byte
.endproc

;; Writes the file's buffer to its current block.
;; In: IY = the file's block, MemoryFile = its directory entry
;; Keeps: IX, IY
.proc WriteMemoryBlock
    SCF
    PUSH AF
    PUSH IY
    POP HL
    LD BC,FILE_BUFFER
    ADD HL,BC
    PUSH HL
    LD BC,[MemoryFile + MEMORY_FILE_CURRENT]
    CALL WriteMemoryLink::CheckBlock

    ; The blocks follow the header, the table and the directory. 64 of them are a segment.
    LD HL,MEMORY_DISK_FIRST_BLOCK - 1
    ADD HL,BC
    LD A,L
    AND %00111111
    OR >MemoryWindow
    LD D,A
    LD E,0
    ADD HL,HL
    ADD HL,HL
    LD A,2
    ADD A,H
    CP 4
    JR NC,HaveSegment
    XOR 1                               ; segment 3 comes before 2
    HaveSegment:
    OUT [MapperPage1],A
    POP HL
    POP AF
    JR C,Copy
    EX DE,HL                            ; retrocore: ignore=unreachable -- the reading entry skips the SCF
    Copy:
    LD BC,256
.endproc

;; Copies bytes with the memory disk's slot in page 1, and gives the mapper's page 1 its segment back.
;; In: HL = from, DE = to, BC = how many
;; Out: HL, DE = the addresses after the bytes, BC = 0
;; Keeps: IX, IY
.proc CopyWithMemory
    EXX
    LD HL,SecondarySlotRegister

    ; The slot goes into pages 1 and 3, to reach its register for the places in it, and then page 3 gets its own back.
    LD A,[MemoryDiskFlags]
    LD D,A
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
    ;; Gives the mapper's page 1 its segment back.
    ;; Keeps: AF, BC, DE, HL
    RestorePage1:
    PUSH AF
    LD A,2
    JR SelectFirstSegment::Select
.endproc

;; Brings the disk's first segment into page 1.
;; Keeps: AF, BC, DE, HL
.proc SelectFirstSegment
    PUSH AF
    LD A,3
    Select:
    OUT [MapperPage1],A
    POP AF
    RET
.endproc

;; Fills a file's block in.
;; In: HL = the block, E = the mode, B = the directory entry
;; Out: A = 0, IY = the block, CurrentFile = the block
;; Keeps: BC, DE, HL
.proc InitializeFileBlock
    PUSH HL
    POP IY
    PUSH HL
    XOR A
    LD [CurrentFile],HL
    LD [HL],E
    INC HL
    LD [HL],B
    INC HL
    INC HL
    LD [HL],A
    INC HL
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    POP HL
    RET
.endproc

;; Evaluates the greatest address on the disk, and works out the size.
;; In: HL = the text
;; Out: A = its 16K segments, DE = the bytes past them, HL = the text after it
;; Errors: a string, or more than 255 segments: illegal function call; more than 32767 of them:
;;   overflow
.proc EvaluateMemorySize
    CALL EvaluateExpression
    LD A,[ValueType]
    CP 3
    JP Z,IllegalFunctionCall
    CP 2
    JR NZ,Single
    LD DE,[Accumulator + 2]
    INC DE
    LD A,D
    RLCA
    RLCA
    AND %11
    RES 7,D
    RES 6,D
    RET

    ; Add 1.
    Single:
    PUSH HL
    LD BC,$1041
    LD DE,0
    LD IX,Basic::AddSingle
    CALL Extension::CallSlot
    LD HL,[Accumulator]
    LD DE,[Accumulator + 2]

    ; Divide by 16384, and keep the whole part.
    PUSH HL
    PUSH DE
    PUSH HL
    PUSH DE
    LD HL,$1645
    LD [Accumulator],HL
    LD HL,$4038
    LD [Accumulator + 2],HL
    POP DE
    POP BC
    LD IX,Basic::DivideSingle
    CALL Extension::CallSlot
    LD HL,[Accumulator]
    PUSH HL
    LD HL,[Accumulator + 2]
    PUSH HL
    LD IX,Basic::SingleIntFunction
    CALL Extension::CallSlot

    ; Times -16384 and added, it leaves the rest.
    LD BC,$16C5
    LD DE,$4038
    LD IX,Basic::MultiplySingle
    CALL Extension::CallSlot
    POP BC
    POP HL
    POP DE
    EX [SP],HL
    PUSH BC
    LD C,L
    LD B,H
    LD IX,Basic::AddSingle
    CALL Extension::CallSlot
    LD IX,Basic::CintFunction
    CALL Extension::CallSlot
    POP DE
    POP BC
    PUSH HL
    LD [Accumulator],BC
    LD [Accumulator + 2],DE
    LD A,4
    LD [ValueType],A
    LD IX,Basic::IntegerFromAccumulator
    CALL Extension::CallSlot
    JP NZ,IllegalFunctionCall
    LD A,E
    POP DE
    POP HL
    RET
.endproc

;; Prints the bytes that a number of blocks has.
;; In: HL = the blocks
.proc PrintBlocksAsBytes
    LD DE,256
    LD IX,Basic::MultiplyIntegers
    CALL Extension::CallSlot
    ;; Prints the number in the <Accumulator>.
    PrintAccumulator:
    LD IX,Basic::FormatNumber
    CALL Extension::CallSlot
    JP PrintText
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
    BIT 6,A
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
    .byte ERROR_BAD_FAT
    .word BadFatText - 1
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

;; For <ERROR_BAD_FAT>.
BadFatText:
    .byte "Bad FAT", 0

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
