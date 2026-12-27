; retrocore: style=strict

; The start: finding memory, and the work area's slots.

.if MODEL = MODEL_FSA1ST
.include "TurboRStart.asm"
.else
.if MODEL >= MODEL_NMS8250
;; Looks in all slots for ROMs that extend the BIOS, with "CD" at $0000, and starts them, before the cartridges.
;;
;; After the "CD" come the addresses of the start, and of the routines for statements and devices, or 0, as in a
;; cartridge: see <StartCartridges>. <SlotAttributes> gets the two last.
.proc StartExtensions
    DI
    LD C,0
    LD DE,ExpandedSlots
    LD HL,SlotAttributes
    NextPrimary:
    LD A,[DE]                           ; bit 7: an expanded slot
    OR C
    LD C,A
    PUSH DE
    NextSecondary:
    PUSH HL
    LD HL,$0000
    CALL ReadSlotWord
    PUSH HL
    LD HL,'C' | 'D' << 8
    RST $20                             ; CompareWords
    POP HL
    LD B,0
    JR NZ,StoreAttributes
    CALL ReadSlotWord

    ; Start it, with its slot in IY and the address in IX.
    PUSH HL
    PUSH BC
    PUSH DE
    POP IX
    LD A,C
    PUSH AF
    POP IY
    CALL NZ,ReadSlot::ToCallSlot        ; if it has a start
    POP BC
    POP HL
    CALL ReadSlotWord
    ADD A,$FF                           ; carry = set if it isn't 0
    RR B
    CALL ReadSlotWord
    ADD A,$FF
    RR B
    SRL B                               ; it has no BASIC program
    LD DE,-8 & $FFFF
    ADD HL,DE
    StoreAttributes:
    EX [SP],HL
    LD [HL],B
    EX [SP],HL

    ; The next slot is four pages on.
    POP HL
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,C
    AND A
    LD DE,12                            ; the three slots inside that are not there
    JP P,NotExpanded
    ADD A,4
    LD C,A
    CP $90
    JR C,NextSecondary
    AND $03
    LD C,A
    .byte $3E                           ; LD A,n: skips the next byte
    NotExpanded:
    ADD HL,DE
    POP DE
    INC DE
    INC C
    LD A,C
    CP 4
    JR C,NextPrimary
    .if MODEL < MODEL_FSA1WX
    JP StartCartridges
    .else
    JP StartCartridgesAfterExtensions
    .endif
.endproc
.endif

;; Starts the computer: finds the slots with the most RAM and leaves them in pages 2 and 3.
;;
;; There is no RAM to use yet, so the best slots so far are kept in the stack pointer and the start of their RAM in DE.
;; RAM is looked for in page 2 first, then in page 3, in every primary slot and in each secondary slot of an expanded
;; one, from the page's top down.
;;
;; It goes on to BASIC's start, which sets the stack up.
.proc Start
    .if MODEL >= MODEL_NMS8250
    ; The memory mapper's first four segments, in the order of 3 for page 0 to 0 for page 3.
    XOR A
    OUT [MapperPage3],A
    INC A
    OUT [MapperPage2],A
    INC A
    OUT [MapperPage1],A
    INC A
    OUT [MapperPage0],A
    LD A,$08
    OUT [LightPenControl],A
    .endif
    LD A,PPI_SETUP                      ; the 8255's ports A and C out, B in
    OUT [PpiControl],A
    XOR A
    OUT [SlotSelect],A
    .if MODEL = MODEL_NMS8250
    JP SetPalFrame
    .byte 0                             ; unused
    FindMemory:
    .else
    LD A,$50                            ; the motor and the CAPS LOCK light off, key row 0
    OUT [KeyboardRow],A
    .endif

    ; Look for RAM in page 2, from $BFFF down to $8000.
    LD DE,$FFFF
    XOR A
    LD C,A
    NextSlot:
    OUT [SlotSelect],A
    SLA C
    LD B,0

    ; An expanded slot's register reads back inverted.
    LD HL,$FFFF
    LD [HL],$F0
    LD A,[HL]
    SUB $0F
    JR NZ,CheckPage2
    LD [HL],A
    LD A,[HL]
    INC A
    JR NZ,CheckPage2
    INC B
    SET 0,C
    NextSecondary:
    LD [SecondarySlotRegister],A
    CheckPage2:
    LD HL,$BF00
    NextByte:
    LD A,[HL]
    CPL
    LD [HL],A
    CP [HL]
    CPL
    LD [HL],A
    JR NZ,Page2End
    INC L
    JR NZ,NextByte
    DEC H
    JP M,NextByte

    ; Keep these slots if this RAM starts lower than the best so far.
    Page2End:
    LD L,0                              ; HL = the first address that is RAM
    INC H
    LD A,L
    SUB E
    LD A,H
    SBC A,D
    JR NC,Page2NotBetter
    EX DE,HL
    LD A,[SecondarySlotRegister]
    CPL
    LD L,A
    IN A,[SlotSelect]
    LD H,A
    LD SP,HL
    Page2NotBetter:
    LD A,B
    AND A
    JR Z,Page2Next
    LD A,[SecondarySlotRegister]
    CPL
    ADD A,$10
    CP $40
    JR C,NextSecondary
    Page2Next:
    IN A,[SlotSelect]
    ADD A,$50
    JR NC,NextSlot

    ; Select the best slots for page 2.
    LD HL,0
    ADD HL,SP
    LD A,H
    OUT [SlotSelect],A
    LD A,L
    LD [SecondarySlotRegister],A

    ; Look for RAM in page 3, from $FEFF down to $C000, with the expanded slots' flags now in C's high bits.
    LD A,C
    RLCA
    RLCA
    RLCA
    RLCA
    LD C,A
    LD DE,$FFFF
    IN A,[SlotSelect]
    AND $3F
    NextSlot3:
    OUT [SlotSelect],A
    LD B,0
    RLC C
    JR NC,CheckPage3
    INC B
    LD A,[SecondarySlotRegister]
    CPL
    AND $3F
    NextSecondary3:
    LD [SecondarySlotRegister],A
    CheckPage3:
    LD HL,$FE00
    NextByte3:
    LD A,[HL]
    CPL
    LD [HL],A
    CP [HL]
    CPL
    LD [HL],A
    JR NZ,Page3End
    INC L
    JR NZ,NextByte3
    DEC H
    LD A,H
    CP $C0
    JR NC,NextByte3
    Page3End:
    LD L,0
    INC H
    LD A,L
    SUB E
    LD A,H
    SBC A,D
    JR NC,Page3NotBetter
    EX DE,HL
    LD A,[SecondarySlotRegister]
    CPL
    LD L,A
    IN A,[SlotSelect]
    LD H,A
    LD SP,HL
    Page3NotBetter:
    LD A,B
    AND A
    JR Z,Page3Next
    LD A,[SecondarySlotRegister]
    CPL
    ADD A,$40
    JR NC,NextSecondary3
    Page3Next:
    IN A,[SlotSelect]
    ADD A,$40
    JR NC,NextSlot3

    ; Select the best slots for page 3, and clear the work area.
    .if MODEL >= MODEL_NMS8250
    JP InitializeWorkArea
    .else
    LD HL,0
    ADD HL,SP
    LD A,H
    OUT [SlotSelect],A
    LD A,L
    LD [SecondarySlotRegister],A
    LD A,C
    LD BC,HookPlayStatement+5-ReadPrimary-1
    LD DE,ReadPrimary+1
    LD HL,ReadPrimary
    LD [HL],0
    LDIR

    ; Note which slots are expanded.
    LD C,A
    LD B,4
    LD HL,ExpandedSlots+3
    NextExpanded:
    RR C
    SBC A,A
    AND $80
    LD [HL],A
    DEC HL
    DJNZ NextExpanded

    ; Note what each slot's secondary slot register holds.
    IN A,[SlotSelect]
    LD C,A
    XOR A
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD L,A
    LD A,$40
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD H,A
    LD A,$80
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD E,A
    LD A,$C0
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD D,A
    LD A,C
    OUT [SlotSelect],A
    LD [SecondarySlots],HL
    EX DE,HL
    LD [SecondarySlots+2],HL
    IM 1
    JP StartBasic
    .endif
.endproc
.endif

;; Acts on STOP and CTRL+STOP, unless the program is a cartridge's: STOP waits for the next STOP, and CTRL+STOP ends the
;; program, or goes to ON STOP GOSUB's line.
;; It returns if BASIC goes on.
;; Keeps: BC, DE, HL
.proc CheckBreak
    LD A,[ProgramInRom]
    AND A
    RET NZ

    ; Take the key.
    PUSH HL
    LD HL,BreakFlag
    DI
    LD A,[HL]
    .if MODEL >= MODEL_NMS8250
    EI
    .endif
    LD [HL],0
    POP HL
    .if MODEL < MODEL_NMS8250
    EI
    .endif
    AND A
    RET Z
    CP 3
    JR Z,Break

    ; STOP: wait for it, or for CTRL+STOP.
    PUSH HL
    PUSH DE
    PUSH BC
    CALL ShowCursorForInput
    LD HL,BreakFlag
    Wait:
    DI
    LD A,[HL]
    .if MODEL >= MODEL_NMS8250
    EI
    .endif
    LD [HL],0
    .if MODEL < MODEL_NMS8250
    EI
    .endif
    AND A
    JR Z,Wait
    PUSH AF
    CALL HideCursorAfterInput
    POP AF
    POP BC
    POP DE
    POP HL
    CP 3
    RET NZ

    ; CTRL+STOP: let ON STOP GOSUB have it.
    Break:
    PUSH HL
    CALL ClearKeyBuffer
    CALL BreakIsTrapped
    JR NC,EndProgram
    LD HL,StopTrap
    DI
    CALL RaiseEvent
    EI
    POP HL
    RET

    ; End the program.
    EndProgram:
    CALL TextScreen
    LD A,[ExpandedSlots]
    LD H,$40
    CALL SelectSlot
    POP HL
    XOR A
    LD SP,[SavedStack]
    PUSH BC
    JP StopStatement::Break
.endproc

;; Asks whether ON STOP GOSUB traps CTRL+STOP and a program is running.
;; Out: carry = set if so
.proc BreakIsTrapped
    LD A,[StopTrap]
    RRCA
    RET NC
    LD HL,[StopTrap+1]
    LD A,H
    OR L
    RET Z
    LD HL,[CurrentLine]
    INC HL
    LD A,H
    OR L
    RET Z
    SCF
    RET
.endproc

;; Forgets the keys typed.
;; Out: HL = where the next key goes
;; Keeps: A, BC, DE
.proc ClearKeyBuffer
    LD HL,[KeyBufferIn]
    LD [KeyBufferOut],HL
    RET
.endproc

;; Asks whether CTRL and STOP are down, from the keyboard itself, for when interrupts are off.
;; Out: carry = set if they are, with the keys typed forgotten
;; Keeps: BC, DE, HL
.proc BreakPressed
    IN A,[KeyboardRow]
    AND $F0
    OR $07                              ; row 7, which has STOP
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    AND $10                             ; STOP
    RET NZ
    IN A,[KeyboardRow]                  ; row 6, which has CTRL
    DEC A
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    AND $02                             ; CTRL
    RET NZ
    PUSH HL
    LD HL,[KeyBufferIn]
    LD [KeyBufferOut],HL
    POP HL
    LD A,[OldKeys+7]
    AND $EF                             ; STOP is down, so that the interrupt doesn't take it for a new key
    LD [OldKeys+7],A
    LD A,FIRST_KEY_REPEAT
    LD [KeyRepeatCount],A
    SCF
    RET
.endproc

;; Sets the sound chip and the printer up.
.proc InitializeIo
    LD A,7                              ; the mixer: port A in, port B out
    LD E,$80
    CALL WritePsg
    LD A,$0F                            ; port B: pins 6 and 7 of both plugs high, pins 8 low
    LD E,$CF
    CALL WritePsg
    LD A,$0B                            ; the envelope's period
    LD E,A
    CALL WritePsg

    ; Bit 6 of port A tells a Japanese keyboard's layout.
    CALL ReadPortA
    AND $40
    LD [KeyboardLayout],A
    LD A,$FF                            ; no strobe
    OUT [PrinterStrobe],A
.endproc

;; Silences the sound chip and sets the queues of `PLAY` up.
;; Keeps: AF, BC, DE, HL
.proc InitializeSound
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF

    ; Clear the state of the music, up to WarmStartEnabled.
    LD HL,MusicPlaying
    LD B,$71
    XOR A
    Clear:
    LD [HL],A
    INC HL
    DJNZ Clear

    ; Give each voice its queue, no volume, and its defaults.
    LD DE,VoiceQueueA
    LD B,$7F                            ; the queues' mask: 127 bytes each
    LD HL,$0080
    NextVoice:
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL InitializeQueue
    POP AF
    ADD A,8                             ; the voice's volume
    LD E,0
    CALL WritePsg
    SUB 8
    PUSH AF
    LD L,$0F
    CALL VoiceFieldOf
    EX DE,HL
    LD HL,VoiceDefaults
    LD BC,6
    LDIR
    POP AF
    POP BC
    POP HL
    POP DE
    ADD HL,DE
    EX DE,HL
    INC A
    CP 3
    JR C,NextVoice

    ; Let the three tones sound, without noise.
    LD A,7
    LD E,$B8
    CALL WritePsg
    JP CharacterOut::RestoreAll
.endproc

;; What a voice of `PLAY` starts with, from its octave on: octave 4, length 4, tempo 120, volume 8, and an envelope's
;; period of 255.
VoiceDefaults:
    .byte 4, 4, 120, $88
    .word 255
