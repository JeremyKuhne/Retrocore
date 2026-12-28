; retrocore: style=strict

;; The tape: SAVE and LOAD, without any check of what is read.
;;
;; A bit is 4 pulses for a 0 and 9 for a 1, and then silence. The tape's output is the picture's: reading <KeyboardPort>
;; makes it low and writing any port high. SAVE writes the name, whose last character has bit 7 set, and the memory from
;; <Version> to the byte before <EditLine>'s.

;; Reports a SAVE without a name.
;; Also: REPORT_F (ZX81ROM)
.proc NoName
    RST $08
    .byte ErrorCode::NO_NAME
.endproc

;; The statement SAVE: writes the program and its variables, with the screen and BASIC's variables.
;; Errors: No name, BREAK
;; Also: SAVE (ZX81ROM)
.proc SaveStatement
    CALL GetName
    JR C,NoName
    EX DE,HL
    LD DE,4811                          ; about 5 seconds of silence
    ;; Also: HEADER (ZX81ROM)
    NextWait:
    CALL TestBreak
    JR NC,SaveByte::CheckBreak          ; BREAK is down
    ;; Also: DELAY_1 (ZX81ROM)
    Delay:
    DJNZ Delay
    DEC DE
    LD A,D
    OR E
    JR NZ,NextWait
    ;; Also: OUT_NAME (ZX81ROM)
    NextCharacter:
    CALL SaveByte
    BIT 7,[HL]
    INC HL
    JR Z,NextCharacter
    LD HL,Version
    ;; Also: OUT_PROG (ZX81ROM)
    NextByte:
    CALL SaveByte
    CALL AdvanceOnTape                  ; returns only when there is another byte
    JR NextByte
.endproc

;; Writes a byte to the tape, from bit 7 on.
;; In: HL = its address
;; Keeps: D, HL
;; Also: OUT_BYTE (ZX81ROM)
.proc SaveByte
    LD E,[HL]
    SCF                                 ; the bit after the last one
    ;; Also: EACH_BIT (ZX81ROM)
    NextBit:
    RL E
    RET Z                               ; only that bit was left
    SBC A,A
    AND 5
    ADD A,4
    LD C,A                              ; C = 9 for a 1, 4 for a 0
    ;; Also: PULSES (ZX81ROM)
    NextPulse:
    OUT [TapePort],A                    ; high
    LD B,35
    ;; Also: DELAY_2 (ZX81ROM)
    WaitHigh:
    DJNZ WaitHigh
    CALL TestBreak                      ; reads the keyboard, which makes the output low
    ;; Also: BREAK_2 (ZX81ROM)
    CheckBreak:
    JR NC,ReportBreak
    LD B,30
    ;; Also: DELAY_3 (ZX81ROM)
    WaitLow:
    DJNZ WaitLow
    DEC C
    JR NZ,NextPulse
    ;; Also: DELAY_4 (ZX81ROM)
    WaitAfterBit:
    AND A                               ; B = 0: 256 times
    DJNZ WaitAfterBit
    JR NextBit
.endproc

;; The statement LOAD: reads the next program from the tape, or the one with a name.
;;
;; When a program has begun, the memory of the old one is gone, so BREAK or a tape that ends early starts BASIC anew.
;; Also: LOAD (ZX81ROM)
.proc LoadStatement
    CALL GetName
    RL D                                ; bit 7 of D = set for no name, so that DE has no address in RAM
    RRC D
    ;; Also: NEXT_PROG (ZX81ROM)
    NextProgram:
    CALL LoadByte                       ; reads bytes up to the next silence, where <LoadByte> goes to <TestSilence>
    JR NextProgram
    ;; Reads a byte from the tape.
    ;; Out: C = the byte
    ;; Also: IN_BYTE (ZX81ROM)
    LoadByte:
    LD C,1                              ; the bit that comes out after eight
    ;; Also: NEXT_BIT (ZX81ROM)
    NextBit:
    LD B,0
    ;; Also: BREAK_3 (ZX81ROM)
    WaitForPulse:
    LD A,$7F                            ; the half row with SPACE
    IN A,[KeyboardPort]
    OUT [TapePort],A                    ; the television gets the tape's signal as stripes
    RRA
    JR NC,Break                         ; SPACE is down
    RLA
    RLA
    JR C,CountPulses                    ; the tape's signal
    DJNZ WaitForPulse
    ;; Decides what a silence is: the one before a program, or one in it.
    TestSilence:
    POP AF                              ; drops the return address, whose high byte is 3
    CP D                                ; D is 0 in a program
    ;; Also: RESTART (ZX81ROM)
    Restart:
    .if VERSION != VERSION_TS1500
    JP NC,NewStatement::StartBasic
    .else
    JP NC,NewStatement::StartBasic + 1  ; a byte too far, so that HL isn't loaded with MemoryEnd
    .endif
    LD H,D                              ; HL = the name
    LD L,E
    ;; Also: IN_NAME (ZX81ROM)
    NextCharacter:
    CALL LoadByte                       ; a silence starts this again
    BIT 7,D
    LD A,C
    JR NZ,Matches                       ; any name will do
    CP [HL]
    JR NZ,NextProgram
    ;; Also: MATCHING (ZX81ROM)
    Matches:
    INC HL
    RLA                                 ; carry = set for the last character
    JR NC,NextCharacter

    ; <EditLine> goes far up, so that <AdvanceOnTape> doesn't stop before the tape has given it its value.
    INC [IY+EditLine+1-ErrorNumber]
    LD HL,Version
    ;; Also: IN_PROG (ZX81ROM)
    NextByte:
    LD D,B                              ; D = 0: from here on the memory changes
    CALL LoadByte
    LD [HL],C
    CALL AdvanceOnTape
    JR NextByte
    ;; Also: GET_BIT (ZX81ROM)
    CountPulses:
    PUSH DE
    LD E,$94
    ;; Also: TRAILER (ZX81ROM)
    High:
    LD B,26                             ; the readings without a pulse that end a bit
    ;; Also: COUNTER (ZX81ROM)
    NextReading:
    DEC E
    IN A,[KeyboardPort]
    RLA
    BIT 7,E
    LD A,E
    JR C,High                           ; a pulse
    DJNZ NextReading
    POP DE
    JR NZ,HaveBit                       ; more than 148 readings: a 1
    CP 86                               ; fewer than 62 readings are no bit
    JR NC,NextBit
    ;; Also: BIT_DONE (ZX81ROM)
    HaveBit:
    CCF
    RL C                                ; the bit goes in, and the first one out when it is the eighth
    JR NC,NextBit
    RET
    ;; Also: BREAK_4 (ZX81ROM)
    Break:
    LD A,D
    AND A
    JR Z,Restart                        ; the memory has changed
.endproc

;; Reports BREAK, with the code for one during a tape or the printer.
;; Also: REPORT_D (ZX81ROM)
.proc ReportBreak
    RST $08
    .byte ErrorCode::BREAK
.endproc

;; Evaluates a program's name after SAVE or LOAD. While a line is checked it returns to the caller of its caller.
;; Out: DE = the name, whose last character has bit 7 set; HL = its last character; carry = set for no name
;; Also: NAME (ZX81ROM)
.proc GetName
    CALL Evaluate
    LD A,[Flags]
    ADD A,A                             ; bit 7 = <IS_NUMBER>, carry = <RUNNING>
    JP M,GetNumber::Nonsense
    POP HL                              ; the return address
    RET NC
    PUSH HL
    CALL SetFast
    CALL PopFive
    LD H,D
    LD L,E
    DEC C                               ; carry is still set
    RET M
    ADD HL,BC
    SET 7,[HL]
    RET
.endproc
