; COMMODORE 1571 DOS 3.0: THE SERIAL BUS ($E853-$EA6D)

; The 1541's serial bus routines, as in Dos1541.Serial.asm; 1571 mode takes the fast ones in Dos1571.Burst.asm.

;; The IRQ's ATN case, called by the interrupt routine: reads PA1, which clears VIA 1's CA1 flag, and sets ATNPND for
;; the idle loop to serve.
;; Keeps: X, Y
ATNIRQ:
    LDA PA1
    LDA #1
    STA ATNPND
    RTS

;; Serves ATN in 1541 mode: the computer is sending commands. It abandons what the drive was doing, restarts the stack
;; at TOPWRT, answers by pulling DATA, and takes the command bytes with ACPTR: UNLSN and UNTLK, the drive's own talk
;; and listen addresses, and a secondary address, which for a CLOSE ($Ex) closes the channel at once. When ATN ends it
;; goes to LISTEN, to TALK, or with nothing addressed to ILERR. It never returns. In 1571 mode (bit 5 of POTA1 set)
;; TSTATN goes to JATNSRV, the burst-aware copy of this routine, instead.
ATNSRV:
    SEI
    LDA #0
    STA ATNPND
    STA LSNACT
    STA TLKACT
    LDX #TOPWRT
    TXS
    LDA #$80
    STA EOIFLG
    STA ATNMOD
    JSR CLKHI
    JSR DATLOW
    LDA PB
    ORA #ATNA
    STA PB

;; Waits for the computer to release CLK, which says that it is sending, or for ATN to end.
ATNS15:
    LDA PB
    BPL ATNS20
    AND #CLKIN
    BNE ATNS15

;; Takes the next command byte under ATN with ACPTR.
ATN30:
    JSR ACPTR
    CMP #UNLSN
    BNE ATN35
    LDA #0
    STA LSNACT
    BEQ ATN122
ATN35:
    CMP #UNTLK
    BNE ATN40
    LDA #0
    STA TLKACT
    BEQ ATN122
ATN40:
    CMP TLKADR
    BNE ATN45
    LDA #1
    STA TLKACT
    LDA #0
    STA LSNACT
    BEQ ATN95
ATN45:
    CMP LSNADR
    BNE ATN50
    LDA #1
    STA LSNACT
    LDA #0
    STA TLKACT
    BEQ ATN95
ATN50:
    TAX
    AND #$60
    CMP #$60
    BNE ATN120
    TXA
    STA ORGSA
    AND #$0F
    STA SA
    LDA ORGSA
    AND #$F0
    CMP #$E0
    BNE ATN122
    CLI
    JSR CLOSE
    SEI
ATN95:
    BIT PB
    BMI ATN30

;; ATN has ended: leaves ATN mode, releases ATNA so the hardware gets DATA back, then goes to LISTEN if the drive was
;; addressed to listen, or releases DATA, pulls CLK and calls TALK if it was addressed to talk. In 1571 mode TSTATN
;; reaches the same point of JATNSRV through PTCH45 instead.
ATNS20:
    LDA #0
    STA ATNMOD
    LDA PB
    AND #$FF-ATNA
    STA PB
    LDA LSNACT
    BEQ ATN100
    JSR LISTEN
    JMP XIDLE
ATN100:
    LDA TLKACT
    BEQ ATN110
    JSR DATHI
    JSR CLKLOW
    JSR TALK
ATN110:
    JMP ILERR
ATN120:
    LDA #$10
    STA PB

;; Waits for ATN to end, taking no more command bytes, then goes on at ATNS20.
ATN122:
    BIT PB
    BPL ATNS20
    BMI ATN122

; The drive as talker, once it is addressed to talk: sends the bytes of the channel that SA names, taking each next
; one from the file with GET, the last one with EOI, until ATN comes. It returns when the secondary address has no
; channel ready to talk or the channel has no more to send; ATN or a bus error leaves through ATNSRV or ILERR instead.
; Interrupts are off except across GET, which can wait for a disk job.
; In: SA = the secondary address, as FNDRCH takes it
TALK:
    SEI
    JSR FNDRCH
    BCS NOTLK

;; Starts each byte of the talker: checks that the channel is ready to send (bit 7 of CHNRDY), else returns.
TALK1:
    LDX LINDX
    LDA CHNRDY,X
    BMI TLK05
NOTLK:
    RTS
TLK05:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    PHP
    JSR CLKHI
    PLP
    BEQ TLK02
TALK2:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE TALK2
    LDX LINDX
    LDA CHNRDY,X
    AND #EOI
    BNE NOEOI
TLK02:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE TLK02
TLK03:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BEQ TLK03
NOEOI:
    JSR CLKLOW
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE NOEOI
    LDA #8
    STA CONT

;; Sends each bit, low bit first. DATA must be released here, or the bus is in error and the routine goes to FRMERR.
;; The bit is shifted down out of CHNDAT through carry and put on DATA, which is released for a 1. Then CLK is
;; released to say the bit is valid; unless DRVTRK+1 is nonzero a short delay (SLOWD, about 40 microseconds) follows,
;; and CLK is pulled again with DATA released by CLKDAT.
ISR01:
    JSR DEBNC
    AND #DATIN
    BNE FRMERX
ISR02:
    LDX LINDX
    LDA CHNDAT,X
    ROR
    STA CHNDAT,X
    BCS ISRHI
    JSR DATLOW
    BNE ISRCLK
ISRHI:
    JSR DATHI
ISRCLK:
    JSR CLKHI
    LDA DRVTRK+1
    BNE ISR03
    JSR SLOWD
ISR03:
    JSR CLKDAT
    DEC CONT
    BNE ISR01
ISR04:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BEQ ISR04
    CLI
    JSR GET
    SEI
    JMP TALK1
FRMERX:
    JMP FRMERR

;; Releases DATA: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATHI:
    LDA PB
    AND #$FF-DATOUT
    STA PB
    RTS

;; Pulls DATA low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATLOW:
    LDA PB
    ORA #DATOUT
    STA PB
    RTS

;; Pulls CLK low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKLOW:
    LDA PB
    ORA #CLKOUT
    STA PB
    RTS

;; Releases CLK: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKHI:
    LDA PB
    AND #$FF-CLKOUT
    STA PB
    RTS

;; Reads the bus lines steadily: reads PB until two reads in a row agree. A line's input bit is set while it is
;; pulled: DATIN, CLKIN, and ATN in bit 7.
;; Out: A = the PB value
;; Keeps: X, Y
DEBNC:
    LDA PB
    CMP PB
    BNE DEBNC
    RTS

;; Receives a byte from the talker: for each of eight bits it waits for CLK released, which says that DATA holds the
;; bit, and shifts it in, low bit first. A talker that holds CLK back for more than about 256 microseconds before the
;; first bit marks the byte as the last (EOI): the drive acknowledges by pulsing DATA and clears EOIFLG. Its waits
;; call TSTATN, so an ATN change leaves the routine for good, except the wait for each bit's CLK and PATCH6's wait for
;; DATA. After setting the bit count, ACP00A waits for CLK released and goes to PATCH6, which waits for DATA to read
;; released so every listener is ready, starts VIA 1 timer 1 (T1HC1 = 1) and returns to ACP00.
;; Out: A = the byte, EOIFLG = 0 when the byte came with EOI
;; Keeps: Y
ACPTR:
    LDA #8
    STA CONT

;; Waits for the talker to release CLK, then releases DATA and goes to PATCH6.
ACP00A:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BNE ACP00A
    JSR DATHI
    LDA #1
    JMP PATCH6

;; Waits for CLK to be pulled, which starts the first bit, unless timer 1 runs out first (IFR1 bit 6): the talker took
;; too long and this is an EOI. PATCH6 comes back here.
ACP00:
    JSR TSTATN
    LDA IFR1
    AND #$40
    BNE ACP00B
    JSR DEBNC
    AND #CLKIN
    BEQ ACP00
    BNE ACP01

;; An EOI: acknowledges it by pulling DATA for a short count, releases it, waits for the talker to pull CLK and clears
;; EOIFLG.
ACP00B:
    JSR DATLOW
    LDX #10
ACP02:
    DEX
    BNE ACP02
    JSR DATHI
ACP02A:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BEQ ACP02A
    LDA #0
    STA EOIFLG

;; Receives each bit: waits for CLK released and reads the DATA bit from PB bit 0 into carry in the same read,
;; shifting it into DATA from the top, so that after eight bits the first is the lowest. Then waits for CLK pulled
;; again; after the eighth bit it pulls DATA to accept the byte and returns it.
ACP01:
ACP03:
    LDA PB
    EOR #1
    LSR
    AND #$02
    BNE ACP03
    NOP
    NOP
    NOP
    ROR DATA
ACP03A:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BEQ ACP03A
    DEC CONT
    BNE ACP03
    JSR DATLOW
    LDA DATA
    RTS

; The drive as listener, once it is addressed to listen: receives each byte the computer sends with ACPTR and hands it
; to PUT for the channel that SA names. If there is no write channel ready and the secondary address is not an OPEN
; ($Fx), whose bytes are a file name, it is a bus error. It never returns: it loops for each byte and leaves through
; ILERR or, when ATN comes, ATNSRV.
; In: SA = the secondary address, ORGSA = the whole byte
LISTEN:
    SEI
    JSR FNDWCH
    BCS LSN15
    LDA CHNRDY,X
    ROR
    BCS LSN30

;; No write channel ready: goes on only if the secondary address is an OPEN ($Fx), otherwise ILERR.
LSN15:
    LDA ORGSA
    AND #$F0
    CMP #$F0
    BEQ LSN30
    JMP ILERR

;; Receives a byte, hands it to PUT with interrupts on and starts again with the next one.
LSN30:
    JSR ACPTR
    CLI
    JSR PUT
    JMP LISTEN

;; How the drive gives up on the bus: clears PB, releasing DATA, CLK and ATNA, and goes to the idle loop (XIDLE). The
;; computer sees the lines released and takes it as a device error. The stack is not restarted; the next ATN does
;; that.
FRMERR:

;; Same address as FRMERR; nothing refers to this name.
ITERR:

;; Same address as FRMERR: the bus error exit, taken from ATN110 and LSN15.
ILERR:
    LDA #0
    STA PB
    JMP XIDLE

;; Not reached: a jump to ATNSRV that nothing uses.
ATNLOW:
    JMP ATNSRV

;; Checks ATN for every wait in the bus code and acts on a change at once. In ATN mode (ATNMOD set), taking the
;; commands, it returns while ATN is pulled and ends the commands when it is released; otherwise it returns while ATN
;; is released and, once it is pulled, goes to the ATN server, which drops the caller. Both exits are chosen by the
;; 1571's patches: PTCH30 picks ATNSRV (1541 mode) or JATNSRV (1571 mode, bit 5 of POTA1 set); PTCH45 picks ATNS20 or
;; the matching tail of JATNSRV. In -05 PTCH30 also reads PA1, which clears the ATN interrupt flag.
;; Keeps: X, Y
TSTATN:
    LDA ATNMOD
    BEQ TSTA50
    LDA PB
    BPL TATN20
TSTRTN:
    RTS

;; Not in ATN mode: returns if ATN is released, else jumps to PTCH30.
TSTA50:
    LDA PB
    BPL TSTRTN
    JMP PTCH30

;; ATN has ended while in ATN mode: jumps to PTCH45.
TATN20:
    JMP PTCH45
