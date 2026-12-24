; retrocore: style=strict
;; Macintosh Classic ROM: the digest of a server's program ($41EECE-$4218A1)
;;
;; Makes a short number, the digest, of a long program. <CheckProgram> (SeRom.StartImage.asm) compares it with the one
;; in the computer's settings, or with the one that the program has at its end, so that the computer runs only the
;; program that it is meant to, or at least one that has come whole.
;;
;; The digest is Snefru, by Ralph Merkle of Xerox: 16 words of 32 bits are mixed by tables of random numbers. A byte of
;; each word in turn picks a number from a table, which goes by exclusive or to the words before it and after it. Once
;; all 16 have had their turn, the words are taken as turned by some bytes, and it all starts again. Instead of turning
;; the words, this program has four copies of the tables, each one turned.
;;
;; Snefru goes over the words at least twice, with two more of its eight tables each time. This program does it only
;; once, and so uses only the first two tables. That is easy to break today, and the length that Snefru mixes in at the
;; end goes in with each block here.

;; How many bytes a digest has.
DIGEST_BYTES = 16

;; How many bytes are mixed at a time: 16 words of 32 bits.
HASH_BLOCK_BYTES = 64

;; The tables: how many there are, how many bytes one has, and how many all of them have.
HASH_TABLE_COUNT = 8
HASH_TABLE_BYTES = $0400
HASH_TABLES_BYTES = HASH_TABLE_COUNT * HASH_TABLE_BYTES

;; An instruction that gets a word of <HashBlock>'s, wherever it is.
;; Parameters:
;;   operation = the instruction
;;   word = the word's number, from 0
;;   register = where to put the result
.macro GetHashWord operation, word, register
    .if (word) = 12
        operation d4,register
    .elseif (word) = 13
        operation d5,register
    .elseif (word) = 14
        operation d6,register
    .elseif (word) = 15
        operation [HashFrame::LAST_WORD,a6],register
    .else
        operation [HashFrame::WORDS + (word) * 4,a6],register
    .endif
.endmacro

;; Changes a word of <HashBlock>'s, wherever it is, by an exclusive or with D7.
;; Parameters:
;;   word = the word's number. That of the word after the last is the first one's again, and that before the first one's
;;     the last one's.
.macro ChangeHashWord word
    .if ((word) & 15) = 12
        eor.l d7,d4
    .elseif ((word) & 15) = 13
        eor.l d7,d5
    .elseif ((word) & 15) = 14
        eor.l d7,d6
    .elseif ((word) & 15) = 15
        eor.l d7,[HashFrame::LAST_WORD,a6]
    .else
        eor.l d7,[HashFrame::WORDS + ((word) & 15) * 4,a6]
    .endif
.endmacro

;; Mixes by the lowest byte of a word: gets the number that it stands for from a table, and puts it into the word after
;; it and the one before it.
;; Parameters:
;;   word = the word's number
;;   table = the register with the table's address
;; Out: d0 = changed, d7 = the number from the table
.macro MixByte0 word, table
    move.l #$FF,d0
    GetHashWord and.l, word, d0
    asl.l #2,d0
    move.l [0,table,d0.l],d7
    ChangeHashWord word + 1
    ChangeHashWord word + 15
.endmacro

;; As <MixByte0>, by a word's third byte from the bottom.
;; Parameters:
;;   word = the word's number
;;   table = the register with the table's address
;; Out: d0-d1 = changed, d7 = the number from the table
.macro MixByte2 word, table
    moveq #16,d0
    GetHashWord move.l, word, d1
    lsr.l d0,d1
    move.l #$FF,d0
    and.l d1,d0
    asl.l #2,d0
    move.l [0,table,d0.l],d7
    ChangeHashWord word + 1
    ChangeHashWord word + 15
.endmacro

;; As <MixByte0>, by a word's top byte.
;; Parameters:
;;   word = the word's number
;;   table = the register with the table's address
;; Out: d0-d1 = changed, d7 = the number from the table
.macro MixByte3 word, table
    moveq #24,d0
    GetHashWord move.l, word, d1
    lsr.l d0,d1
    asl.l #2,d1
    move.l [0,table,d1.l],d7
    ChangeHashWord word + 1
    ChangeHashWord word + 15
.endmacro

;; As <MixByte0>, by a word's second byte from the bottom, and for the last time. It leaves out most of the changes that
;; no one needs any more: those of the first word after the last one's turn, and of the words that the result doesn't
;; have.
;; Parameters:
;;   word = the word's number
;;   table = the register with the table's address
;; Out: d0-d1 = changed, d7 = the number from the table
.macro MixByte1 word, table
    GetHashWord move.l, word, d0
    lsr.l #8,d0
    move.l #$FF,d1
    and.l d0,d1
    asl.l #2,d1
    move.l [0,table,d1.l],d7
    .if (word) < 15
        ChangeHashWord word + 1
    .endif
    .if (word) < 2 || (word) > 12
        ChangeHashWord word + 15
    .endif
.endmacro

;; The frame of <HashBlock>.
.enum HashFrame
    ;; The first 12 words, and the last one. D4, D5 and D6 have those between them.
    WORDS = -$34
    LAST_WORD = -4
    ;; The arguments: where to put the first four words of the result, the block, a number of three longs that is mixed
    ;; in, the high one first, and the address of the four copies of the tables.
    RESULT = 8
    BLOCK = 12
    COUNT_HIGH = 16
    COUNT_MIDDLE = 20
    COUNT_LOW = 24
    TABLES = 28
    ;; Where the registers are kept.
    SAVED = -$4C
.endenum

;; Mixes a block of <HASH_BLOCK_BYTES>, and gives four words of 32 bits: the block's first four with the last four of
;; the mixture, the last one first.
;; In: 4(a7) = the arguments, as <HashFrame> has them
;; Out: d0-d1, a0 = changed
;; Keeps: d2-d7, a1-a7
.proc HashBlock
    link a6,#HashFrame::WORDS
    movem.l d4-d7/a3-a4,-[a7]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [a0],[HashFrame::WORDS,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [4,a0],[HashFrame::WORDS + 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [8,a0],[HashFrame::WORDS + 2 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$0C,a0],[HashFrame::WORDS + 3 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$10,a0],[HashFrame::WORDS + 4 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$14,a0],[HashFrame::WORDS + 5 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$18,a0],[HashFrame::WORDS + 6 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$1C,a0],[HashFrame::WORDS + 7 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$20,a0],[HashFrame::WORDS + 8 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$24,a0],[HashFrame::WORDS + 9 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$28,a0],[HashFrame::WORDS + 10 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$2C,a0],[HashFrame::WORDS + 11 * 4,a6]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$30,a0],d4
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$34,a0],d5
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$38,a0],d6
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [$3C,a0],[HashFrame::LAST_WORD,a6]

    ; The number goes into the first three words before, and into the result's last three after.
    move.l [HashFrame::COUNT_HIGH,a6],d0
    eor.l d0,[HashFrame::WORDS,a6]
    move.l [HashFrame::COUNT_MIDDLE,a6],d0
    eor.l d0,[HashFrame::WORDS + 4,a6]
    move.l [HashFrame::COUNT_LOW,a6],d0
    eor.l d0,[HashFrame::WORDS + 2 * 4,a6]

    ; Mixes the words, two with the first table and two with the second in turn.
    movea.l [HashFrame::TABLES,a6],a0
    lea [a0],a3
    movea.l a3,a4
    adda.l #HASH_TABLE_BYTES,a4

    ; By their lowest byte.
    .repeat 4, GROUP
    MixByte0 GROUP * 4, a3
    MixByte0 GROUP * 4 + 1, a3
    MixByte0 GROUP * 4 + 2, a4
    MixByte0 GROUP * 4 + 3, a4
    .endrepeat

    ; The same by the third byte, with the tables that are turned by it.
    adda.w #2 * HASH_TABLES_BYTES,a3
    movea.l a3,a4
    adda.l #HASH_TABLE_BYTES,a4
    .repeat 4, GROUP
    MixByte2 GROUP * 4, a3
    MixByte2 GROUP * 4 + 1, a3
    MixByte2 GROUP * 4 + 2, a4
    MixByte2 GROUP * 4 + 3, a4
    .endrepeat

    ; By the top byte.
    suba.w #HASH_TABLES_BYTES,a3
    movea.l a3,a4
    adda.l #HASH_TABLE_BYTES,a4
    .repeat 4, GROUP
    MixByte3 GROUP * 4, a3
    MixByte3 GROUP * 4 + 1, a3
    MixByte3 GROUP * 4 + 2, a4
    MixByte3 GROUP * 4 + 3, a4
    .endrepeat

    ; By the second byte. What no one needs any more is left out.
    adda.w #2 * HASH_TABLES_BYTES,a3
    movea.l a3,a4
    adda.l #HASH_TABLE_BYTES,a4
    .repeat 4, GROUP
    MixByte1 GROUP * 4, a3
    MixByte1 GROUP * 4 + 1, a3
    MixByte1 GROUP * 4 + 2, a4
    MixByte1 GROUP * 4 + 3, a4
    .endrepeat

    ; The result.
    move.l [HashFrame::COUNT_HIGH,a6],d0
    eor.l d0,d6
    move.l [HashFrame::COUNT_MIDDLE,a6],d0
    eor.l d0,d5
    move.l [HashFrame::COUNT_LOW,a6],d0
    eor.l d0,d4
    movea.l [HashFrame::BLOCK,a6],a0
    move.l [HashFrame::LAST_WORD,a6],d0
    move.l [a0],d1
    eor.l d0,d1
    movea.l [HashFrame::RESULT,a6],a0
    move.l d1,[a0]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l d6,d0
    move.l [4,a0],d1
    eor.l d0,d1
    movea.l [HashFrame::RESULT,a6],a0
    move.l d1,[4,a0]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l d5,d0
    move.l [8,a0],d1
    eor.l d0,d1
    movea.l [HashFrame::RESULT,a6],a0
    move.l d1,[8,a0]
    movea.l [HashFrame::BLOCK,a6],a0
    move.l d4,d0
    move.l [$0C,a0],d1
    eor.l d0,d1
    movea.l [HashFrame::RESULT,a6],a0
    move.l d1,[$0C,a0]
    movem.l [HashFrame::SAVED,a6],d4-d7/a3-a4
    unlk a6
    rts
.endproc

;; The frame of <MakeHashTables>.
.enum HashTablesFrame
    ;; The arguments: the tables, and where to put the address of the four copies.
    TABLES = 8
    PLACE = 12
    ;; Where the registers are kept.
    SAVED = -$1C
.endenum

;; Gets memory for four copies of the tables, and makes them: one as it is, and the others with each number turned right
;; by 8, 16 and 24 bits.
;; In: 4(a7) = the arguments, as <HashTablesFrame> has them
;; Out: d0 = 0, or the Memory Manager's error, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MakeHashTables
    link a6,#0
    movem.l d3-d7/a3-a4,-[a7]
    subq.l #4,a7
    move.l #4 * HASH_TABLES_BYTES,-[a7]
    jsr [NewPointer,pc]
    movea.l [HashTablesFrame::PLACE,a6],a0
    move.l [a7]+,[a0]
    movea.l [HashTablesFrame::PLACE,a6],a0
    tst.l [a0]
    bne HaveMemory
    subq.l #2,a7
    move.w [MemErr].w,[a7]
    move.w [a7]+,d0
    bra.w Return
    HaveMemory:
    moveq #0,d4
    moveq #HASH_TABLE_COUNT,d3

    ; The table as it is.
    NextTable:
    movea.l [HashTablesFrame::TABLES,a6],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [0,a0,d0.l],a3
    movea.l [HashTablesFrame::PLACE,a6],a0
    movea.l [a0],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [0,a0,d0.l],a4
    clr.w d7
    move.w #HASH_TABLE_BYTES / 4,d2
    NextNumber:
    move.l [a3]+,[a4]+
    addq.w #1,d7
    cmp.w d7,d2
    bgt NextNumber

    ; Turned by 8 bits.
    movea.l [HashTablesFrame::TABLES,a6],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [0,a0,d0.l],a3
    movea.l [HashTablesFrame::PLACE,a6],a0
    movea.l [a0],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [HASH_TABLES_BYTES,a0],a0
    lea [0,a0,d0.l],a4
    moveq #24,d5
    moveq #8,d6
    clr.w d7
    move.w #HASH_TABLE_BYTES / 4,d2
    NextNumberBy8:
    move.l [a3],d0
    lsr.l d6,d0
    move.l [a3]+,d1
    lsl.l d5,d1
    or.l d0,d1
    move.l d1,[a4]+
    addq.w #1,d7
    cmp.w d7,d2
    bgt NextNumberBy8

    ; Turned by 16 bits.
    movea.l [HashTablesFrame::TABLES,a6],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [0,a0,d0.l],a3
    movea.l [HashTablesFrame::PLACE,a6],a0
    movea.l [a0],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [2 * HASH_TABLES_BYTES,a0],a0
    lea [0,a0,d0.l],a4
    moveq #16,d6
    move.b d6,d5
    clr.w d7
    move.w #HASH_TABLE_BYTES / 4,d2
    NextNumberBy16:
    move.l [a3],d0
    lsr.l d6,d0
    move.l [a3]+,d1
    lsl.l d5,d1
    or.l d0,d1
    move.l d1,[a4]+
    addq.w #1,d7
    cmp.w d7,d2
    bgt NextNumberBy16

    ; Turned by 24 bits.
    movea.l [HashTablesFrame::TABLES,a6],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [0,a0,d0.l],a3
    movea.l [HashTablesFrame::PLACE,a6],a0
    movea.l [a0],a0
    move.l d4,d0
    move.l d0,d1
    mulu #HASH_TABLE_BYTES,d0
    swap d1
    mulu #HASH_TABLE_BYTES,d1
    swap d1
    clr.w d1
    add.l d1,d0
    lea [3 * HASH_TABLES_BYTES,a0],a0
    lea [0,a0,d0.l],a4
    moveq #8,d5
    moveq #24,d6
    clr.w d7
    move.w #HASH_TABLE_BYTES / 4,d2
    NextNumberBy24:
    move.l [a3],d0
    lsr.l d6,d0
    move.l [a3]+,d1
    lsl.l d5,d1
    or.l d0,d1
    move.l d1,[a4]+
    addq.w #1,d7
    cmp.w d7,d2
    bgt NextNumberBy24
    addq.l #1,d4
    cmp.l d4,d3
    bgt.w NextTable
    moveq #0,d0
    Return:
    movem.l [HashTablesFrame::SAVED,a6],d3-d7/a3-a4
    unlk a6
    rts
.endproc

;; The frame of <MakeDigest>.
.enum DigestFrame
    ;; The block that takes up the results of the blocks before it.
    RESULTS = -$40
    ;; The arguments: the tables, the address of a long for the address of the four copies, or 0 there to make them,
    ;; the data, where to put the digest, and how many bytes of data there are.
    TABLES = 8
    COPIES = 12
    DATA = 16
    DIGEST = 20
    LENGTH = 24
    ;; Where the registers are kept.
    SAVED = -$5C
.endenum

;; Makes the digest of some data, of whose last bytes those that don't fill a block are left out. The results of four
;; blocks at first, and then of three with the one from before, are a block again.
;; In: 4(a7) = the arguments, as <DigestFrame> has them
;; Out: d0 = 0, or the Memory Manager's error, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MakeDigest
    link a6,#DigestFrame::RESULTS
    movem.l d3-d7/a3-a4,-[a7]
    movea.l [DigestFrame::COPIES,a6],a4
    lea [DigestFrame::RESULTS,a6],a3
    move.l [DigestFrame::LENGTH,a6],d4
    moveq #0,d4
    moveq #0,d5
    move.l [DigestFrame::LENGTH,a6],d0
    asl.l #3,d0
    move.l d0,d6

    ; The length in bits goes in with each block, and one more each time. Only the bytes up to 256 MB count.
    move.l #$10000000 - HASH_BLOCK_BYTES,d0
    and.l [DigestFrame::LENGTH,a6],d0
    move.l d0,[DigestFrame::LENGTH,a6]
    tst.l [a4]
    bne HaveTables
    move.l a4,-[a7]
    move.l [DigestFrame::TABLES,a6],-[a7]
    jsr [MakeHashTables,pc]
    move.w d0,d7
    addq.l #8,a7
    beq HaveTables
    move.w d7,d0
    bra.w Return
    HaveTables:
    moveq #0,d7
    moveq #HASH_BLOCK_BYTES / 4,d3
    NextWord:
    move.l d7,d0
    asl.w #2,d0
    moveq #0,d1
    move.l d1,[0,a3,d0.w]
    addq.l #1,d7
    cmp.l d7,d3
    bgt NextWord
    moveq #0,d7
    NextBlock:
    move.l [a4],-[a7]
    move.l d6,-[a7]
    move.l d5,-[a7]
    move.l d4,-[a7]
    move.l [DigestFrame::DATA,a6],-[a7]
    move.l d7,d0
    asl.w #2,d0
    pea [0,a3,d0.w]
    jsr [HashBlock,pc]
    addq.l #1,d6
    subi.l #HASH_BLOCK_BYTES,[DigestFrame::LENGTH,a6]
    addi.l #HASH_BLOCK_BYTES,[DigestFrame::DATA,a6]
    addq.l #4,d7
    moveq #HASH_BLOCK_BYTES / 4,d0
    cmp.l d7,d0
    lea [$18,a7],a7
    bgt LookAtLength

    ; The block of results is full: its own result starts the next one.
    move.l [a4],-[a7]
    move.l d6,-[a7]
    move.l d5,-[a7]
    move.l d4,-[a7]
    move.l a3,-[a7]
    move.l a3,-[a7]
    jsr [HashBlock,pc]
    moveq #4,d7
    addq.l #1,d6
    lea [$18,a7],a7
    LookAtLength:
    tst.l [DigestFrame::LENGTH,a6]
    bhi NextBlock
    move.l [a4],-[a7]
    move.l d6,-[a7]
    move.l d5,-[a7]
    move.l d4,-[a7]
    move.l a3,-[a7]
    move.l [DigestFrame::DIGEST,a6],-[a7]
    jsr [HashBlock,pc]
    moveq #0,d0
    lea [$18,a7],a7
    Return:
    movem.l [DigestFrame::SAVED,a6],d3-d7/a3-a4
    unlk a6
    rts
.endproc

;; Finds the <FindHashTables::HashTables>.
;; Out: d0 = their address, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc FindHashTables
    lea [HashTables,pc],a0
    move.l a0,d0
    rts

    ; Table 1.

    ;; Snefru's tables: <HASH_TABLE_COUNT> of 256 random numbers, longs.
    HashTables:
    .dbyt $64F9, $001B, $FEDD, $CDF6, $7C8F, $F1E2, $11D7, $1514
    .dbyt $8B8C, $18D3, $DDDF, $881E, $6EAB, $5056, $88CE, $D8E1
    .dbyt $4914, $8959, $69C5, $6FD5, $B799, $4F03, $0FBC, $EE3E
    .dbyt $3C26, $4940, $2155, $7E58, $E14B, $3FC2, $2E5C, $F591
    .dbyt $DCEF, $F8CE, $092A, $1648, $BE81, $2936, $FF7B, $0C6A
    .dbyt $D525, $1037, $AFA4, $48F1, $7DAF, $C95A, $1EA6, $9C3F
    .dbyt $A417, $ABE7, $5890, $E423, $B0CB, $70C0, $C850, $25F7
    .dbyt $244D, $97E3, $1FF3, $595F, $C4EC, $6396, $5918, $1E17
    .dbyt $E635, $B477, $354E, $7DBF, $796F, $7753, $66EB, $52CC
    .dbyt $77C3, $F995, $32E3, $A927, $80CC, $AED6, $4E2B, $E89D
    .dbyt $375B, $BD28, $AD1A, $3D05, $2B1B, $42B3, $16C4, $4C71
    .dbyt $4D54, $BFA8, $E57D, $DC7A, $EC6D, $8144, $5A71, $046B
    .dbyt $D822, $9650, $87FC, $8F24, $CBC6, $0E09, $B639, $0366
    .dbyt $D9F7, $6092, $D393, $A70B, $1D31, $A08A, $9CD9, $71C9
    .dbyt $5C1E, $F445, $86FA, $B694, $FDB4, $4165, $8EAA, $FCBE
    .dbyt $4BCA, $C6EB, $FB7A, $94E5, $5789, $D04E, $FA13, $CF35
    .dbyt $236B, $8DA9, $4133, $F000, $6224, $261C, $F412, $F23B
    .dbyt $E75E, $56A4, $3002, $2116, $BAF1, $7F1F, $D098, $72F9
    .dbyt $C1A3, $699C, $F1E8, $02AA, $0DD1, $45DC, $4FDC, $E093
    .dbyt $8D84, $12F0, $6CD0, $F376, $3DE6, $B73D, $84BA, $737F
    .dbyt $B43A, $30F2, $4456, $9F69, $00E4, $EACA, $B58D, $E3B0
    .dbyt $9591, $13C8, $D62E, $FEE9, $9086, $1F83, $CED6, $9874
    .dbyt $2F79, $3CEE, $E857, $1C30, $4836, $65D1, $AB07, $B031
    .dbyt $914C, $844F, $15BF, $3BE8, $2C3F, $2A9A, $9EB9, $5FD4
    .dbyt $92E7, $472D, $2297, $CC5B, $EE5F, $2782, $5377, $B562
    .dbyt $DB8E, $BBCF, $F961, $DEDD, $C59B, $5C60, $1BD3, $910D
    .dbyt $26D2, $06AD, $B285, $14D8, $5ECF, $6B52, $7FEA, $78BB
    .dbyt $5048, $79AC, $ED34, $A884, $36E5, $1D3C, $1753, $741D
    .dbyt $8C47, $CAED, $9D0A, $40EF, $3145, $E221, $DA27, $EB70
    .dbyt $DF73, $0BA3, $183C, $8789, $739A, $C0A6, $9A58, $DFC6
    .dbyt $54B1, $34C1, $AC3E, $242E, $CC49, $3902, $7B2D, $DA99
    .dbyt $8F15, $BC01, $29FD, $38C7, $27D5, $318F, $604A, $AFF5
    .dbyt $F29C, $6818, $C38A, $A2EC, $1019, $D4C3, $A8FB, $936E
    .dbyt $20ED, $7B39, $0B68, $6119, $89A0, $906F, $1CC7, $829E
    .dbyt $9952, $EF4B, $850E, $9E8C, $CD06, $3A90, $6700, $2F8E
    .dbyt $CFAC, $8CB7, $EAA2, $4B11, $988B, $4E6C, $46F0, $66DF
    .dbyt $CA7E, $EC08, $C7BB, $A664, $831D, $17BD, $63F5, $75E6
    .dbyt $9764, $350E, $4787, $0D42, $026C, $A4A2, $8167, $D587
    .dbyt $61B6, $ADAB, $AA65, $64D2, $70DA, $237B, $25E1, $C74A
    .dbyt $A1C9, $01A0, $0EB0, $A5DA, $7670, $F741, $51C0, $5AEA
    .dbyt $933D, $FA32, $0759, $FF1A, $5601, $0AB8, $5FDE, $CB78
    .dbyt $3F32, $EDF8, $AEBE, $DBB9, $39F8, $326D, $D208, $58C5
    .dbyt $9B63, $8BE4, $A572, $C80A, $28E0, $A19F, $4320, $99FC
    .dbyt $3A37, $C3CD, $BF95, $C585, $B392, $C12A, $6AA7, $07D7
    .dbyt $52F6, $6A61, $12D4, $83B1, $9643, $5B5E, $3E75, $802B
    .dbyt $3BA5, $2B33, $A99F, $51A5, $BDA1, $E157, $78C2, $E70C
    .dbyt $FCAE, $7CE0, $D160, $2267, $2AFF, $AC4D, $4A51, $0947
    .dbyt $0AB2, $B83A, $7A04, $E579, $340D, $FD80, $B916, $E922
    .dbyt $E29D, $5E9B, $F562, $4AF4, $4CA9, $D9AF, $6BBD, $2CFE
    .dbyt $E3B7, $F620, $C274, $6E07, $5B42, $B9B6, $A069, $19BC
    .dbyt $F0F2, $C40F, $7221, $7AB5, $14C1, $9DF3, $F380, $2DAE
    .dbyt $E094, $BEB4, $A210, $1AFF, $0529, $575D, $55CD, $B27C
    .dbyt $A33B, $DDB2, $6528, $B37D, $740C, $05DB, $E96A, $62C4
    .dbyt $4078, $2846, $6D30, $D706, $BBF4, $8E2C, $BCE2, $D3DE
    .dbyt $049E, $37FA, $01B5, $E634, $2D88, $6D8D, $7E5A, $2E7E
    .dbyt $D741, $2013, $06E9, $0F97, $E45D, $3EBA, $B8AD, $3386
    .dbyt $1305, $1B25, $0C03, $5354, $71C8, $9B75, $C638, $FBD0
    .dbyt $197F, $11A1, $EF0F, $08FB, $F844, $8651, $3840, $9563
    .dbyt $452F, $4443, $5D46, $4D55, $03D8, $764C, $B1B8, $D638
    .dbyt $A70B, $BA2F, $94B3, $D210, $EB66, $92A7, $D409, $C2D9
    .dbyt $6883, $8526, $A6DB, $8A15, $751F, $6C98, $DE76, $9A88
    .dbyt $C9EE, $4668, $1A82, $A373, $0896, $AA49, $4223, $3681
    .dbyt $F62C, $55CB, $9F1C, $5404, $F74F, $B15C, $C06E, $4312
    .dbyt $6FFE, $5D72, $8AA8, $678B, $337C, $D129, $8211, $CEFD

    ; Table 2.
    .dbyt $61B0, $B02F, $00E2, $7716, $BF32, $D884, $6FA3, $56FF
    .dbyt $3584, $2720, $5460, $7261, $7828, $C5AE, $2942, $11CF
    .dbyt $4E81, $528B, $DD54, $57A7, $0D9D, $32BE, $AF55, $B23F
    .dbyt $3F86, $99A0, $DBB4, $AF42, $D744, $DC65, $0C93, $ECF0
    .dbyt $E359, $680B, $046D, $F2EF, $1BF2, $4487, $5951, $46D2
    .dbyt $8BDF, $D42B, $2B0D, $38EA, $AC18, $A09F, $73AF, $8D78
    .dbyt $68AE, $BA06, $C5FF, $A500, $8DB3, $6B2D, $A040, $D9B7
    .dbyt $8583, $C012, $B5FC, $22E3, $2397, $14D5, $A795, $C69A
    .dbyt $B43F, $BCDB, $628D, $4AE0, $187A, $5941, $A949, $1C34
    .dbyt $77CB, $9482, $1453, $0C67, $478A, $1253, $754A, $E323
    .dbyt $7EA8, $C1E7, $9087, $BFAF, $D219, $BBE5, $6085, $00CB
    .dbyt $3E69, $40A4, $3B7D, $5F5B, $B95E, $86F7, $08CD, $C2E1
    .dbyt $02F7, $AD77, $40B5, $DAF1, $8E72, $5492, $740F, $A82C
    .dbyt $3094, $F8E8, $C925, $810A, $89FA, $96C6, $7C43, $75D1
    .dbyt $2F36, $B383, $A461, $C74F, $4426, $906D, $2009, $3EDA
    .dbyt $2C41, $DFD8, $D8E0, $6097, $D08B, $1A03, $5EBB, $EA72
    .dbyt $AD56, $0825, $795B, $1388, $7D6F, $4DFE, $E7D9, $F74E
    .dbyt $EC89, $19A1, $82F0, $B55F, $0B70, $FCD4, $C433, $D7C7
    .dbyt $0305, $C3B8, $9CCC, $826E, $9B0A, $5848, $B3A4, $7130
    .dbyt $633D, $24ED, $3DDC, $E217, $B837, $6E76, $0139, $FDAC
    .dbyt $5CA2, $3769, $6BBE, $5B59, $883B, $AEBB, $21D6, $E605
    .dbyt $53B6, $23CD, $F5F1, $CB80, $4ACF, $04C2, $4C3A, $91B4
    .dbyt $DA45, $E998, $B15F, $7B24, $57A7, $4CBC, $674E, $0B1D
    .dbyt $B0D1, $8A3D, $E9D0, $677B, $382F, $9DC0, $3403, $1701
    .dbyt $1A9B, $1B02, $E5DE, $7DA9, $33C4, $A173, $4D1B, $8B0F
    .dbyt $376E, $2F6F, $247E, $2EEE, $27F6, $CFA8, $2814, $E04D
    .dbyt $155A, $E77E, $2592, $483C, $1747, $3143, $9923, $CD46
    .dbyt $DF1A, $06D9, $724F, $69E6, $B76B, $70FA, $B6A5, $36FB
    .dbyt $F4EE, $0951, $EE35, $7EEC, $874D, $B952, $5257, $9C1F
    .dbyt $FEE4, $0F32, $5D4B, $3009, $BC71, $EF8A, $FDAC, $884B
    .dbyt $4B9C, $50CC, $F72B, $B88E, $7B0B, $974C, $ABD3, $CC8C
    .dbyt $58C9, $61C5, $2D73, $4228, $5AFB, $05BF, $AA76, $6227
    .dbyt $76E8, $BDF9, $C70E, $291E, $FB48, $189D, $CAF4, $0A79
    .dbyt $0F29, $8C9E, $9F1C, $F3D3, $658E, $7470, $C2CE, $3B26
    .dbyt $6D04, $D3DF, $8CC7, $808D, $92BD, $43C9, $A88C, $B490
    .dbyt $5B52, $840D, $32D8, $FF58, $D9B2, $7FC8, $0ED2, $2C15
    .dbyt $7A63, $6F5A, $5699, $9E18, $F050, $DBF2, $4267, $5129
    .dbyt $A23C, $2A1A, $9866, $9B19, $1E88, $1540, $D3F5, $89F3
    .dbyt $D164, $F55C, $13CA, $D545, $F3AA, $F0AB, $5FA1, $D0B6
    .dbyt $9AEC, $4908, $A5E5, $3AA2, $E212, $A254, $9D6C, $F60E
    .dbyt $2E90, $1E6B, $1279, $6C36, $C8C2, $83AD, $411D, $2163
    .dbyt $07D7, $E435, $4611, $DE74, $A696, $5A93, $E434, $2660
    .dbyt $26C3, $E57F, $F110, $95F5, $93A9, $8F91, $BA2E, $B74A
    .dbyt $C365, $EE04, $5538, $A7E9, $1D75, $DD3E, $CC31, $53E4
    .dbyt $BB77, $E821, $91B7, $0E44, $0691, $D65E, $DE16, $5CA6
    .dbyt $A378, $C968, $CD13, $34D0, $CE00, $6694, $710C, $283A
    .dbyt $E62D, $C87A, $1C1E, $F97D, $E0AB, $92AA, $B246, $792E
    .dbyt $4FB9, $FADE, $5174, $AC1C, $6968, $2557, $E898, $5537
    .dbyt $45A6, $6DA3, $961F, $4B99, $DC7F, $3CF8, $4902, $020C
    .dbyt $6E17, $FB7C, $C0FD, $8747, $CB8F, $EB6A, $8458, $CEB9
    .dbyt $64BC, $F196, $1021, $AAD6, $50C0, $1FB3, $AEC5, $D175
    .dbyt $864C, $9A22, $7FE3, $851B, $3CB8, $AB33, $319A, $4EFD
    .dbyt $EBC6, $6513, $E1E9, $E164, $48B1, $3585, $8FDD, $A3E2
    .dbyt $36D4, $1D07, $70E1, $9F5D, $C127, $3F39, $836A, $98B1
    .dbyt $A130, $3371, $3A2C, $7881, $0A5D, $1686, $D506, $0150
    .dbyt $05C8, $B68F, $BEF8, $A6C1, $2A82, $0311, $80BA, $4F10
    .dbyt $EA9F, $76CA, $EF80, $CA3B, $D47C, $4755, $BD07, $ED89
    .dbyt $FAC1, $7A95, $399E, $2B56, $16DA, $D26C, $CF2A, $41A5
    .dbyt $6AAD, $B1EB, $81DB, $5EF6, $6CE6, $2D9B, $9EEF, $07FC
    .dbyt $6662, $10BD, $9420, $2049, $F95C, $3962, $19A0, $F4B0
    .dbyt $F2F9, $63B2, $97EB, $7314, $4308, $6466, $1FED, $0DCE
    .dbyt $F83E, $FEDC, $C6E7, $A431, $8ABF, $8E38, $22F3, $45B5
    .dbyt $957B, $5DDD, $FC15, $93BA, $1101, $A9C3, $F622, $BE2A
    .dbyt $EDFE, $7CC4, $09EA, $3D9C, $FF24, $C4D7, $D6D5, $6AF4

    ; Table 3.
    .dbyt $4876, $00CE, $425C, $8FFA, $BEC6, $7996, $D0CC, $610C
    .dbyt $B2A1, $D01D, $ADAE, $8C7A, $0AB5, $D392, $020B, $2E45
    .dbyt $3032, $5588, $8B63, $0249, $9273, $20E4, $2E98, $A92D
    .dbyt $B708, $17DF, $EB68, $58AA, $2031, $86A6, $225D, $0823
    .dbyt $3F66, $BABE, $7E48, $53BF, $6E96, $684E, $E63B, $D63D
    .dbyt $D46E, $C4F8, $4B2E, $89A7, $0CA5, $AD9D, $F0C3, $9E2E
    .dbyt $6D86, $6DFB, $1927, $FE8A, $A4DB, $62D2, $F4C0, $6E25
    .dbyt $8A1D, $B2F9, $AB7E, $0F9E, $FBCB, $5A79, $132B, $6A2A
    .dbyt $7834, $4DA3, $0807, $7B50, $A378, $DA3F, $B0E5, $A681
    .dbyt $94EF, $414F, $AF88, $94C2, $5237, $4B69, $4517, $3E46
    .dbyt $6AA6, $6044, $2FBF, $64FC, $9185, $FFC3, $BC8C, $07E2
    .dbyt $DC11, $196F, $C2DE, $9B41, $76F0, $06B9, $DB39, $3172
    .dbyt $6797, $50DB, $CA65, $5204, $79B1, $AA01, $6B7F, $1DB1
    .dbyt $AA83, $4C35, $9B12, $1507, $6959, $335A, $B66F, $C3D5
    .dbyt $1F7D, $56ED, $F274, $F294, $5D49, $1602, $77B2, $DBE8
    .dbyt $3E92, $EF61, $E0D5, $DDA0, $14EE, $C07F, $BB0C, $3B3E
    .dbyt $BF9A, $46B8, $EE51, $3ACF, $C577, $F6BC, $D162, $DFD9
    .dbyt $0795, $B718, $EC1A, $3895, $68A8, $1EB7, $7C3F, $3C47
    .dbyt $9D1F, $EC76, $C3B6, $1132, $A733, $BDA9, $983A, $D434
    .dbyt $93D7, $99BB, $9ED2, $6670, $00FA, $DC1C, $56BE, $4843
    .dbyt $094C, $A491, $6FF2, $B9C4, $A293, $C933, $2D42, $28EB
    .dbyt $1EF4, $BB77, $069B, $B65C, $A9A0, $2CDA, $8F16, $91D4
    .dbyt $B44F, $0E5E, $8CE7, $A52B, $9F61, $E45F, $492D, $EE16
    .dbyt $D9D9, $27C5, $DA71, $1A09, $47A9, $2AC0, $A522, $7215
    .dbyt $1B10, $011A, $FAEA, $5F7D, $5419, $5DE0, $90CE, $638D
    .dbyt $C4F7, $98EA, $81D6, $2F38, $1D14, $D521, $AE23, $1465
    .dbyt $38D3, $E126, $353E, $A748, $E1C8, $75D3, $7BBB, $B4E7
    .dbyt $0FFB, $E50E, $EF28, $9ABA, $BA99, $7F7C, $50C2, $D887
    .dbyt $C95B, $909A, $6CB9, $FCF0, $DDE9, $D158, $62ED, $7156
    .dbyt $0455, $0467, $EA3D, $807B, $E56A, $E7AD, $FF57, $1C54
    .dbyt $E4C1, $D2B3, $152F, $A2FF, $2101, $A3F3, $7A26, $F9CC
    .dbyt $CFC9, $1280, $2C67, $CBCA, $FC24, $3224, $FE2A, $78D8
    .dbyt $B869, $37A8, $74A2, $F0A2, $9947, $0D8B, $18E2, $C8C6
    .dbyt $F760, $7E0B, $F6AD, $BC85, $58C5, $4E74, $CBF1, $C214
    .dbyt $0E8F, $B14A, $C0B8, $4500, $C8A7, $5462, $645F, $CF5D
    .dbyt $4AB4, $8466, $D6A3, $E3FE, $95F5, $7A20, $4C4D, $B0A1
    .dbyt $430D, $C782, $85A4, $44BD, $885E, $7DE9, $AC3C, $AFEC
    .dbyt $634B, $0A39, $C1EC, $3903, $D58A, $E2AB, $4FF6, $5B71
    .dbyt $B381, $952F, $1753, $47F6, $E752, $3F97, $E9F9, $7C89
    .dbyt $DF94, $13DD, $72B3, $692C, $9740, $CA84, $80D1, $70F7
    .dbyt $0B4E, $3012, $A056, $B39C, $CC15, $1BE1, $37E6, $CC60
    .dbyt $E29D, $6F52, $0DBC, $8D3C, $3C1B, $188E, $39CA, $23AE
    .dbyt $D705, $B831, $89DC, $EA36, $A8F3, $7763, $4D4A, $51EF
    .dbyt $5E02, $FDF2, $5F09, $FAFD, $36AA, $356C, $719E, $E617
    .dbyt $5AE1, $9F1E, $3DDF, $4973, $4EB0, $AC83, $7F35, $97F4
    .dbyt $318E, $A153, $32D0, $F8A5, $1646, $9319, $FDAB, $74CD
    .dbyt $1CFE, $8340, $2689, $1F59, $517A, $87EE, $6687, $40DE
    .dbyt $44FD, $AE4C, $55FF, $C61B, $70F8, $8E90, $A103, $ED29
    .dbyt $B18B, $9DE6, $B9AF, $26C8, $1284, $59F1, $CD29, $BF27
    .dbyt $4138, $039B, $F5AC, $AB05, $4044, $43CB, $F882, $A010
    .dbyt $7572, $736A, $4650, $8811, $D270, $214D, $61E4, $0B55
    .dbyt $2390, $5ED6, $6021, $0C22, $290A, $8568, $D8C7, $5CC9
    .dbyt $B591, $346D, $591E, $B5E5, $1025, $2DAF, $96EB, $65DC
    .dbyt $A61C, $3699, $8318, $6728, $1141, $7664, $DEDA, $D7AC
    .dbyt $337B, $9CB0, $87BA, $2B8F, $735A, $F375, $C66B, $E857
    .dbyt $E3DD, $296B, $3445, $C14B, $C70E, $3D7E, $24FC, $E03B
    .dbyt $86E8, $EB08, $25CF, $FB93, $CED4, $8A9F, $D36D, $F5B4
    .dbyt $3AD8, $10C1, $570F, $82D0, $8EE3, $D9C7, $BD6C, $CD8C
    .dbyt $2B20, $DE98, $E813, $4AE3, $2880, $42B2, $2AB7, $C530
    .dbyt $1A54, $9237, $F343, $8106, $0130, $BE6E, $F900, $4F5B
    .dbyt $5BBD, $F7D7, $0358, $8B0D, $F12C, $05B5, $8DCD, $A842
    .dbyt $5336, $0913, $9A64, $F178, $2706, $6C51, $0504, $57B6
    .dbyt $9CE0, $E91F, $5C75, $9686, $659C, $CE0F, $827C, $240A
    .dbyt $3BC4, $253A, $ED8D, $F4D1, $7D79, $22A4, $849F, $6BF5

    ; Table 4.
    .dbyt $3A13, $DB47, $0FA7, $3FED, $F597, $74B2, $A82D, $2E39
    .dbyt $1B01, $C668, $BA41, $E59E, $696D, $3AEE, $973F, $5F48
    .dbyt $E1E9, $E028, $9023, $7B57, $6467, $E6C7, $E080, $FBA8
    .dbyt $3C77, $1A13, $BF9D, $F688, $2C3E, $B876, $E4EA, $C142
    .dbyt $D824, $0C0F, $31CE, $FD5C, $8BF3, $76DA, $CDEC, $51AB
    .dbyt $4D49, $19C6, $C35F, $2904, $EDBF, $EB08, $DD7C, $0A6F
    .dbyt $74D3, $3B98, $D7D5, $B0C0, $E300, $84FD, $B861, $A6D5
    .dbyt $3BCC, $8C91, $BBB7, $17A6, $575C, $5D74, $F1DD, $F1A4
    .dbyt $4B3D, $5C64, $1508, $DDBB, $76ED, $5317, $52E0, $C463
    .dbyt $1014, $4197, $EB5B, $A202, $4160, $B1F0, $BC94, $6A7C
    .dbyt $AC4B, $70D8, $4AB4, $A424, $9B6A, $C0AC, $35DC, $D9A5
    .dbyt $AA30, $2BC9, $D6EB, $FEEB, $065E, $EAB7, $55B9, $9035
    .dbyt $683A, $010E, $421F, $10D0, $21C6, $A980, $C863, $78C1
    .dbyt $7DEE, $B734, $B1C8, $301F, $C52F, $2D2C, $862B, $FF7D
    .dbyt $A962, $9441, $A3D9, $7F59, $1718, $BD01, $C683, $5582
    .dbyt $B0FE, $00FF, $190C, $9F73, $5BD7, $56EC, $8847, $F2D4
    .dbyt $11C4, $DF51, $B288, $068C, $AE2E, $28B3, $56B6, $3610
    .dbyt $5A12, $3EBA, $6E0F, $8906, $03BC, $6649, $2809, $3C14
    .dbyt $7E48, $8685, $4338, $E49F, $FBE7, $1358, $D571, $E30C
    .dbyt $0816, $12F1, $820A, $C972, $9999, $228F, $A633, $DE9A
    .dbyt $C7D2, $464C, $8452, $73BF, $7B36, $16DB, $1FAF, $02AA
    .dbyt $B99C, $A0B4, $D1D4, $F7D9, $E7A3, $D060, $651B, $50F2
    .dbyt $7272, $AA69, $B3DA, $9753, $EFE4, $0D1E, $9443, $779D
    .dbyt $33FA, $8F1A, $47BA, $8EDD, $F789, $9965, $3F55, $57C2
    .dbyt $C99E, $3526, $44AA, $D554, $1E10, $F3D6, $EE9A, $0BB6
    .dbyt $8D79, $9DD2, $B5AC, $CF7E, $9F21, $5E05, $D054, $2A5F
    .dbyt $F37D, $D6FE, $6691, $6C36, $045D, $1E4A, $9C1E, $EF1B
    .dbyt $3757, $7120, $803C, $CB19, $96CD, $593A, $F968, $A7CE
    .dbyt $22CB, $60EA, $EC7B, $6803, $26A4, $1855, $D2A5, $CA15
    .dbyt $F404, $2FA2, $1806, $CD87, $9EAB, $BEB1, $5840, $95FC
    .dbyt $2AB8, $4071, $38EF, $F83F, $61A1, $C812, $142A, $61C5
    .dbyt $FFA8, $0F8A, $4511, $8A9C, $2965, $7262, $FDE6, $2786
    .dbyt $50F8, $A50A, $D94F, $7CA1, $CA02, $E8C4, $F06F, $E9F5
    .dbyt $5FE8, $1C0B, $858A, $5277, $B4E3, $4DA7, $E9CF, $E7CA
    .dbyt $8AFC, $CCFA, $8FE1, $7E50, $A7BD, $B97A, $530B, $C7DE
    .dbyt $818C, $67E2, $A2D8, $442D, $3646, $1D93, $91F6, $982A
    .dbyt $0193, $3D2B, $2D51, $BF38, $EA87, $B678, $398B, $7909
    .dbyt $5C2C, $0366, $CBAE, $31FB, $6A19, $343D, $FC1A, $42DF
    .dbyt $7856, $AF37, $7FFF, $ACCC, $6350, $26D1, $5D84, $FA46
    .dbyt $E259, $0ECD, $62F2, $F423, $B6BB, $BC32, $9D8F, $4C96
    .dbyt $C464, $374E, $4E69, $838D, $5E9B, $BB94, $02C1, $435A
    .dbyt $BEE5, $2190, $B7DE, $246C, $40FB, $6D99, $6FAD, $D84B
    .dbyt $3495, $E143, $6CB3, $1B07, $CE25, $5B5E, $798E, $49C3
    .dbyt $321D, $8B8E, $3D53, $C3E7, $D303, $D3E4, $DC0D, $936A
    .dbyt $30F5, $6FDC, $C0A2, $4ED7, $4998, $09B9, $2774, $B4B5
    .dbyt $A1E2, $9EE6, $A007, $DCE0, $0E31, $4AAD, $1D82, $E21C
    .dbyt $984E, $9B2F, $E87A, $AD25, $6D17, $EC2E, $AFF1, $116D
    .dbyt $C258, $CEA3, $2B45, $A161, $87FD, $45F9, $C190, $6944
    .dbyt $2EB1, $D275, $4CA0, $A392, $1CC2, $FC29, $6B8D, $1F6E
    .dbyt $4F4D, $7AC8, $DF5A, $F9E1, $0939, $96F8, $DA9F, $87B0
    .dbyt $E6BE, $80E9, $7378, $3340, $1626, $65EF, $5428, $F545
    .dbyt $71CA, $B55D, $AD6B, $4B52, $F632, $B3E5, $D43B, $ED3C
    .dbyt $92F9, $C2AE, $A57F, $6B1D, $0A05, $6E84, $20F7, $634D
    .dbyt $7CC7, $B230, $0535, $9A33, $8976, $1522, $12D1, $644F
    .dbyt $CC27, $A883, $48B0, $8D18, $131C, $D431, $1A4C, $D789
    .dbyt $0D70, $5ABC, $25B2, $3879, $E5F4, $7D56, $246C, $BA27
    .dbyt $6781, $82F7, $4644, $AB3B, $7A15, $7595, $0729, $540D
    .dbyt $23A9, $85D3, $5166, $C55B, $0085, $4F6B, $0B86, $DABD
    .dbyt $75F0, $0711, $F2DF, $D1B8, $BDC5, $EEF4, $8EB5, $929B
    .dbyt $0C96, $08AF, $DE75, $25CB, $FE37, $47E8, $ABDB, $587F
    .dbyt $9AD0, $48F3, $F842, $043E, $8C73, $2070, $2F22, $91A9
    .dbyt $CFD6, $0516, $FA34, $818B, $7720, $14A0, $3E6E, $3200
    .dbyt $83A6, $62E3, $707E, $9C81, $600E, $2C7B, $A44A, $88BE
    .dbyt $59C3, $F0F6, $95C9, $2321, $9392, $39CF, $DBC0, $AE67

    ; Table 5.
    .dbyt $7F19, $B458, $E0C3, $EBFB, $6D37, $05F2, $2F95, $D838
    .dbyt $5E6E, $1A99, $A155, $5BA3, $35ED, $5DB1, $E8B8, $90EC
    .dbyt $3E2E, $0767, $1606, $476F, $848F, $E1AA, $8D0E, $A0C7
    .dbyt $F829, $8704, $FAE6, $BCBD, $97E1, $59D8, $82EF, $B64C
    .dbyt $B0D0, $76AF, $2072, $4D94, $6B27, $2980, $6F16, $8F44
    .dbyt $24D6, $3BD5, $6A3C, $A1A4, $3F4C, $8917, $B2A1, $3556
    .dbyt $EF26, $CAC8, $EC02, $845F, $E6FE, $E650, $4E77, $387C
    .dbyt $142F, $85FC, $B16F, $3DC4, $54FC, $C6D6, $78B0, $A702
    .dbyt $4548, $D6F5, $0A69, $4BAD, $2BA2, $1BE4, $680A, $E09B
    .dbyt $1E3A, $B1F8, $6E36, $6CE6, $9F8D, $324F, $9B5E, $8C89
    .dbyt $395C, $06F0, $BB53, $DA09, $E763, $D196, $DA6A, $0AF1
    .dbyt $0870, $E477, $CB40, $5E22, $EB44, $B890, $D13E, $7442
    .dbyt $0365, $6BD0, $C23B, $1E23, $D9DD, $8BDB, $4375, $0EB7
    .dbyt $0B73, $40EE, $ACA4, $4A07, $1DE2, $A6CA, $2AEC, $4E0E
    .dbyt $A52B, $4927, $615A, $7A72, $CD62, $01CF, $CEFF, $B3A8
    .dbyt $8EC7, $E735, $918E, $4254, $EE9F, $128C, $8820, $08EA
    .dbyt $E21F, $F474, $0DE5, $BEF6, $8FC4, $ABD7, $A7DB, $5830
    .dbyt $87C6, $0D18, $7E9B, $0B4A, $B3AF, $3775, $8BD3, $730F
    .dbyt $D6B3, $7088, $9A7B, $9655, $F2A8, $30C1, $8696, $4161
    .dbyt $D7AD, $FD3C, $2335, $5C73, $94C1, $C25B, $1ABA, $5ADA
    .dbyt $D0F1, $7D06, $9CF8, $8081, $2E07, $7586, $A91B, $036C
    .dbyt $119E, $7119, $80B9, $0945, $C3D2, $B09D, $B5A0, $DD66
    .dbyt $E1C9, $FC1B, $3094, $A484, $2688, $EA8E, $92A7, $63C0
    .dbyt $A62C, $F637, $2D56, $97EB, $5C66, $025E, $17F4, $672C
    .dbyt $25BB, $ED11, $3691, $52E8, $CC4E, $3FD4, $DDDE, $D33D
    .dbyt $B4C0, $C34E, $4490, $6D93, $50CF, $2DD2, $311C, $7EA6
    .dbyt $6728, $EE1E, $60E9, $57CC, $37B4, $A346, $ED09, $D53F
    .dbyt $4014, $B9AC, $AE41, $D047, $6311, $2CBC, $F146, $B700
    .dbyt $66F2, $9B2B, $6C85, $AE6E, $AB04, $78ED, $526B, $3EA0
    .dbyt $7B7C, $C0FE, $004F, $B260, $FECE, $BD34, $F959, $FBB8
    .dbyt $B947, $101F, $8CC2, $39BA, $BA74, $158F, $F31E, $6936
    .dbyt $DCF5, $3152, $E9DA, $C810, $F023, $D4CB, $3D30, $DBCD
    .dbyt $997E, $4FFA, $B8C5, $F382, $BF08, $E9EF, $E40B, $942F
    .dbyt $74BC, $DC97, $FF99, $79CE, $3CEB, $F179, $29A5, $6068
    .dbyt $A2E4, $6812, $2C5B, $2EBE, $FC86, $7239, $1952, $AD71
    .dbyt $90B7, $1C6D, $C6CD, $AC03, $C539, $BFA2, $F660, $20A5
    .dbyt $C84A, $647B, $69DC, $1691, $5951, $191D, $D438, $6670
    .dbyt $8576, $AF41, $E34D, $88A9, $72E7, $A87E, $D331, $92C6
    .dbyt $286C, $560D, $5D81, $1F51, $0542, $FE85, $C0B6, $2321
    .dbyt $38A3, $817F, $5B0F, $279C, $898C, $62B4, $A317, $6F2E
    .dbyt $34AA, $9595, $E51D, $D29A, $21D5, $B5F4, $F5F3, $24F7
    .dbyt $4880, $C4B2, $9D57, $A54B, $B600, $D7D3, $DFF6, $E29E
    .dbyt $1F93, $36F3, $AD7A, $D9B0, $753F, $340B, $A07F, $3CE9
    .dbyt $554B, $8313, $C7B1, $2A3E, $81F7, $E332, $0F12, $4429
    .dbyt $7D25, $0CB3, $9667, $0F8A, $7661, $33A1, $8AAB, $9D8B
    .dbyt $CA8A, $F06B, $DB13, $CCFF, $AF97, $E8DE, $4110, $1DF9
    .dbyt $4B01, $9125, $71DF, $F81A, $182D, $DE87, $4245, $F7DF
    .dbyt $DEEE, $7F31, $4FBD, $FA16, $019A, $5020, $9354, $464D
    .dbyt $1518, $54E3, $FB64, $9A62, $1CB2, $2805, $BE84, $8A83
    .dbyt $3B49, $CD76, $770D, $AA92, $732A, $BB24, $FDD1, $9E98
    .dbyt $D2E8, $0043, $4789, $A92D, $5858, $7BC9, $490C, $3A78
    .dbyt $7C9D, $453A, $7998, $BA57, $A4B5, $6A7D, $95E3, $9FB9
    .dbyt $27AE, $C7D9, $9887, $4CDC, $53AC, $7C59, $6405, $438D
    .dbyt $C424, $2149, $126D, $2226, $1B71, $CBC2, $338B, $86B6
    .dbyt $C992, $F9FD, $4CFB, $F564, $BC9C, $8D5A, $627D, $5FBB
    .dbyt $D53D, $2B14, $5F68, $98B5, $2221, $250A, $F4D9, $65E1
    .dbyt $3AE0, $48E0, $C1BF, $6E9F, $02A9, $9C2A, $4DF9, $827A
    .dbyt $0CF0, $14E7, $13D7, $180C, $5732, $2F63, $4650, $FFAB
    .dbyt $0EFD, $C5E2, $061A, $13D1, $07FA, $55DD, $F7CC, $C1AE
    .dbyt $7A03, $EC48, $7078, $1128, $CFCA, $9340, $BD34, $5153
    .dbyt $9E83, $8EBF, $6522, $613B, $565F, $5333, $1015, $CEC5
    .dbyt $4A79, $EFC3, $5AA6, $A25D, $0982, $2615, $D8D8, $7765
    .dbyt $B75D, $9908, $A8EA, $DF5C, $5133, $1769, $EACB, $CFA7
    .dbyt $04BE, $F26A, $32C8, $0401, $AAD4, $C9E5, $8343, $E51C

    ; Table 6.
    .dbyt $B98F, $D895, $BD66, $8A92, $B89A, $BB2E, $FA0A, $5642
    .dbyt $DE5B, $9B33, $1E37, $6359, $F33A, $FD57, $A71E, $B7F9
    .dbyt $91AA, $4213, $E7CE, $2415, $D0A3, $670D, $CB80, $A1AE
    .dbyt $C43C, $6E9A, $3452, $7F29, $9A9F, $DA8A, $1B88, $A685
    .dbyt $0CF9, $E49D, $E26D, $6AA6, $1F4E, $4CEB, $A090, $3CC1
    .dbyt $7CCC, $43E7, $4620, $0708, $7608, $2BB6, $DAF5, $1132
    .dbyt $7E26, $B08E, $21B5, $EE04, $3967, $D13E, $9DD8, $46DC
    .dbyt $3717, $ACD9, $8A93, $7A2C, $841F, $9452, $4B35, $146D
    .dbyt $5EF1, $EB70, $3B6B, $8490, $78A1, $BDBC, $1DAE, $9AB8
    .dbyt $075E, $A424, $2A42, $3DFC, $7003, $B181, $9694, $D7B1
    .dbyt $949B, $F531, $E64D, $2745, $B591, $C6C2, $0989, $C23B
    .dbyt $25AD, $B2DE, $FD1C, $A88B, $CF50, $374D, $D816, $6830
    .dbyt $5284, $1F00, $3EB1, $99DA, $FC8C, $1E26, $AD7A, $AFBA
    .dbyt $F938, $CCA7, $2912, $D5C0, $1125, $3A79, $28F3, $93ED
    .dbyt $267B, $10F8, $F406, $012A, $EA0F, $60F5, $43A8, $3F20
    .dbyt $0232, $821D, $83EA, $9893, $352A, $890C, $E8DA, $5734
    .dbyt $7A29, $5DE6, $44EE, $6C0F, $7D63, $F1F1, $5A4C, $3E62
    .dbyt $CE92, $5036, $81F7, $CF09, $54DE, $17D4, $4DFD, $0D63
    .dbyt $03FB, $2022, $73C1, $9676, $8E41, $4782, $3D5A, $8C53
    .dbyt $E3CD, $09A1, $042E, $2EFD, $1957, $0EB0, $C3E4, $FBEE
    .dbyt $AB14, $8384, $B2BC, $1205, $4E5C, $778F, $5B97, $DFF2
    .dbyt $E477, $9DFB, $FB59, $A255, $0F76, $9E69, $4162, $4950
    .dbyt $F810, $E1D3, $8515, $19D7, $2F54, $B97E, $93E7, $855E
    .dbyt $599D, $AD4C, $2D58, $F07F, $D1CA, $26A0, $0D2B, $C9EF
    .dbyt $458E, $36A5, $6840, $9CB3, $6F7E, $E7A2, $F6CF, $B3A8
    .dbyt $0EDF, $F3A4, $2CC3, $72CE, $9F69, $DB49, $63A0, $E87D
    .dbyt $7B5D, $B888, $C547, $7171, $3605, $5F60, $A6E5, $1516
    .dbyt $3171, $FF98, $12F4, $4DC8, $CAD7, $751F, $DFAC, $B6CD
    .dbyt $7F31, $0AB7, $D56C, $38E3, $66D0, $41C5, $6A18, $0BF0
    .dbyt $0833, $FAEA, $47EF, $1A6F, $1600, $2174, $A8E1, $5C77
    .dbyt $F52F, $30CA, $D621, $E99F, $E13F, $51B9, $8BF6, $7DF7
    .dbyt $487D, $9510, $4298, $ECBD, $01DD, $A7FF, $BA3E, $083C
    .dbyt $DD3D, $32D8, $E5B6, $D61A, $1CDC, $D2E4, $50D2, $D975
    .dbyt $53FF, $AAF6, $AF68, $7BB4, $6595, $293A, $5160, $C7DD
    .dbyt $5DF2, $86AB, $D2A2, $97C9, $13D5, $BAE1, $156F, $7007
    .dbyt $0A1B, $28BB, $88B0, $4F9C, $DC27, $4AE9, $2349, $64E8
    .dbyt $40A9, $2D17, $6C9C, $B561, $5CE6, $8106, $0BFE, $4037
    .dbyt $BFB7, $8B4B, $67CB, $DE41, $B001, $2519, $C178, $04D1
    .dbyt $EB45, $1C97, $69B2, $FC28, $33E8, $556A, $CD09, $9265
    .dbyt $9579, $C49B, $E9C4, $8ECB, $BB4A, $9F8D, $B16E, $EA73
    .dbyt $D773, $F958, $6011, $D33F, $9E87, $A354, $182C, $B486
    .dbyt $9822, $5296, $A46A, $E5FA, $3C61, $8D5F, $BC81, $5340
    .dbyt $3AD4, $BF66, $EC70, $7EE0, $6234, $7C1B, $5664, $06C7
    .dbyt $C0AB, $5A51, $1A1A, $DC18, $AEC9, $45A9, $10D1, $915B
    .dbyt $6D23, $CB0E, $A5FC, $CEB5, $FFBE, $4899, $FEBB, $DD1C
    .dbyt $B60E, $61EC, $279E, $447B, $570B, $A0BF, $7707, $8778
    .dbyt $6BC0, $1638, $4C4B, $1802, $F0A4, $8087, $8C3B, $E60A
    .dbyt $D3E2, $5467, $5574, $1D0B, $714F, $C59E, $4A0C, $E2AF
    .dbyt $9B8D, $35DF, $49D3, $3143, $38BD, $7603, $6EED, $F794
    .dbyt $2448, $5823, $89D9, $884F, $20F0, $628C, $82F8, $ABAA
    .dbyt $DB28, $D056, $EF19, $1BE2, $EDC8, $2F4E, $F2EB, $2AD5
    .dbyt $9CD6, $0C39, $AA55, $595C, $BE86, $BE12, $A9BF, $F272
    .dbyt $E0A5, $FE5A, $5F82, $4B46, $C256, $C114, $F753, $786C
    .dbyt $3013, $D4FE, $79A7, $652B, $327F, $F64A, $C7C5, $E07A
    .dbyt $99C6, $4E68, $2265, $A92D, $2E7C, $6BC3, $61E9, $0247
    .dbyt $97E0, $8FCC, $80C7, $74D6, $B436, $A5F3, $8FC2, $39A3
    .dbyt $AC46, $F825, $06DB, $79C4, $7583, $05D0, $F1A6, $E37C
    .dbyt $B799, $BCB2, $D430, $5E6E, $90B8, $3B11, $C602, $66DB
    .dbyt $92AF, $CA91, $648A, $C06B, $CC51, $6948, $A143, $23F4
    .dbyt $5844, $7321, $3F0D, $5B64, $7204, $CD83, $D972, $1389
    .dbyt $C9B4, $2CCF, $A375, $EF80, $A2EC, $6D35, $17BA, $C32F
    .dbyt $87E3, $03E5, $1485, $34BE, $00B9, $AE27, $4F1D, $903D
    .dbyt $EE39, $F45D, $052D, $EDD2, $745F, $6F44, $86FA, $C801
    .dbyt $8DB3, $22AC, $B324, $0FC6, $2B96, $33AD, $C88B, $001E

    ; Table 7.
    .dbyt $D93B, $928F, $15FC, $CA5F, $1FEE, $C53E, $780A, $03EB
    .dbyt $C2EA, $8AD0, $5465, $EE0D, $483F, $EDAA, $9DAF, $59F1
    .dbyt $B877, $B015, $595C, $8F9B, $7CB6, $71DB, $EB80, $0ECB
    .dbyt $0421, $C47A, $02B9, $7B8C, $BAB4, $D553, $ADC7, $45BA
    .dbyt $7DDA, $F8B1, $D5CF, $B16C, $5338, $AF82, $D047, $8D81
    .dbyt $8D9B, $344D, $4407, $4BC5, $4CC5, $1188, $000F, $6DA7
    .dbyt $BBE4, $4DD7, $9C4B, $D055, $B062, $B296, $5D41, $6BAC
    .dbyt $9334, $EBBF, $8A9F, $A94F, $D625, $5C6A, $7BF5, $88E4
    .dbyt $A64E, $533C, $B958, $FAF6, $56D5, $1E9D, $5275, $E669
    .dbyt $87E6, $A8A2, $5CC0, $1061, $BFF2, $2B60, $C811, $BAC4
    .dbyt $AC1A, $6832, $A1B3, $D459, $E9C2, $138E, $1B18, $EC64
    .dbyt $C6FD, $1422, $DA98, $9842, $FD30, $3658, $F7DD, $9FA0
    .dbyt $C393, $2695, $9F81, $ABAE, $6039, $62C0, $6416, $6949
    .dbyt $A037, $0B18, $4FF4, $38D2, $996D, $1F00, $3D64, $DB4C
    .dbyt $1E67, $5AD6, $CFD0, $1D47, $901E, $3F57, $C9A5, $41E9
    .dbyt $9208, $8213, $756F, $FF3A, $2151, $0AB8, $8357, $A4B9
    .dbyt $17F3, $DE8B, $3471, $2730, $DEBC, $E78A, $BE2D, $5E20
    .dbyt $CEF7, $C039, $97FB, $F79F, $0BF9, $6197, $8682, $4768
    .dbyt $AEF8, $350B, $2988, $E1EF, $43F0, $2D34, $4B3E, $8E78
    .dbyt $D74A, $676D, $7F76, $F0BE, $2FD3, $1CFD, $7073, $D97C
    .dbyt $011F, $000F, $6E9A, $B3C6, $B66B, $7A09, $4D1D, $17AF
    .dbyt $57BF, $312D, $72A2, $77FF, $4229, $568D, $5F50, $EA26
    .dbyt $1CB0, $E854, $EA95, $E9BB, $2DEF, $E340, $207B, $B41B
    .dbyt $25CA, $FC2E, $14C4, $B602, $F179, $06BD, $3B52, $A135
    .dbyt $0A89, $A094, $ECB7, $7523, $F6C8, $A648, $6F70, $8BB4
    .dbyt $3CFE, $1AE1, $0536, $1680, $58D2, $3767, $396A, $7373
    .dbyt $5045, $15CF, $802A, $40A4, $4540, $9CD8, $18E7, $707D
    .dbyt $6BBB, $D2E0, $D290, $095E, $B3B2, $2117, $66CD, $843F
    .dbyt $8904, $7FB0, $A98F, $3E71, $FAA1, $D1DE, $0D26, $B96E
    .dbyt $5159, $CC04, $F0C3, $CEFA, $3F0E, $6F14, $FC94, $04C1
    .dbyt $F203, $95E7, $11AB, $97ED, $76C1, $CD19, $2620, $199E
    .dbyt $302B, $0711, $36FF, $FBCE, $CB7D, $3212, $8878, $A2AB
    .dbyt $AB24, $579C, $388D, $12DF, $DDD8, $9601, $63C6, $AC90
    .dbyt $22E1, $BE05, $3EAA, $054A, $9E54, $83A1, $1AD1, $0CD5
    .dbyt $6A19, $48B5, $4A9E, $6C52, $B1A9, $C843, $9431, $20AD
    .dbyt $19DB, $E5FB, $AAA7, $661D, $F406, $24B2, $F5AE, $9056
    .dbyt $CA1C, $65CA, $035B, $7D46, $A722, $39E8, $072E, $3C29
    .dbyt $4E84, $2F75, $BCAC, $A303, $162C, $9A4B, $BDF6, $44F3
    .dbyt $6C35, $DC86, $2E92, $F536, $EF4F, $2537, $06E8, $6EF9
    .dbyt $8F68, $A5E5, $D35A, $426B, $5BF1, $5B50, $E33D, $BD31
    .dbyt $C71B, $AAB7, $77E5, $D76F, $98CB, $4A91, $27EC, $28F0
    .dbyt $9A17, $D3A6, $68A3, $870E, $3515, $FD77, $914D, $3AC3
    .dbyt $339D, $E425, $84FA, $BCEC, $F999, $5F10, $0EA8, $3D27
    .dbyt $FBB1, $897E, $DB28, $552A, $C561, $C3E3, $E710, $C993
    .dbyt $326E, $DF51, $1043, $D8D1, $239C, $0DA8, $2B55, $BB08
    .dbyt $2C0C, $DD5C, $2891, $3B5D, $553C, $0F45, $C144, $64CC
    .dbyt $40AD, $79A9, $4101, $937F, $3A97, $5D87, $0C63, $C144
    .dbyt $82EB, $B5C9, $7387, $85F2, $D469, $5466, $C0A6, $C6A5
    .dbyt $B77A, $5838, $7AD9, $2ADA, $B413, $4641, $6985, $7862
    .dbyt $E88B, $8CF7, $71BD, $7C33, $5E0D, $9EBC, $ED66, $8192
    .dbyt $318C, $02FE, $A8A4, $6306, $CD0B, $8070, $08B8, $4FF5
    .dbyt $4912, $EFEA, $0F32, $4C21, $5A23, $5299, $C474, $FEF8
    .dbyt $6DD7, $1B2B, $E5CE, $081F, $DC46, $B72C, $E086, $F1DC
    .dbyt $7E4C, $915A, $13DC, $5072, $8133, $F376, $A3D6, $F4D4
    .dbyt $95DE, $6A1A, $E142, $9DE2, $A427, $F283, $79E2, $863D
    .dbyt $8BD4, $E007, $CC7F, $B824, $F3CC, $519A, $E6DF, $F984
    .dbyt $B596, $2274, $B27E, $721C, $3709, $491E, $24B5, $C7B3
    .dbyt $9614, $AE98, $6256, $DACD, $A5BA, $C2C2, $F853, $BFD9
    .dbyt $FF60, $2CDD, $D800, $F665, $47ED, $CF28, $9B6C, $4363
    .dbyt $8502, $CB79, $E248, $A7C7, $EE05, $7EE6, $655D, $23F4
    .dbyt $1DBE, $D63B, $FE83, $29B6, $8C7C, $990C, $AF49, $9BFC
    .dbyt $DF72, $742F, $123A, $30A3, $D12F, $76EE, $E48E, $AD16
    .dbyt $46A0, $E20A, $618A, $945B, $09E3, $604E, $A2C9, $2ED3
    .dbyt $745F, $4E7B, $675E, $3385, $8EE9, $18C8, $2AE0, $0189

    ; Table 8.
    .dbyt $E43B, $C2FC, $1229, $ED8E, $4F74, $3AF7, $A1D9, $0A44
    .dbyt $D51F, $3652, $6C2B, $5151, $4845, $6E63, $608E, $1EE6
    .dbyt $CB68, $533F, $0DF3, $FFB6, $9806, $480E, $D4FC, $0B8A
    .dbyt $6744, $FD20, $05A4, $1439, $AF81, $F716, $6142, $D23B
    .dbyt $86BE, $AB77, $2480, $4C36, $3479, $31F4, $F94F, $39E9
    .dbyt $AD0F, $C8D4, $EC12, $FABD, $D80D, $62FF, $7870, $1FFD
    .dbyt $6676, $D69A, $9E8D, $43A3, $1357, $9784, $2F95, $4559
    .dbyt $58AF, $1273, $1499, $DD05, $1AFA, $E57C, $0F7F, $A44D
    .dbyt $09CC, $A09E, $30A0, $9955, $51FF, $F0DC, $BE94, $927D
    .dbyt $1831, $11BB, $4E26, $0EDA, $97D7, $8392, $3252, $2899
    .dbyt $F47C, $3BCD, $FFE7, $B89F, $E8AB, $9B7E, $6F8A, $4BCF
    .dbyt $2BE5, $CDA0, $D1B1, $F9A9, $7A16, $C13E, $B269, $DC5B
    .dbyt $B072, $D90A, $C6A5, $F5E5, $DBB9, $A2F1, $7F25, $698C
    .dbyt $82B2, $6702, $72EA, $8FD3, $B6DF, $3C33, $BF20, $2C2E
    .dbyt $E551, $5296, $F500, $81D7, $8F3C, $9E62, $C487, $1CEB
    .dbyt $B1BB, $1372, $46C8, $7A23, $EB14, $B204, $876F, $9D74
    .dbyt $4208, $08AD, $8D4D, $FCF2, $93F1, $22C0, $555B, $E932
    .dbyt $5BB0, $6B4E, $4190, $ACC9, $A922, $754A, $1036, $1AB2
    .dbyt $CEED, $636E, $7418, $C40C, $BBDE, $01FE, $11AA, $09F5
    .dbyt $5207, $0491, $73B6, $666A, $62CB, $8690, $3619, $20D9
    .dbyt $164C, $A1A1, $FD6C, $EA08, $1D3D, $823C, $3EC9, $6AAB
    .dbyt $4A1B, $7380, $6A1A, $0F67, $A05D, $E7FB, $83E8, $76E7
    .dbyt $759B, $5C8F, $3728, $062A, $7ED6, $4630, $20B4, $16CC
    .dbyt $40D3, $B6C4, $0BBC, $E834, $C7B8, $2454, $351C, $9C4F
    .dbyt $08A1, $F409, $FC7B, $93D0, $3140, $8882, $B59F, $BAAA
    .dbyt $F675, $0349, $5CD8, $5BEF, $D2AD, $960F, $394B, $B9E0
    .dbyt $5D9E, $5693, $BDBA, $CFDB, $765A, $F321, $EAEE, $F6B4
    .dbyt $AC98, $A831, $2562, $218D, $5FC6, $405D, $E7FD, $EBD8
    .dbyt $F2B7, $77C5, $57B5, $2713, $5666, $C09C, $0C2F, $41B3
    .dbyt $3DE1, $15E8, $1CCD, $6C41, $6867, $8D1E, $5458, $F271
    .dbyt $8A39, $E440, $BA7A, $AF24, $DE1E, $711F, $69EB, $4406
    .dbyt $2A96, $336C, $9954, $385E, $AAE2, $26BA, $9238, $2E60
    .dbyt $91E9, $57B0, $8E88, $8CF9, $1783, $7218, $1E85, $3F12
    .dbyt $44D5, $BFC3, $FAA8, $5961, $E35E, $78D5, $C92E, $3410
    .dbyt $9A6A, $5DA2, $C88B, $4F86, $6EBD, $AD1A, $0005, $4975
    .dbyt $94F0, $A5BC, $23DB, $6F07, $2749, $8498, $7013, $A64C
    .dbyt $ED5F, $E3AE, $282C, $CC83, $77F4, $7B88, $E6CF, $29DE
    .dbyt $DDE6, $D146, $C33E, $AA2C, $F035, $0DC7, $D633, $2AD2
    .dbyt $E053, $2343, $6402, $2BF3, $0327, $DB94, $636D, $05EC
    .dbyt $2D84, $61ED, $066E, $FEB5, $3F17, $60D1, $AEC7, $B501
    .dbyt $F859, $1797, $3BA7, $5E03, $C06B, $1D26, $659C, $425F
    .dbyt $38A9, $192B, $4BF7, $BB22, $882D, $6427, $F724, $D7BE
    .dbyt $DC0B, $65AC, $A837, $90E2, $CF5C, $473A, $D909, $9117
    .dbyt $15D0, $5AC8, $B365, $D5D6, $C201, $CEB7, $45C3, $DF58
    .dbyt $95C4, $8BE1, $2C86, $2D0B, $A256, $559D, $964A, $D376
    .dbyt $9D9D, $E689, $498C, $32A8, $AB73, $B368, $02FE, $E0A5
    .dbyt $7BC1, $10E3, $4382, $A748, $590E, $4DAF, $A70A, $30EE
    .dbyt $47AE, $94C1, $3355, $7D53, $FE1D, $35FA, $1F9A, $50BF
    .dbyt $7DF8, $E128, $6B30, $CB5A, $9B03, $18CB, $F3A2, $6D81
    .dbyt $5321, $7450, $073A, $9F19, $8560, $4A38, $F1F6, $7CA6
    .dbyt $9F4E, $AE56, $7CEF, $EC79, $0115, $EE70, $FBCA, $25B9
    .dbyt $D732, $E225, $4D47, $C6CA, $0EE4, $0747, $2E50, $2FEA
    .dbyt $B477, $7FF6, $0AFB, $D064, $5E97, $3E1C, $0471, $7E15
    .dbyt $CDDA, $D8A7, $A4DD, $5469, $DF61, $C314, $84C5, $C766
    .dbyt $22AC, $683D, $8023, $9A6B, $71D1, $02F8, $DA7E, $9587
    .dbyt $4C89, $C9DF, $B70C, $0085, $CAB3, $D411, $19A6, $3D57
    .dbyt $9CEC, $807B, $3CDC, $DADD, $8CE0, $8A35, $D093, $A98B
    .dbyt $5A78, $4E45, $E13F, $87B8, $C548, $F829, $817D, $BD6F
    .dbyt $BCBF, $707F, $7904, $79E4, $3A11, $B437, $89CE, $376D
    .dbyt $CC10, $894B, $21F5, $A365, $C192, $BC78, $A3A3, $0C9B
    .dbyt $B9C0, $B12D, $E92A, $F100, $A534, $581D, $A6F9, $FBCE
    .dbyt $8B41, $CA1B, $50D4, $1BC2, $EFE3, $8E5C, $29C2, $5F0D
    .dbyt $B864, $EFC6, $9063, $B77A, $6D43, $98B1, $EE91, $DE95
    .dbyt $1B46, $B0A4, $D3D2, $C52F, $26F2, $BEF0, $E28F, $8542
.endproc
