;; What the sources of the ProFile drivers share: Apple's 1.30 (Profile.asm) and MicroMagic and Quark's 1.00
;; (../ProfileCache/ProfileCache.asm). It emits no bytes.

;; The device type in the device information block: a block device, the ProFile.
DEVTYPE = $D1

;; The device subtype in the device information block.
SUBTYPE = $01

;; The ProFile's size in 512-byte blocks, 9,728 (4,980,736 bytes), not counting the blocks it keeps as spares.
MAXBLOCK = $2600

;; Jumps to the routine a table gives for an index: the table holds each routine's address minus one, and the
;; jump is an RTS to the address it pushes.
;;
;; When the index is out of range the macro falls through to the code after it. A fourth argument of * leaves
;; out the RTS, so the code after the macro makes the jump.
;; Parameters:
;;   p1 = the index, loaded into A first when given
;;   p2 = the highest index, checked when given
;;   p3 = the table of addresses minus one
;;   p4 = * to leave the jump to the code that follows
;; Uses: A, Y
.macro SWITCH p1, p2, p3, p4, p5, p6
    .local M010
    .ifnblank p1
    lda p1
    .endif
    .ifnblank p2
    cmp #<(p2+$01)
    bcs M010
    .endif
    asl a
    tay
    lda a:p3+$01,y
    pha
    lda a:p3,y
    pha
    .if .not .xmatch({p4}, {*})
    rts
    .endif
M010:
.endmacro

; ---------------------------------------------------------------------------------------------------------------------
; SOS names
; ---------------------------------------------------------------------------------------------------------------------

.include "../../SosEntries.asm"

;; Where <RELCODE> runs: $18F0, reached as $F0 in the kernel's zero page.
DO_DMA = $18F0
;; <DO_DMA> as the zero-page address the copy is stored through.
INDDMA = $F0
;; The low byte of the JSR's target in the copy of <RELCODE>, set to enter the ROM's pseudo-DMA loop partway.
VECTLO = DO_DMA+$07
;; The kernel's zero page, $18, restored in the zero-page register after a pseudo-DMA transfer.
SOS_ZPAGE = $18

XREQCODE = $20                      ;; Error: bad request code.
XCTLCODE = $21                      ;; Error: bad control or status code.
XNORESRC = $25                      ;; Error: the slot's interrupt resource is taken.
XBADOP = $26                        ;; Error: bad operation.
XIOERROR = $27                      ;; Error: an I/O error.
XNODRIVE = $28                      ;; Error: no ProFile, or no card in the slot.
XNOWRITE = $2B                      ;; Error: write-protected; the driver never returns it.
XBYTECNT = $2C                      ;; Error: the byte count is not a multiple of 512, or runs past the last block.
XBLKNUM = $2D                       ;; Error: the block number is past the last block.
BADOLDDATA = $27                    ;; Error: the block held bad data; the driver never returns it.
SPTBLOVFLW = $27                    ;; Error: the spare table is full; the driver never returns it.

; ---------------------------------------------------------------------------------------------------------------------
; Hardware
; ---------------------------------------------------------------------------------------------------------------------

BANK_REG = $FFEF                    ;; The bank register: which bank is at $2000-$9FFF.
E_REG = $FFDF                       ;; The environment register; bit 7 = 1 MHz.
Z_REG = $FFD0                       ;; The zero-page register.
PSUEDO_DMA = $F800                  ;; The ROM's pseudo-DMA loop.
WR_PORT = $C080                     ;; Card, plus slot*16: writes a byte to the ProFile.
RD_PORT = $C081                     ;; Card, plus slot*16: reads a byte from the ProFile.
BUSY = $C082                        ;; Card, plus slot*16: bit 7 = BSY low, bit 6 = parity error, bit 0 = no drive.
CLR_PARITY = $C083                  ;; Card, plus slot*16: a write clears the parity error.

; The card's $CN00 locations, read through (<INDRCN>),Y: each switches one of its lines.
NOTCMD = $00                        ;; CMD low.
SETCMD = $04                        ;; CMD high.
SETWRT = $01                        ;; The card's direction line low, for writing.
SETRD = $05                         ;; The card's direction line high, for reading.
INTDSABL = $02                      ;; The card's interrupts off.
INTENABL = $06                      ;; The card's interrupts on.
RWLO = $03                          ;; The port's read/write line low, for writing.
RWHI = $07                          ;; The port's read/write line high, for reading.
RST = $0C                           ;; The ProFile's reset line on.
CLRRST = $08                        ;; The ProFile's reset line off.

WDGTRD = $00                        ;; ProFile command: read a block.
WDGTWRTVER = $02                    ;; ProFile command: write a block and verify it.
WDGTSTAT = $03                      ;; ProFile command: status; the driver does not send it.
WDGTWRT = $01                       ;; ProFile command: write a block.

; SOS's driver parameters.
SOS_REQCODE = $C0                   ;; The request code.
SOS_UNIT = $C1                      ;; The unit.
SOS_BUF = $C2                       ;; Read or write: the buffer's address.
SOS_BYTES = $C4                     ;; Read or write: the byte count.
SOS_BLOCK = $C6                     ;; Read or write: the first block.
SOS_BYTRD = $C8                     ;; Read: where to put the count of bytes read.
SOS_STCODE = $C2                    ;; Status or control: the code.
SOS_STLIST = $C3                    ;; Status or control: the list's address.
SOS_XPAGE = $1400                   ;; The extension page of the kernel's zero page.
