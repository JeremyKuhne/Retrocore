; retrocore: style=strict

;; The tape, and the words for it.
;;
;; A file is two blocks, a header and the data. A block is a pilot, two pulses of other lengths, a byte with the block's
;; kind, the data and a checksum, which makes the exclusive OR of the data and itself 0. Every bit is two pulses, long
;; ones for a 1.
;;
;; The header that is written and the one that is read are in the pad, at the address where the Z80 never waits for the
;; picture.

;; Writes a block to the tape.
;; In: HL = the data; DE = its length; C = the kind, <HEADER_BLOCK> or <DATA_BLOCK>
.proc SaveBlock
    PUSH IY
    PUSH HL
    POP IY
    LD HL,TapeDone
    PUSH HL
    LD HL,$10000-HEADER_PILOT           ; the pilot's pulses, up to 0
    BIT 7,C
    JR Z,Pilot
    LD H,>($10000-DATA_PILOT)
    Pilot:
    INC DE                              ; one more for the kind
    DEC IY
    DI
    XOR A
    NextPilotPulse:
    LD B,151
    WaitPilot:
    DJNZ WaitPilot
    OUT [<KeyboardPort],A
    XOR TAPE_OUT
    INC L
    JR NZ,Repeat
    INC H
    Repeat:
    JR NZ,NextPilotPulse

    ; The two pulses before the data.
    LD B,43
    WaitFirst:
    DJNZ WaitFirst
    OUT [<KeyboardPort],A
    LD L,C                              ; the kind is the first byte
    LD BC,(59<<8)|TAPE_OUT
    WaitSecond:
    DJNZ WaitSecond
    LD A,C
    OUT [<KeyboardPort],A
    LD B,56
    JP StartByte
    SecondPulse:
    LD A,C
    BIT 7,B                             ; zero = set: this is the bit's second pulse
    WaitPulse:
    DJNZ WaitPulse
    JR NC,PulseEnd                      ; carry is the bit, and a 0 has a short pulse
    LD B,61
    WaitLonger:
    DJNZ WaitLonger
    PulseEnd:
    OUT [<KeyboardPort],A
    LD B,58
    JP NZ,SecondPulse                   ; the second pulse is next
    DEC B
    XOR A
    NextBit:
    RL L                                ; zero = set once the 1 that came after the byte is out
    JP NZ,WaitPulse

    ; The next byte: the data, then the checksum.
    DEC DE
    INC IY
    LD B,46
    LD A,SPACE_ROW
    IN A,[<KeyboardPort]
    RRA
    RET NC                              ; BREAK: this returns to <TapeDone>
    LD A,D
    CP $FF
    RET NC                              ; the checksum was written
    OR E
    JR Z,WriteSum
    LD L,[IY]
    AddToSum:
    LD A,H
    XOR L
    LD H,A
    StartByte:
    XOR A
    SCF                                 ; the 1 that marks the byte's end
    JP NextBit
    WriteSum:
    LD L,H
    JR AddToSum
.endproc

;; Ends <SaveBlock> and <LoadBlock>, whose `RET`s come here. BREAK stops with an error.
;; Out: carry = as it was
.proc TapeDone
    POP IY
    EX AF,AF'
    LD B,59
    Wait:
    DJNZ Wait
    XOR A
    OUT [<KeyboardPort],A
    LD A,SPACE_ROW
    IN A,[<KeyboardPort]
    RRA
    EI
    JP NC,CheckBreak::Stop
    EX AF,AF'
    RET
.endproc

;; Reads a block from the tape, or compares it with the memory.
;; In: HL = the data; DE = its length; C = the kind; carry = set to read, clear to compare
;; Out: carry = set if the block was good, and the same
.proc LoadBlock
    DI
    PUSH IY
    PUSH HL
    POP IY
    LD HL,TapeDone
    PUSH HL
    LD H,C                              ; the checksum starts with the kind
    EX AF,AF'                           ; carry is kept in the other AF
    XOR A
    LD C,A
    Again:
    RET NZ                              ; BREAK

    ; The pilot: 256 pairs of pulses that are long enough.
    FindPilot:
    LD L,0
    NextPilotPair:
    LD B,PILOT_START
    CALL WaitForPair
    JR NC,Again
    LD A,PILOT_TOO_SHORT
    CP B
    JR NC,FindPilot
    INC L
    JR NZ,NextPilotPair

    ; The first short pulse.
    WaitForShort:
    LD B,SYNC_START
    CALL WaitForPair::WaitForEdge
    JR NC,Again
    LD A,B
    CP SYNC_TOO_LONG
    JR NC,WaitForShort
    CALL WaitForPair::WaitForEdge
    RET NC
    CALL ReadByte
    RET NC
    CCF                                 ; carry = clear
    RET NZ                              ; another kind of block
    JR ReadNext
    NextByte:
    EX AF,AF'
    JR NC,Compare
    LD [IY],L
    JR ByteDone
    Compare:
    LD A,[IY]
    XOR L
    RET NZ
    ByteDone:
    INC IY
    DEC DE
    EX AF,AF'
    ReadNext:
    CALL ReadByte
    RET NC
    LD A,D
    OR E
    JR NZ,NextByte
    LD A,H
    CP 1                                ; carry = set if the checksum is 0
    Return:
    RET
.endproc

;; Reads a byte from the tape.
;; In: H = the checksum so far; C = the signal's last level, in bit 4
;; Out: L = the byte; H = the checksum with it; C = the level now; carry = set if it was read
.proc ReadByte
    LD L,1                              ; the 1 comes out after eight bits
    NextBit:
    LD B,BIT_START
    CALL WaitForPair
    RET NC
    LD A,BIT_LONGEST_0
    CP B
    RL L
    JP NC,NextBit
    LD A,H
    XOR L
    LD H,A
    SCF
    RET
.endproc

;; Waits for two edges of the tape's signal.
;; In: B = the count to start from; C = the signal's last level, in bit 4
;; Out: B = the count, 1 for each 59 T-states; C = the level now; carry = set if both came. If not, zero = clear for
;; BREAK.
;; Keeps: DE, HL
.proc WaitForPair
    CALL WaitForEdge
    RET NC
    ;; Waits for one edge.
    ;; In: B = the count to start from; C = the signal's last level, in bit 4
    ;; Out: B = the count; C = the level now; carry = set if it came. If not, zero = clear for BREAK.
    ;; Keeps: DE, HL
    WaitForEdge:
    LD A,20
    Wait:
    DEC A
    JR NZ,Wait
    AND A
    Sample:
    INC B
    RET Z                               ; too late
    LD A,SPACE_ROW
    IN A,[<KeyboardPort]
    RRA
    RET NC
    XOR C
    AND TAPE_IN
    JR Z,Sample
    LD A,C
    CPL
    LD C,A
    SCF
    RET
.endproc

    Header "SAVE", List

;; `SAVE` ( -- ). Saves the whole dictionary under the name that follows.
.proc Save
    .word ListCode
    .word TakeWordsHeader, WriteFile, Exit
.endproc

    Header "BSAVE", Save

;; `BSAVE` ( address n -- ). Saves n bytes of the memory under the name that follows.
.proc SaveBytes
    .word ListCode
    .word TakeBytesHeader, WriteFile, Exit
.endproc

    Header "BLOAD", SaveBytes

;; `BLOAD` ( address n -- ). Loads bytes. With 0 for the address they go where they were, and with 0 for n there can be
;; any number.
.proc LoadBytes
    .word ListCode
    .word TakeBytesHeader, FindFile, ReadFile, Exit
.endproc

    Header "VERIFY", LoadBytes

;; `VERIFY` ( -- ). Compares the dictionary with a saved one.
.proc Verify
    .word ListCode
    .word TakeWordsHeader
    Jump ElseJump, VerifyBytes::Compare
.endproc

    Header "BVERIFY", Verify

;; `BVERIFY` ( address n -- ). Compares the memory with saved bytes.
.proc VerifyBytes
    .word ListCode
    .word TakeBytesHeader
    Compare:
    .word FindFile, CompareFile, Exit
.endproc

    Header "LOAD", VerifyBytes

;; `LOAD` ( -- ). Loads a dictionary, behind the words that are there.
.proc Load
    .word ListCode
    .word TakeWordsHeader, MachineCode
    LD HL,[DictionaryEnd]
    LD [TapeHeader+Header::START],HL
    EX DE,HL
    LD HL,$10000-52                     ; the memory that has to stay free
    ADD HL,SP
    AND A
    SBC HL,DE
    LD [TapeHeader+Header::LENGTH],HL   ; the most that it can be
    CALL Next
    .word FindFile, ReadFile, MachineCode

    ; The words were at <FirstWord>, so correct their addresses.
    LD BC,[DictionaryEnd]
    LD HL,FirstWord-1
    LD [Moved+Movement::OLD_START],HL
    INC HL
    LD [Moved+Movement::OLD_END],HL
    LD HL,[LoadedHeader+Header::LENGTH]
    ADD HL,BC
    LD [DictionaryEnd],HL
    LD HL,$10000-FirstWord
    ADD HL,BC
    LD [Moved+Movement::GROWTH],HL
    LD DE,[LoadedHeader+Header::NEWEST]
    ADD HL,DE
    LD DE,[ForthVocabulary]
    LD [ForthVocabulary],HL
    PUSH BC
    PUSH DE
    LD [Moved+Movement::NEW_START],SP   ; above all of the words
    CALL CorrectAddresses::CorrectWords

    ; The first of them comes after the newest word that was there.
    POP BC
    POP HL                              ; HL = the first loaded word
    SkipName:
    BIT 7,[HL]
    INC HL
    JR Z,SkipName
    INC HL                              ; the length field
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    LD HL,[DictionaryEnd]
    LD BC,STACK_GAP
    ADD HL,BC
    LD [StackEnd],HL
    JP [IY]
.endproc

;; ( -- ). Puts the name that follows in the header for the tape, with spaces after it.
.proc TakeName
    .word ListCode
    Byte ' '
    .word Word, MachineCode
    CALL FinishWord
    RST $18
    LD A,' '                            ; no length, but the mark of a file with bytes
    LD [DE],A
    LD DE,PadStart+Header::LENGTH
    LD HL,PadEnd
    CALL RemoveText::FillSpaces
    JP [IY]
.endproc

;; ( -- ). Goes on with machine code, which follows in the list.
.proc MachineCode
    .word LoadBlock::Return             ; a `RET`, to the place in the list
.endproc

;; ( -- ). Makes the header for the dictionary, with the name that follows.
.proc TakeWordsHeader
    .word ListCode
    .word TakeName, MachineCode
    XOR A
    LD [TapeHeader+Header::KIND],A
    LD HL,FirstWord
    LD [TapeHeader+Header::START],HL
    EX DE,HL
    LD HL,[DictionaryEnd]
    AND A
    SBC HL,DE
    LD [TapeHeader+Header::LENGTH],HL
    LD HL,[ForthVocabulary]
    LD [TapeHeader+Header::NEWEST],HL
    LD HL,CurrentVocabulary
    LD DE,TapeHeader+Header::VOCABULARIES
    LD BC,8                             ; up to <DictionaryEnd>
    LDIR
    JP [IY]
.endproc

;; ( address n -- ). Makes the header for bytes, with the name that follows.
.proc TakeBytesHeader
    .word ListCode
    .word TakeName
    Number TapeHeader+Header::LENGTH
    .word Store
    Number TapeHeader+Header::START
    .word Store, Exit
.endproc

;; ( -- ). Writes the header and the data to the tape.
.proc WriteFile
    .word Code
    Code:
    LD A,[TapeHeader+Header::NAME]
    AND A
    JR Z,FindFile::Error                ; there is no name
    LD HL,[TapeHeader+Header::LENGTH]
    LD A,H
    OR L
    JR Z,FindFile::Error                ; there is nothing to save
    PUSH HL
    LD DE,.sizeof(Header)
    LD HL,TapeHeader
    LD C,D                              ; C = <HEADER_BLOCK>
    CALL SaveBlock
    POP DE
    LD HL,[TapeHeader+Header::START]
    LD C,DATA_BLOCK
    CALL SaveBlock
    JP [IY]
.endproc

;; ( -- ). Reads headers and prints their names, up to the one that is looked for.
.proc FindFile
    .word Again
    Again:
    LD DE,.sizeof(Header)
    LD HL,LoadedHeader
    LD C,D                              ; C = <HEADER_BLOCK>
    SCF                                 ; carry = set, to read
    CALL LoadBlock
    JR NC,Again
    LD DE,LoadedHeader
    LD A,[DE]
    AND A
    JR NZ,Bytes
    CALL PrintInline
    .byte RETURN
    Text "Dict:"
    JR CompareName
    Bytes:
    CALL PrintInline
    .byte RETURN
    Text "Bytes:"
    CompareName:
    LD HL,TapeHeader
    LD BC,(Header::LENGTH<<8)|Header::LENGTH ; the kind and the name
    JR CompareNext
    PrintNext:
    LD A,[DE]
    RST $08
    CompareNext:
    LD A,[DE]
    CP [HL]
    JR NZ,Differs
    DEC C
    Differs:
    INC HL
    INC DE
    DJNZ PrintNext
    JR NZ,Again                         ; zero = set if the last character was the 11th that is the same
    JP [IY]
    Error:
    RST $20
    .byte ErrorCode::TAPE
.endproc

;; ( -- ). Reads the data of the file.
.proc ReadFile
    .word Code
    Code:
    LD B,$FF                            ; not 0, to read
    JR CompareFile::Transfer
.endproc

;; ( -- ). Compares the data of the file with the memory.
.proc CompareFile
    .word Code
    Code:
    LD HL,TapeHeader+Header::VOCABULARIES
    LD DE,LoadedHeader+Header::VOCABULARIES
    LD B,8
    NextByte:
    LD A,[DE]
    INC DE
    CP [HL]
    INC HL
    JR NZ,FindFile::Error
    DJNZ NextByte                       ; B = 0, to compare
    Transfer:
    LD HL,[TapeHeader+Header::LENGTH]
    LD DE,[LoadedHeader+Header::LENGTH]
    LD A,H
    OR L
    JR Z,HaveLength                     ; any length
    SBC HL,DE
    JR C,FindFile::Error                ; it is longer
    HaveLength:
    LD HL,[TapeHeader+Header::START]
    LD A,H
    OR L
    JR NZ,HaveStart
    LD HL,[LoadedHeader+Header::START]
    HaveStart:
    LD C,DATA_BLOCK
    RR B                                ; carry = set to read
    CALL LoadBlock
    JR NC,FindFile::Error
    JP [IY]
.endproc
