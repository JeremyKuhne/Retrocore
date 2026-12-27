; retrocore: style=strict

;; The tape: blocks of bytes as pulses. A block is a tone, two short pulses, its first byte, which says whether it is a
;; header or data, the data, and a byte that makes the exclusive or of them all 0. A bit is two equal pulses, long for a
;; 1.

;; Writes a block to the tape.
;;
;; It returns to <TapeDone>, which stops the program if SPACE is down.
;; In: A = the block's first byte: <HEADER_BLOCK> or <DATA_BLOCK>; IX = the data; DE = its length
;; Also: SA_BYTES (SPECROM)
.proc SaveBlock
    LD HL,TapeDone
    PUSH HL
    ;; +3 BASIC, in the other ROM, starts here, with a return to its own end on the stack.
    WithReturn:
    LD HL,HEADER_TONE
    BIT 7,A
    JR Z,Start
    LD HL,DATA_TONE
    ;; Also: SA_FLAG (SPECROM)
    Start:
    EX AF,AF'
    INC DE                              ; the first byte and the last count too
    DEC IX
    DI
    LD A,RED                            ; a red border
    LD B,A
    ;; Also: SA_LEADER (SPECROM)
    Tone:
    DJNZ Tone
    OUT [UlaPort],A
    XOR TAPE_OUTPUT|(RED^CYAN)          ; red and cyan
    LD B,164
    DEC L                               ; HL counts the pulses
    JR NZ,Tone
    DEC B
    DEC H
    JP P,Tone
    LD B,47
    ;; Also: SA_SYNC_1 (SPECROM)
    FirstSync:
    DJNZ FirstSync
    OUT [UlaPort],A
    LD A,TAPE_OUTPUT|CYAN
    LD B,55
    ;; Also: SA_SYNC_2 (SPECROM)
    SecondSync:
    DJNZ SecondSync
    OUT [UlaPort],A
    LD BC,59<<8|(TAPE_OUTPUT|YELLOW)    ; B = the time to the first bit; C = blue and yellow
    EX AF,AF'
    LD L,A                              ; L = the first byte
    JP WithParity
    ;; Also: SA_LOOP (SPECROM)
    NextByte:
    LD A,D
    OR E
    JR Z,Parity
    LD L,[IX]
    ;; Also: SA_LOOP_P (SPECROM)
    AddToParity:
    LD A,H
    XOR L
    ;; Also: SA_START (SPECROM)
    WithParity:
    LD H,A                              ; H = the exclusive or so far
    LD A,BLUE
    SCF                                 ; a 1 goes in after the byte's last bit
    JP ShiftByte
    ;; Also: SA_PARITY (SPECROM)
    Parity:
    LD L,H
    JR AddToParity

    ; A bit's second pulse.
    ;; Also: SA_BIT_2 (SPECROM)
    SecondPulse:
    LD A,C
    BIT 7,B                             ; zero = set, as B is 62: this is the second
    ;; Also: SA_BIT_1 (SPECROM)
    NextBit:
    DJNZ NextBit
    JR NC,Output                        ; a 0
    LD B,66                             ; a 1's pulse is longer by this
    ;; Also: SA_SET (SPECROM)
    LongPulse:
    DJNZ LongPulse
    ;; Also: SA_OUT (SPECROM)
    Output:
    OUT [UlaPort],A
    LD B,62
    JR NZ,SecondPulse                   ; the first pulse is written
    DEC B
    XOR A                               ; carry = clear, a 0 to follow the byte's bits
    INC A
    ;; Also: SA_8_BITS (SPECROM)
    ShiftByte:
    RL L                                ; the next bit, from the highest
    JP NZ,NextBit
    DEC DE
    INC IX
    LD B,49
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET NC                              ; SPACE is down
    LD A,D
    INC A
    JP NZ,NextByte                      ; DE = $FFFF after the byte of parity
    LD B,59
    ;; Also: SA_DELAY (SPECROM)
    LastPulse:
    DJNZ LastPulse
    RET
.endproc

;; Ends the use of the tape: gives the border its color back, and stops the program if SPACE is down.
;;
;; Interrupts are on when it returns.
;; Keeps: AF, BC, DE, HL
;; Also: SA_LD_RET (SPECROM)
.proc TapeDone
    PUSH AF
    LD A,[BorderColor]
    AND $38
    RRCA
    RRCA
    RRCA
    OUT [UlaPort],A
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    EI
    JR C,Return
    ;; Also: REPORT_D (SPECROM)
    Break:
    RST $08
    .byte ErrorCode::BREAK_CONT_REPEATS
    ;; Also: SA_LD_END (SPECROM)
    Return:
    POP AF
    RET
.endproc

;; Reads a block from the tape, or compares it with what is in memory.
;;
;; It looks for a tone of at least 256 waves and the two short pulses. A bit is a 1 if its two pulses take longer than a
;; limit between a 0's and a 1's.
;;
;; It returns to <TapeDone>, which stops the program if SPACE is down.
;; In: A = the block's first byte: <HEADER_BLOCK> or <DATA_BLOCK>; carry = set to read, clear to compare; IX = where
;; to; DE = the length
;; Out: carry = set if the block is right
;; Also: LD_BYTES (SPECROM)
.proc LoadBlock
    INC D                               ; zero = clear: the first byte is to come
    EX AF,AF'
    DEC D
    DI
    LD A,TAPE_OUTPUT|WHITE
    OUT [UlaPort],A
    LD HL,TapeDone
    PUSH HL
    IN A,[UlaPort]
    RRA
    AND TAPE_INPUT>>1
    OR RED                              ; C = the input as it is, and the border's color
    LD C,A
    CP A
    ;; Also: LD_BREAK (SPECROM)
    Failed:
    RET NZ
    ;; Also: LD_START (SPECROM)
    FindTone:
    CALL WaitForEdge                    ; a change, whenever it comes
    JR NC,Failed

    ; About a second, so that what follows can't be the end of something else.
    LD HL,$0415
    ;; Also: LD_WAIT (SPECROM)
    Wait:
    DJNZ Wait
    DEC HL
    LD A,H
    OR L
    JR NZ,Wait
    CALL WaitForWave
    JR NC,Failed
    ;; Also: LD_LEADER (SPECROM)
    ToneWave:
    LD B,$9C
    CALL WaitForWave
    JR NC,Failed
    LD A,$C6
    CP B
    JR NC,FindTone                      ; too short for a tone
    INC H
    JR NZ,ToneWave
    ;; Also: LD_SYNC (SPECROM)
    FindSync:
    LD B,$C9
    CALL WaitForEdge
    JR NC,Failed
    LD A,B
    CP $D4
    JR NC,FindSync                      ; still the tone's long pulse
    CALL WaitForEdge
    RET NC
    LD A,C
    XOR RED^BLUE                        ; from red and cyan to blue and yellow
    LD C,A
    LD H,0                              ; the exclusive or
    LD B,$B0
    JR StartByte
    ;; Also: LD_LOOP (SPECROM)
    NextByte:
    EX AF,AF'
    JR NZ,FirstByte                     ; it was the block's first byte
    JR NC,Compare                       ; it is to compare
    LD [IX],L
    JR Advance
    ;; Also: LD_FLAG (SPECROM)
    FirstByte:
    RL C                                ; keeps the carry, whether to read, in C
    XOR L
    RET NZ                              ; another kind of block
    LD A,C
    RRA
    LD C,A
    INC DE                              ; the first byte isn't in the count
    JR CountByte
    ;; Also: LD_VERIFY (SPECROM)
    Compare:
    LD A,[IX]
    XOR L
    RET NZ
    ;; Also: LD_NEXT (SPECROM)
    Advance:
    INC IX
    ;; Also: LD_DEC (SPECROM)
    CountByte:
    DEC DE
    EX AF,AF'
    LD B,$B2
    ;; Also: LD_MARKER (SPECROM)
    StartByte:
    LD L,1                              ; a 1 that comes out after eight bits
    ;; Also: LD_8_BITS (SPECROM)
    NextBit:
    CALL WaitForWave
    RET NC
    LD A,$CB
    CP B                                ; carry = set for a 1
    RL L
    LD B,$B0
    JP NC,NextBit
    LD A,H
    XOR L
    LD H,A
    LD A,D
    OR E
    JR NZ,NextByte
    LD A,H                              ; 0 if all is right
    CP 1
    RET
.endproc

;; Waits until the tape's input has changed twice.
;; In: B = a count, which goes up to 0 as it waits; C = the input before and the border's color
;; Out: carry = clear if SPACE is down, or with zero set if B came to 0; B = the count; C = the input now, and another
;; color
;; Also: LD_EDGE_2 (SPECROM)
.proc WaitForWave
    CALL WaitForEdge
    RET NC
.endproc

;; Waits until the tape's input changes, and changes the border's color. The count is of 59 T-states each, after a wait
;; of 358.
;; In: B = a count, which goes up to 0 as it waits; C = the input before and the border's color
;; Out: carry = clear if SPACE is down, or with zero set if B came to 0; B = the count; C = the input now, and another
;; color
;; Also: LD_EDGE_1 (SPECROM)
.proc WaitForEdge
    LD A,22
    ;; Also: LD_DELAY (SPECROM)
    Delay:
    DEC A
    JR NZ,Delay
    AND A
    ;; Also: LD_SAMPLE (SPECROM)
    Sample:
    INC B
    RET Z                               ; too late
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET NC
    XOR C
    AND TAPE_INPUT>>1
    JR Z,Sample
    LD A,C
    CPL
    LD C,A
    AND BORDER_COLORS
    OR TAPE_OUTPUT
    OUT [UlaPort],A
    SCF
    RET
.endproc
