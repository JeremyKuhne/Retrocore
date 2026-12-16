; retrocore: style=strict
;; LISA DISK STATE MACHINE PROM (341-0172-A)
;;
;; The Lisa 2's floppy disk controller moves bits between the Sony drive and its 6504 the way the Apple II's Disk II
;; controller does: a 256-byte PROM and a register holding its state, clocked at 4 MHz, shift bits between the drive
;; and an 8-bit data latch while the 6504 reads or writes the latch a byte at a time. Each clock the PROM looks up the
;; entry for the current state and inputs; the entry's high four bits are the next state and its low four bits a
;; command for the latch (<Hold> and the others). The inputs are the mode the 6504 selected (Q7 and Q6: read, sense,
;; write shifting, write loading), QA, the latch's bit 7, and RP, the read pulse, 0 while the drive
;; reports a flux transition. In writing, the state's top bit is the write signal: each change of it is a flux
;; transition.
;;
;; The chip is wired as the Disk II's 16-sector sequencer (P6, 341-0028), and its reading table is the same, entry for
;; entry: the Apple II's DiskII/Sequencer16.asm, with DiskII/Sequencer.asm and docs/DiskII.md, explains how the reading
;; states follow the read pulses. Its writing table differs: it shifts or loads the latch in states 0 and 8, at the
;; start of each loop of eight, where the Disk II's does in states 2 and A.
;;
;; Sources: Sather's Understanding the Apple II (1983) chapter 9, for the Disk II's sequencer, and the dump itself; the
;; names are this source's own (Sather's names for the commands are CLR, NOP, SL0, SL1, SR and LD). LisaFloppyController
;; runs the PROM as the controller does.
;;
;; Maintained by hand. LisaChipSourceTests check that it assembles byte-identically to the PROM (MAME's 341-0172-a).

;; An entry that clears the data latch to 0 and goes to {state}: command $0 ($1-$7 are the same, unused).
;; Parameters: state = the state to go to next, $0-$F
.define Clear(state) ((state) << 4 | $0)

;; An entry that leaves the data latch alone and goes to {state}: command $8 ($C is the same, unused).
;; Parameters: state = the state to go to next, $0-$F
.define Hold(state) ((state) << 4 | $8)

;; An entry that shifts the data latch left, bringing in a 0, and goes to {state}: command $9.
;; Parameters: state = the state to go to next, $0-$F
.define Shift0(state) ((state) << 4 | $9)

;; An entry that shifts the data latch left, bringing in a 1, and goes to {state}: command $D.
;; Parameters: state = the state to go to next, $0-$F
.define Shift1(state) ((state) << 4 | $D)

;; An entry that shifts the data latch right, bringing in the drive's sense line as bit 7, and goes to {state}:
;; command $A ($E is the same, unused).
;; Parameters: state = the state to go to next, $0-$F
.define Sense(state) ((state) << 4 | $A)

;; An entry that loads the data latch from the 6504's data bus and goes to {state}: command $B ($F is the same,
;; unused).
;; Parameters: state = the state to go to next, $0-$F
.define Load(state) ((state) << 4 | $B)

;; Names one entry by its state and inputs, so <EmitChip> can find it: ENTRY_ and two hex digits, the state, then the
;; inputs Q7 Q6 QA RP as four bits.
;;
;; Parameters:
;;   state  = the current state, $0-$F
;;   inputs = Q7, Q6, QA and RP as bits 3-0
;;   entry  = the entry byte, made with a command such as <Hold>($1)
.macro Entry state, inputs, entry
    .ident(.sprintf("ENTRY_%02X", (state) << 4 | (inputs))) = entry
.endmacro

;; Defines one state's entries for the two reading modes, read (Q6 off) and sense (Q6 on), each in the
;; order QA RP = 00, 01, 10, 11.
;;
;; Parameters:
;;   state = the state, $0-$F
;;   read00, read01, read10, read11 = read mode's entries
;;   sense00, sense01, sense10, sense11 = sense mode's entries
.macro ReadState state, read00, read01, read10, read11, sense00, sense01, sense10, sense11
    Entry state, %0000, read00
    Entry state, %0001, read01
    Entry state, %0010, read10
    Entry state, %0011, read11
    Entry state, %0100, sense00
    Entry state, %0101, sense01
    Entry state, %0110, sense10
    Entry state, %0111, sense11
.endmacro

;; Defines one state's entries for the two writing modes, shifting (Q6 off) and loading (Q6 on), each in the order
;; QA RP = 00, 01, 10, 11.
;;
;; Parameters:
;;   state = the state, $0-$F
;;   shift00, shift01, shift10, shift11 = write shifting mode's entries
;;   load00, load01, load10, load11 = write loading mode's entries
.macro WriteState state, shift00, shift01, shift10, shift11, load00, load01, load10, load11
    Entry state, %1000, shift00
    Entry state, %1001, shift01
    Entry state, %1010, shift10
    Entry state, %1011, shift11
    Entry state, %1100, load00
    Entry state, %1101, load01
    Entry state, %1110, load10
    Entry state, %1111, load11
.endmacro

;; Emits the chip's 256 bytes, each entry at the address the chip's pins give it: A7-A0 are state bits 3 and 2, state
;; bit 0, RP, Q7, Q6, QA and state bit 1, as on the Disk II.
.macro EmitChip
    .repeat 256, Pins
        EntryIndex .set Pins & $C0                          ; A7-A6: state bits 3 and 2
        EntryIndex .set EntryIndex | ((Pins & $01) << 5)    ; A0: state bit 1
        EntryIndex .set EntryIndex | ((Pins & $20) >> 1)    ; A5: state bit 0
        EntryIndex .set EntryIndex | (Pins & $0E)           ; A3-A1: Q7, Q6, QA
        EntryIndex .set EntryIndex | ((Pins & $10) >> 4)    ; A4: RP
        .byte .ident(.sprintf("ENTRY_%02X", EntryIndex))
    .endrepeat
.endmacro

    ; Reading, the Disk II's 16-sector table. The read columns shift in a nibble from the read pulses and hold it once
    ; QA is 1; the sense columns shift in the drive's sense line from the left, which reports whichever of the Sony
    ; drive's registers the 6504 selected, such as write protect.
    ;
    ;              read                                             sense
    ;  QA RP:      00          01          10          11           00          01          10          11
    ReadState  $0, Hold($1),   Hold($1),   Hold($1),   Hold($1),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $1, Shift1($2), Shift1($2), Hold($3),   Hold($3),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $2, Hold($D),   Hold($3),   Hold($0),   Hold($2),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $3, Hold($D),   Hold($4),   Hold($4),   Hold($4),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $4, Hold($D),   Hold($5),   Hold($D),   Hold($5),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $5, Hold($D),   Hold($6),   Hold($D),   Hold($6),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $6, Hold($D),   Hold($7),   Hold($D),   Hold($7),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $7, Hold($D),   Hold($8),   Hold($D),   Hold($8),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $8, Hold($D),   Hold($9),   Hold($D),   Hold($9),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $9, Hold($D),   Shift0($2), Hold($D),   Hold($A),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $A, Shift1($C), Shift1($B), Hold($D),   Hold($B),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $B, Shift0($D), Shift0($5), Hold($D),   Hold($C),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $C, Shift0($D), Shift0($D), Hold($D),   Clear($A),   Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $D, Hold($D),   Hold($0),   Hold($E),   Hold($E),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $E, Shift1($F), Shift1($F), Hold($F),   Hold($F),    Sense($0),  Sense($0),  Sense($0),  Sense($0)
    ReadState  $F, Shift1($D), Shift1($4), Clear($E),  Clear($E),   Sense($0),  Sense($0),  Sense($0),  Sense($0)

    ; Writing. Each state goes to the next, around a loop of eight, one bit cell. The loop starts by shifting the latch
    ; left (Shift0), or in loading mode loading the byte the 6504 stores (Load), to put the next bit in QA; at its end
    ; (state $7 or $F) the state's top bit, the write signal, changes when QA is 1.
    ;
    ;              shifting                                         loading
    ;  QA RP:      00          01          10          11           00          01          10          11
    WriteState $0, Shift0($1), Shift0($1), Shift0($1), Shift0($1),  Load($1),   Load($1),   Load($1),   Load($1)
    WriteState $1, Hold($2),   Hold($2),   Hold($2),   Hold($2),    Hold($2),   Hold($2),   Hold($2),   Hold($2)
    WriteState $2, Hold($3),   Hold($3),   Hold($3),   Hold($3),    Hold($3),   Hold($3),   Hold($3),   Hold($3)
    WriteState $3, Hold($4),   Hold($4),   Hold($4),   Hold($4),    Hold($4),   Hold($4),   Hold($4),   Hold($4)
    WriteState $4, Hold($5),   Hold($5),   Hold($5),   Hold($5),    Hold($5),   Hold($5),   Hold($5),   Hold($5)
    WriteState $5, Hold($6),   Hold($6),   Hold($6),   Hold($6),    Hold($6),   Hold($6),   Hold($6),   Hold($6)
    WriteState $6, Hold($7),   Hold($7),   Hold($7),   Hold($7),    Hold($7),   Hold($7),   Hold($7),   Hold($7)
    WriteState $7, Hold($0),   Hold($0),   Hold($8),   Hold($8),    Hold($0),   Hold($0),   Hold($8),   Hold($8)
    WriteState $8, Shift0($9), Shift0($9), Shift0($9), Shift0($9),  Load($9),   Load($9),   Load($9),   Load($9)
    WriteState $9, Hold($A),   Hold($A),   Hold($A),   Hold($A),    Hold($A),   Hold($A),   Hold($A),   Hold($A)
    WriteState $A, Hold($B),   Hold($B),   Hold($B),   Hold($B),    Hold($B),   Hold($B),   Hold($B),   Hold($B)
    WriteState $B, Hold($C),   Hold($C),   Hold($C),   Hold($C),    Hold($C),   Hold($C),   Hold($C),   Hold($C)
    WriteState $C, Hold($D),   Hold($D),   Hold($D),   Hold($D),    Hold($D),   Hold($D),   Hold($D),   Hold($D)
    WriteState $D, Hold($E),   Hold($E),   Hold($E),   Hold($E),    Hold($E),   Hold($E),   Hold($E),   Hold($E)
    WriteState $E, Hold($F),   Hold($F),   Hold($F),   Hold($F),    Hold($F),   Hold($F),   Hold($F),   Hold($F)
    WriteState $F, Hold($8),   Hold($8),   Hold($0),   Hold($0),    Hold($8),   Hold($8),   Hold($0),   Hold($0)

.org $0000

    EmitChip

.assert * = $0100, "The PROM is 256 bytes."
