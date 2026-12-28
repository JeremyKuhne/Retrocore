; retrocore: style=strict

;; The tape: SAVE and LOAD, without a name or any check of what is read.
;;
;; A bit is 4 pulses for a 0 and 9 for a 1, and then silence. The tape's output is the picture's: reading <KeyboardPort>
;; makes it low and writing any port high. SAVE writes the memory from <ErrorNumber> to the byte before the edited line,
;; so the program with BASIC's variables and its own.

;; The statement SAVE.
.proc SaveStatement
    POP DE                              ; drops the return address: SAVE and LOAD end in the editor
    LD DE,4811                          ; about 5 seconds of silence
    NextWait:
    LD A,SPACE_ROW
    IN A,[KeyboardPort]
    RRA
    JR NC,AdvanceOnTape::Done           ; BREAK, which is the key SPACE, is down
    Delay:
    DJNZ Delay
    DEC DE
    LD A,D
    OR E
    JR NZ,NextWait
    LD HL,ErrorNumber
    NextByte:
    LD DE,($F8<<8)|8                    ; D = how long to wait after the byte's first bit, and E = the bits
    NextBit:
    RLC [HL]                            ; bit 7 first; after the last one the byte is as it was
    SBC A,A
    AND 5
    ADD A,4
    LD C,A                              ; C = 9 for a 1, 4 for a 0
    NextPulse:
    OUT [TapePort],A
    LD B,36
    High:
    DJNZ High
    LD A,SPACE_ROW
    IN A,[KeyboardPort]                 ; reading makes the output low
    LD B,35
    Low:
    DJNZ Low
    DEC C
    JR NZ,NextPulse
    LD B,D
    Silence:
    NOP
    DJNZ Silence
    LD D,$FE                            ; longer from the second bit on: <AdvanceOnTape> took time before the first
    DEC E
    JR NZ,NextBit
    RRA                                 ; the last pulse's reading: carry = clear for BREAK
    JR NC,AdvanceOnTape::Done
    CALL AdvanceOnTape
    JR NextByte
.endproc

;; Goes to the next byte that <SaveStatement> or <LoadStatement> has to do, or, after the last one, starts the editor.
;; In: HL = the byte's address
;; Out: HL = the next one's; DE = the count of those after it
.proc AdvanceOnTape
    INC HL
    EX DE,HL
    LD HL,[EditLine]
    SCF
    SBC HL,DE
    EX DE,HL
    RET NC                              ; there is another one
    POP HL                              ; drops the return address: all is done
    Done:
    JP NewLine
.endproc

;; The statement LOAD.
.proc LoadStatement
    POP DE
    WaitForSilence:
    LD DE,22290
    NextWait:
    LD A,SPACE_ROW
    IN A,[KeyboardPort]
    RRA
    JR NC,AdvanceOnTape::Done
    RLA
    RLA                                 ; bit 7, the tape's input
    JR C,WaitForSilence                 ; there is a pulse: starts again
    DEC DE
    LD A,D
    OR E
    JR NZ,NextWait

    ; <EditLine> goes 256 further, so that LOAD doesn't end before it has read the program's own.
    INC [IY+EditLine+1-ErrorNumber]
    LD HL,ErrorNumber
    NextByte:
    LD E,8
    NextBit:
    LD A,SPACE_ROW
    IN A,[KeyboardPort]
    RRA
    JR NC,Break
    RLA
    RLA
    JR NC,NextBit                       ; no pulse yet
    LD C,$94                            ; counts down through the bit, and is above 128 again after the 9 pulses of a 1
    Pulse:
    LD B,26                             ; so many readings without a pulse end the bit
    Read:
    DEC C
    IN A,[KeyboardPort]
    RLA
    BIT 7,C
    LD A,C
    JR C,Pulse                          ; a pulse; LD keeps the carry of RLA
    DJNZ Read
    JR NZ,HaveBit                       ; a 1: carry is clear
    CP $56                              ; carry = set for a 0
    JR NC,NextBit                       ; too short for a bit: a disturbance
    HaveBit:
    CCF
    RL [HL]
    DEC E
    JR NZ,NextBit
    CALL AdvanceOnTape
    JR NextByte
    ;; BREAK while LOAD reads. D is the high byte of how much is still to come, or 0 before the first byte.
    Break:
    DEC D
    JP P,0                              ; a part of a program is there: starts the computer again
    DEC [IY+EditLine+1-ErrorNumber]
    JR AdvanceOnTape::Done
.endproc
