; retrocore: style=strict

;; A longer checksum of a record's data, and a routine that scrambles the data. Only the first version has them, and
;; nothing calls them.

.if VERSION = VERSION_1

;; Computes a checksum of 32 bits of the record's data, and puts it in the 4 bytes after the data, where the channel has
;; a place for one only. For each byte the sum of all bytes so far is added to it, and in the end 512 times the sum of
;; all, but for a mistake: the lowest byte of that sum is left out, and the second one has its place too.
;; In: IX = the channel
;; Out: zero = the checksum was there already; A = how many of its bytes were wrong; HL as it was
;; Uses: AF, BC, DE, BC', DE', HL'
.proc CompareLongChecksumStale
    PUSH HL
    PUSH IX
    POP HL
    LD BC,MicrodriveChannel::DATA
    ADD HL,BC
    LD B,H
    LD C,L

    ; HL' and HL are the checksum, DE' and DE the sum, and BC' counts the bytes.
    LD HL,0
    LD DE,0
    EXX
    LD BC,RECORD_SIZE
    LD HL,0
    LD DE,0
    NextByte:
    EXX
    LD A,[BC]
    INC BC
    ADD A,E
    LD E,A
    JR NC,AddSum
    INC D                               ; zero is set for a carry to DE'
    JR NZ,AddSum
    EXX
    INC DE
    EXX
    AddSum:
    ADD HL,DE
    EXX
    ADC HL,DE
    DEC BC
    LD A,B
    OR C
    JR NZ,NextByte
    LD D,E                              ; the sum, shifted by 9 bits
    EXX
    LD A,D                              ; `LD D,E` is missing after this
    LD E,0
    SLA D
    EXX
    LD E,A
    RL E
    RL D
    EXX
    ADD HL,DE
    EXX
    ADC HL,DE
    PUSH HL                             ; the checksum's high word
    EXX
    PUSH HL                             ; its low word
    PUSH BC
    POP HL                              ; HL = the address after the data
    POP BC
    LD E,0
    LD A,C
    CP [HL]
    JR Z,TestSecond
    INC E
    LD [HL],A
    TestSecond:
    INC HL
    LD A,B
    CP [HL]
    JR Z,TestThird
    INC E
    LD [HL],A
    TestThird:
    INC HL
    POP BC
    LD A,C
    CP [HL]
    JR Z,TestFourth
    INC E
    LD [HL],A
    TestFourth:
    INC HL
    LD A,B
    CP [HL]
    JR Z,Done
    INC E
    LD [HL],A
    Done:
    LD A,E
    OR A
    POP HL
    RET
.endproc

;; Turns every second bit of the record's data around, by which long runs of the same bit disappear. The same again
;; turns them back.
;; In: IX = the channel
.proc ScrambleDataStale
    PUSH IX
    POP HL
    LD DE,MicrodriveChannel::DATA
    ADD HL,DE
    LD BC,RECORD_SIZE
    NextByte:
    LD A,[HL]
    XOR %01010101
    LD [HL],A
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,NextByte
    RET
.endproc
.endif
