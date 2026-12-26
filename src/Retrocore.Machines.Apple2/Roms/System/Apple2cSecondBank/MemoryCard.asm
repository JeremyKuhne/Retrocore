; retrocore: style=strict
; The memory expansion card in the second bank, from $D800: the calls to it, the start from it, and the directories
; that make it a disk of ProDOS, Pascal or DOS 3.3. It runs with the ROM read in place of the language card's RAM.
.scope MemoryCard continued

;; The page of the calls' routines, which <MemoryCard::Routines> leaves out.
ROUTINE_PAGE = $D8

;; Performs a call to the card, preparing the card first if it is new. The parameters are in page zero from
;; <MemoryCard::ParameterCount> on.
;;
;; At $D800.
;; In: A = the call's number
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Entry:
;;   Go = goes to the routine of call Y, without a look at the count of parameters
;;   BadCall = reports <MemoryCard::BAD_CALL>
;;   Report = reports the error in A
;;   Return = only returns. Bit 6 of its opcode is set, for <MemoryCard::ReadBlock> and <MemoryCard::ProDosRead>
;; Also: EXECUTE (IICMEM87)
.proc Perform
    .assert * = SecondBank::CallMemoryCard, "MemoryCard::Perform must stay at $D800."
    sta Command
    ldy #PORT_PAGE
    sty ExpansionRomSlot
    ldx #CARD_SWITCHES
    stx SavedSwitches
    lda #0
    sta ReturnedError
    jsr PrepareCard
    ldy Command
    lda ParameterCounts,y
    bmi Go
    cmp ParameterCount
    bne BadCount

    ;; Goes to the routine of call Y through rts: its address, less one, is pushed.
    Go:
    lda #ROUTINE_PAGE
    bra Push

    ; Unused.
    .byte 0

    ;; Pushes the address and goes there.
    Push:
    pha
    lda Routines,y
    pha
    ldy ExpansionRomSlot
    ldx SavedSwitches
    rts

    ;; There is no such call.
    BadCall:
    lda #BAD_CALL
    bne Report

    ;; The list has a wrong count of parameters.
    BadCount:
    lda #BAD_PARAMETER_COUNT

    ;; Reports the error.
    Report:
    sta ReturnedError

    ;; Only returns.
    Return:
    rts
.endproc

;; Goes to <MemoryCard::ReadBytes>, for SmartPort's `Read`.
.proc ToReadBytes
    jmp ReadBytes
.endproc

;; Goes to <MemoryCard::WriteBytes>, for SmartPort's `Write`.
.proc ToWriteBytes
    jmp WriteBytes
.endproc

;; Goes to <MemoryCard::PerformDosSector>.
.proc ToDosSector
    jmp PerformDosSector
.endproc

;; Goes to <MemoryCard::StartTest>.
;; Also: XDIAG (IICMEM87)
.proc ToTest
    jmp StartTest
.endproc

;; ProDOS's status: the size in blocks.
;; In: Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedX, MemoryCard::ReturnedY = the count of blocks, low byte first
;; Also: XSTATUS (IICMEM87)
.proc ProDosStatus
    lda CardBanks,y
    lsr a
    sta ReturnedY
    lda #0
    sta ReturnedX
    rts
.endproc

;; SmartPort's `Status` for unit 0: how many devices there are, and seven zeros.
;;
;; ROM 4 counts 0 without a card, and ROM 3 always 1. Only code 0 exists.
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Also: PSTAT0 (IICMEM87)
.proc PortStatus
    lda Code
    bne ControlUnit::BadCode
    sta ReturnedY
    ldy #PORT_STATUS_SIZE
    sty ReturnedX
    dey

    ;; A zero, from the last to the second.
    NextZero:
    sta (Buffer),y
    dey
    bne NextZero
    .if ROM_VERSION = 3
    lda #1
    .else
    phy
    ldy ExpansionRomSlot
    lda CardBanks,y
    beq StoreCount
    lda #1

    ;; Stores the count, as the first byte.
    StoreCount:
    ply
    .endif
    sta (Buffer),y
    rts
.endproc

;; SmartPort's `Control`: code 0, which resets a device, has nothing to do here, and there is no other.
;; Out: MemoryCard::ReturnedError = <MemoryCard::BAD_CODE> for another code
;; Entry:
;;   BadCode = reports <MemoryCard::BAD_CODE>
;; Also: PCN41 (IICMEM87)
.proc ControlUnit
    lda Code
    beq Done

    ;; There is no such code.
    BadCode:
    lda #BAD_CODE
    sta ReturnedError

    ;; Returns.
    Done:
    rts
.endproc

;; SmartPort's `Status` for unit 1: with code 0 the status, and with <MemoryCard::CODE_INFORMATION> all of
;; <MemoryCard::Information>.
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Also: PSTATUS (IICMEM87)
.proc UnitStatus
    lda #STATUS_SIZE
    ldx Code
    beq Copy
    cpx #CODE_INFORMATION
    bne ControlUnit::BadCode
    lda #INFORMATION_SIZE

    ;; Copies A bytes, from the last.
    Copy:
    sta ReturnedX
    ldx #0
    stx ReturnedY
    tay
    dey

    ;; The next byte.
    NextByte:
    lda Information,y
    sta (Buffer),y
    dey
    bpl NextByte

    ; The size, whose low byte is 0, as is its high byte.
    ldy ExpansionRomSlot
    lda CardBanks,y
    lsr a
    ldy #2
    sta (Buffer),y
    rts
.endproc

;; ProDOS's read and write: makes the parameters SmartPort's.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Entry:
;;   Write = writes the block. Overflow is clear for it, and set to read
;; Also: XREAD (IICMEM87)
.proc ProDosRead
    ; Sets overflow, so the bvc isn't taken, and its operand, the clv, does not run.
    bit Perform::Return
    .byte OPCODE_BVC

    ;; Writes the block.
    ;; Also: XWRITE (IICMEM87)
    Write:
    clv
    lda ProDosBlock + 1
    sta Block + 1
    lda ProDosBlock
    sta Block
    lda ProDosBuffer + 1
    sta Buffer + 1
    lda ProDosBuffer
    sta Buffer
    lda #0
    sta Block + 2

    ; Always taken.
    beq ReadBlock::Perform
.endproc

;; SmartPort's `ReadBlock` and `WriteBlock`. For a block below $4000, the block times 512 is the address on the card,
;; and the buffer is in the memory that the program has switched in, to write for a read and to read for a write.
;;
;; A block from $4000 to $7FFF is taken for the one $4000 lower with a buffer in auxiliary memory, whatever is switched
;; in, as the address's bit 23 is <MemoryCard::AUX_BUFFER>.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError, MemoryCard::ReturnedX, MemoryCard::ReturnedY = the results
;; Entry:
;;   Write = writes the block
;;   Perform = reads it, or writes it with overflow clear
;; Also: PRDBLK (IICMEM87)
.proc ReadBlock
    bit MemoryCard::Perform::Return
    .byte OPCODE_BVC

    ;; Writes the block.
    ;; Also: PWRBLK (IICMEM87)
    Write:
    clv

    ;; Reads the block, or writes it with overflow clear.
    Perform:
    lda Block
    asl a
    sta CardOffset + 1
    lda Block + 1
    rol a
    sta CardOffset + 2
    bcs BadBlock

    ; A is 0 after this, for the low bytes of the address and of the count, 512.
    lda Block + 2
    bne BadBlock
    sta CardOffset
    sta ByteCount
    lda #>512
    sta ByteCount + 1
    lda AuxWriteState
    bvs SetBuffer
    lda AuxReadState

    ;; Bit 7 of the switch's state goes into the address.
    SetBuffer:
    and #AUX_BUFFER
    ora CardOffset + 2
    sta CardOffset + 2
    bvs Read
    jmp WriteBytes

    ;; There is no such block.
    BadBlock:
    jmp ReadBytes::BadAddress

    ;; Reads the bytes.
    Read:
    jmp ReadBytes
.endproc

;; Reads the card's first block, for a start from it, or makes DOS 3.3 use the card.
;;
;; The byte after <MemoryCard::BootBlock> is 0 when the card isn't <MemoryCard::PREPARED>. `IN#4` with DOS in memory
;; goes to <MemoryCard::PatchDos>.
;; In: A = <InputHookHigh>
.proc ReadBootBlock
    ldy #PORT_PAGE
    sty ExpansionRomSlot
    ldx #CARD_SWITCHES
    stx SavedSwitches
    cmp ExpansionRomSlot
    bne Read
    lda SystemEntry
    beq Read
    cmp #OPCODE_JMP
    bne PatchDos

    ;; Reads the block, if the card is prepared.
    Read:
    stz BootBlock + 1
    lda CardState,y
    cmp #PREPARED
    bne Done
    ldy #PARAMETERS_SIZE - 1

    ;; The next of ProDOS's parameters, from the last.
    NextParameter:
    lda Parameters,y
    sta a:ProDosBuffer,y
    dey
    bpl NextParameter
    ldy ExpansionRomSlot
    jsr ProDosRead

    ;; Returns.
    Done:
    rts

    ;; The buffer and the block.
    Parameters:
    .word BootBlock, 0

    ;; The size of <MemoryCard::ReadBootBlock::Parameters>.
    PARAMETERS_SIZE = * - Parameters
.endproc

;; jmp's opcode, which ProDOS has at <MemoryCard::SystemEntry>.
OPCODE_JMP = $4C

;; Makes DOS 3.3 use the card, for `IN#4`: DOS's reader and writer of sectors starts with a jump to
;; <MemoryCard::DosEntry>, and its `INIT` command gives a syntax error.
;;
;; It goes back to what called the input hook, past the first bank's `MemoryCard::Start`, with a Control-X for the key,
;; so the line is dropped. On the stack are the return address, the language card's switch, X, and the return address in
;; `MemoryCard::Start`.
;; In: Y = <MemoryCard::PORT_PAGE>
;; Out: A = <KEY_CONTROL_X>, X = 0
;; Also: DOSPATCH (IICMEM87)
.proc PatchDos
    lda #OPCODE_JMP
    sta DosSectorEntry
    lda #<DosEntry
    sta DosSectorEntry + 1
    sty DosSectorEntry + 2
    lda #<(DosSyntaxError - 1)
    sta DosInitCommand
    lda #>(DosSyntaxError - 1)
    sta DosInitCommand + 1
    pla
    pla
    plx
    inc Keyboard,x
    plx
    pla
    pla
    ldx #0
    lda #KEY_CONTROL_X
    jmp ReturnToOtherBank

    ;; Returns, for <MemoryCard::PerformDosSector>.
    Return:
    rts
.endproc

;; Reads or writes a sector for DOS 3.3: makes DOS's parameters a call of SmartPort's `Read` or `Write` for 256 bytes.
;;
;; The disk is of 32 sectors a track, 8K, and only drive 1 exists. DOS's command 0, to move the arm, does nothing.
;; In: MemoryCard::DosParameters = the address of DOS's parameters
;; Out: MemoryCard::ReturnedError = the error or 0
;; Also: DOSCONV (IICMEM87)
.proc PerformDosSector
    ldy #DOS_DRIVE
    lda (DosParameters),y
    cmp #1
    beq SetAddress

    ;; There is no such drive or command.
    Bad:
    jmp Perform::BadCall

    ;; The track's bits 0 to 2 go to bits 5 to 7 of the address's middle byte, above the sector, and the rest to its
    ;; high byte.
    SetAddress:
    ldy #DOS_TRACK
    lda (DosParameters),y
    lsr a
    ror CardOffset + 1
    lsr a
    ror CardOffset + 1
    lsr a
    sta CardOffset + 2
    lda CardOffset + 1
    ror a
    and #TRACK_BITS
    iny
    ora (DosParameters),y
    sta CardOffset + 1
    ldy #DOS_BUFFER
    lda (DosParameters),y
    sta Buffer
    iny
    lda (DosParameters),y
    sta Buffer + 1
    ldy #DOS_COMMAND
    lda (DosParameters),y
    beq PatchDos::Return
    and #DOS_COMMAND_BITS
    beq Bad
    ora #DOS_TO_CALL
    tay
    ldx #0
    stx ByteCount
    stx CardOffset
    inx
    stx ByteCount + 1
    jmp Perform::Go

    ;; The bits of the address's middle byte that are the track's.
    TRACK_BITS = %11100000
.endproc

;; Finds the card's size: from the top bank of 64K down, whether a byte can be written.
;;
;; A card of 64K counts as none, but Apple's have 256K at least. The byte written is put back.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::CardBanks, MemoryCard::SizeInBlocksHigh = the size
;; Keeps: X, Y
;; Also: TESTSIZE (IICMEM87)
.proc FindSize
    lda #0
    sta CardAddress,x
    sta CardAddressMiddle,x
    lda #MOST_BANKS
    sec

    ;; The next bank, A - 1.
    Next:
    sbc #1
    sta CardAddressHigh,x
    lda CardData,x
    pha
    dec CardAddress,x
    lda #TEST_BYTE
    sta CardData,x
    dec CardAddress,x
    eor CardData,x
    dec CardAddress,x

    ; Clears the carry if the byte came back.
    cmp #1
    pla
    sta CardData,x
    lda CardAddressHigh,x
    and #HIGH_BITS
    beq Store
    bcs Next
    adc #1

    ;; Stores the size.
    Store:
    sta CardBanks,y
    lsr a
    sta SizeInBlocksHigh
    rts

    ;; The banks of the largest card.
    MOST_BANKS = 16

    ;; The byte that is written.
    TEST_BYTE = $A5
.endproc

;; Prepares a card that isn't <MemoryCard::PREPARED>, as after the power came on: finds its size, and makes it an empty
;; disk of the operating system in memory, by the byte at <MemoryCard::SystemEntry>.
;; In: X = <MemoryCard::CARD_SWITCHES>
.proc PrepareCard
    ldy ExpansionRomSlot
    lda #PREPARED
    cmp CardState,y
    beq Done
    sta CardState,y

    ; A is <MemoryCard::PREPARED> here, so this never finds the 5 that would leave the card as it is.
    cmp #5
    php
    jsr FindSize
    plp
    beq Done                        ; retrocore: ignore=never-taken -- the comparison above explains it
    lda SystemEntry
    beq PreparePascal
    cmp #OPCODE_JMP
    bne PrepareDos

    ; ProDOS: the directory, and after it the map of the blocks, a bit for each. Blocks 0 to 6 are in use, and each 256
    ; blocks take 32 bytes.
    ldy #<(ProDosDirectory - Directories - 1)
    jsr MakeDirectory
    lda #%00000001

    ;; The next 256 blocks.
    Next256Blocks:
    ldy #256 / 8

    ;; The next 8 blocks. All but the first of these bytes are $FF.
    Next8Blocks:
    sta CardData,x
    ora #$FF
    dey
    bne Next8Blocks
    dec SizeInBlocksHigh
    bne Next256Blocks

    ;; Returns.
    Done:
    rts
.endproc

;; Makes the card an empty Pascal volume.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FMPAS (IICMEM87)
.proc PreparePascal
    ldy #<(PascalDirectory - Directories - 1)
    jsr MakeDirectory
    rts
.endproc

;; Makes the card an empty DOS 3.3 disk. Sector 0 of its track 17 tells of 50 tracks on every card, but on one of 256K
;; the map has only the 32 that there are.
;;
;; The map of the sectors has 4 bytes for each track, and those of track 3 on become free. It leaves out the first two
;; of track 17's, for its sectors 16 to 31, though the directory is in sectors 0 to 15.
;; In: X = <MemoryCard::CARD_SWITCHES>
;; Also: FMDOS (IICMEM87)
.proc PrepareDos
    ldy #<(DosDirectory - Directories - 1)
    jsr MakeDirectory

    ; <MemoryCard::MakeDirectory> has gone back to the sector with the map.
    lda #SECTOR_MAP + 3 * 4
    sta CardAddress,x
    lda SizeInBlocksHigh
    ldy #(32 - 3) * 4 - 2
    cmp #512 / 128
    bcc Next
    ldy #(50 - 3) * 4 - 2

    ;; The next byte of the map.
    Next:
    lda CardAddress,x
    cmp #SECTOR_MAP + 17 * 4
    bne Free
    lda #SECTOR_MAP + 17 * 4 + 2
    sta CardAddress,x

    ;; Makes the byte's 8 sectors free.
    Free:
    lda #$FF
    sta CardData,x
    dey
    bne Next
    rts

    ;; The offset of the map in its sector.
    SECTOR_MAP = $38
.endproc

;; Clears the card's first 4K, and writes the directory that a list in <MemoryCard::Directories> gives.
;;
;; The list's bytes go to the card from $0400 on, but for its codes: <MemoryCard::SIZE_CODE>, <MemoryCard::ZEROS_CODE>,
;; <MemoryCard::MANY_ZEROS> and <MemoryCard::PORT_CODE>.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = the list's place in <MemoryCard::Directories>, less one
;; Out: MemoryCard::CardAddress = the address after the last byte, or the last that the list goes on at
;; Keeps: X
;; Also: MAKECAT (IICMEM87)
.proc MakeDirectory
    lda #0
    sta CardAddress,x
    sta CardAddressMiddle,x
    sta CardAddressHigh,x

    ;; Clears the next byte, until the address is $1000.
    NextZero:
    sta CardData,x
    lda CardAddressMiddle,x
    and #HIGH_ONES
    beq NextZero
    lda #>FIRST_ADDRESS
    sta CardAddressMiddle,x

    ;; The next byte of the list.
    Next:
    iny
    lda Directories,y
    cmp #ZEROS_CODE
    beq Zeros
    cmp #MANY_ZEROS
    beq WriteZeros
    cmp #SIZE_CODE
    bne CheckPort
    lda SizeInBlocksHigh
    bne Write

    ;; Whether it is the port's number.
    CheckPort:
    cmp #PORT_CODE
    bne Write
    lda ExpansionRomSlot
    eor #PORT_PAGE ^ ('4' & $7F)

    ;; Writes the byte.
    Write:
    sta CardData,x
    jmp Next

    ;; As many zeros as the byte after the code says, or, if it is 0, up to the end of the page.
    Zeros:
    iny
    lda Directories,y
    beq CheckPage

    ;; Writes A zeros.
    WriteZeros:
    pha
    lda #0
    sta CardData,x
    pla
    sec
    sbc #1
    bne WriteZeros

    ; Always taken.
    beq Next

    ;; Writes a zero.
    NextPageZero:
    sta CardData,x

    ;; Goes on to the end of the page, and then at the address, in pages, that the list gives, or ends for page 0. A is
    ;; 0 here.
    CheckPage:
    cmp CardAddress,x
    bne NextPageZero
    iny
    lda Directories,y
    beq Done
    sta CardAddressMiddle,x
    iny
    lda Directories,y
    sta CardAddressHigh,x
    jmp Next

    ;; Returns.
    Done:
    rts

    ;; Where the directories of ProDOS and Pascal start: block 2.
    FIRST_ADDRESS = $0400
.endproc

; The codes in <MemoryCard::Directories>.

;; The code for the high byte of the card's size in blocks.
SIZE_CODE = $FC

;; The code for as many zeros as the byte after it says. If that is 0, there are zeros up to the end of the page, and
;; the next two bytes are the page to go on at, low byte first, or a single 0 at the list's end.
ZEROS_CODE = $FD

;; The code for this many zeros.
MANY_ZEROS = $FE

;; The code for the port's number as a character, without bit 7.
PORT_CODE = $AA

;; What <MemoryCard::MakeDirectory> writes for each operating system.
;; Also: CATTBL (IICMEM87)
Directories:

;; ProDOS's: the directory's four blocks, 2 to 5, each with the numbers of the one before and the one after. The first
;; has the volume's header.
;; Also: PROCUT (IICMEM87)
ProDosDirectory:
    ; Block 2: the volume's header, of the name /RAM4.
    .word 0, 3
    .byte $F0 | 4, 'R' & $7F, 'A' & $7F, 'M' & $7F, PORT_CODE
    .byte ZEROS_CODE, 25

    ; The access, the entries' length and how many are in a block, the count of files, the map's block and the size.
    .byte %11000011, 39, 13
    .word 0, 6
    .byte 0, SIZE_CODE
    .byte ZEROS_CODE, 512 - $2B - MANY_ZEROS, MANY_ZEROS

    ; Blocks 3 to 5.
    .word 2, 4
    .byte MANY_ZEROS, MANY_ZEROS
    .word 3, 5
    .byte MANY_ZEROS, MANY_ZEROS
    .word 4
    .byte 0, MANY_ZEROS, ZEROS_CODE, 0, 0

    ; Unused.
    .byte 0, 0, 0

;; DOS 3.3's, in track 17: sector 0, which tells the disk's shape, and the catalog from sector 15 down to 1.
;; Also: DOSCUT (IICMEM87)
DosDirectory:
    .byte ZEROS_CODE, 0
    .word TRACK17

    ; Sector 0: the catalog's first sector, DOS's release and the volume.
    .byte 2, 17, 15, 4, 0, 0, 251
    .byte ZEROS_CODE, 32

    ; At $27 how many sectors a list of a file's sectors has, and at $30 the last track that DOS gave out and the way it
    ; goes on from there, two bytes that it doesn't use, the tracks, the sectors of a track and the bytes of a sector.
    .byte 122
    .byte ZEROS_CODE, 8
    .byte $FF, $FF, $FF, $FF, 50, 32
    .word 256

    ; The rest of it, all of sector 1, which is the catalog's last, and the first byte of sector 2.
    .byte ZEROS_CODE, 512 + 1 - $38 - MANY_ZEROS, MANY_ZEROS

    ; The place of the next sector, in sectors 2 to 15.
    .repeat 14, sector
    .byte 17, sector + 1, MANY_ZEROS
    .endrepeat

    ; Then back to sector 0, where <MemoryCard::PrepareDos> goes on with the map.
    .byte ZEROS_CODE, 0
    .word TRACK17
    .byte ZEROS_CODE, 0, 0

;; Pascal's: the volume's entry in block 2, which has the block after the directory, 6, and the name RAM4.
;; Also: PASCUT (IICMEM87)
PascalDirectory:
    .word 0
    .byte 6, ZEROS_CODE, 3
    .byte 4, 'R' & $7F, 'A' & $7F, 'M' & $7F, PORT_CODE

    ; The size, and no files.
    .byte ZEROS_CODE, 4, SIZE_CODE
    .byte ZEROS_CODE, 0, 0

;; Where sector 0 of DOS 3.3's track 17 is on the card, in pages: each track has 8K.
TRACK17 = 17 * 32

;; Copies the card's test to <MemoryCardTest::PROGRAM> and runs it, in the first bank.
.proc StartTest
    ldx #0

    ;; The next byte of each of the four pages.
    Next:
    lda TestProgram,x
    sta MemoryCardTest::PROGRAM,x
    lda TestProgram + $100,x
    sta MemoryCardTest::PROGRAM + $100,x
    lda TestProgram + $200,x
    sta MemoryCardTest::PROGRAM + $200,x
    lda TestProgram + $300,x
    sta MemoryCardTest::PROGRAM + $300,x
    inx
    bne Next
    ldx SavedSwitches
    lda #>(MemoryCardTest::PROGRAM - 1)
    pha
    lda #<(MemoryCardTest::PROGRAM - 1)
    pha
    jmp ReturnToOtherBank
.endproc

;; Where the test is in the ROM.
.if ROM_VERSION = 5
TestProgram = $F800
.else
TestProgram = $DC00
.endif

.endscope
