; retrocore: style=strict
;; The heartbeat task that copies text page two, and the Monitor as a classic desk accessory, $A98C-$AA51.

; The heartbeat task.

;; Copies text page two from main memory to bank $E0, where the video circuits read it: the heartbeat task that
;; <Apple2gsMonitor:ToggleTextPage2Copy> adds. It runs again at the next heartbeat.
.proc CopyTextPage2Task
    lda #1
    sta TextPage2Task + 4
    rep #%00110000
    .a16
    .i16
    ldx #TEXT_PAGE_2
    txy
    lda #TEXT_PAGE_SIZE - 1
    mvn $00, $E0
    rtl
    .a8
    .i8
.endproc

.if ROM_VERSION != 0
;; Adds "Visit Monitor" and the Memory Peeker to the Control Panel's list of desk accessories (function $92), for the
;; Monitor's "#" command, unless they are there.
.proc InstallAccessories
    lda AccessoryFlags
.if ROM_VERSION = 3
    ora #ACCESSORIES_WANTED
    sta AccessoryFlags

    ;; Adds them for <ReinstallAccessories>, and leaves it alone whether they are wanted.
    Add:
    lda AccessoryFlags
    pha
.endif
    asl a
    bmi Installed
    rep #%00110000
    .a16
    .i16
    pea .bankbyte(FIRMWARE_BANK)
    pea AccessoryHandle
    ldx #TOOL_INSTALL_CDA
    jsl ToolDispatcher
    jsl InstallMemoryPeeker
    sep #%00110000
    .a8
    .i8

    ;; They are in the list, and stay wanted when the Desk Manager starts again.
    Installed:
.if ROM_VERSION = 3
    pla
    ora #ACCESSORIES_IN_LIST
.else
    lda #ACCESSORIES_WANTED | ACCESSORIES_IN_LIST
.endif
    sta AccessoryFlags
    rts
.endproc

; The accessory.

;; The handle the Desk Manager takes: the address of <Accessory>.
AccessoryHandle:
.if ROM_VERSION = 3
    .faraddr FIRMWARE_BANK + Accessory
    .byte $00
.else
    .dword FIRMWARE_BANK + Accessory
.endif

;; The accessory's name and routines, as the Desk Manager has them.
Accessory:
    .byte ACCESSORY_NAME_LENGTH

;; Its name in the list.
AccessoryName:
    .byte "Visit Monitor"
ACCESSORY_NAME_LENGTH = * - AccessoryName
.if ROM_VERSION = 3
    .faraddr FIRMWARE_BANK + VisitMonitor
    .byte $00
    .faraddr FIRMWARE_BANK + VisitMonitor::ShutDown
    .byte $00
.else
    .dword FIRMWARE_BANK + VisitMonitor
    .dword FIRMWARE_BANK + VisitMonitor::ShutDown
.endif

; What <VisitMonitor> changes in bank $00.

;; Where it keeps its code in page zero: what <MonitorStub> holds, up to <MonitorStubBank>.
MonitorStubCode = $F7

;; The address in the code of <MonitorStub> that Control-Y goes to.
MonitorStubReturn = MonitorStubCode + MonitorStub::Return - MonitorStub

;; The bank in the code of <MonitorStub>.
MonitorStubBank = MonitorStubCode + MONITOR_STUB_SIZE - 1

;; Runs the Monitor as a desk accessory, until Control-Y.
;;
;; It saves the user's jump and the bytes of page zero it takes, and copies <MonitorStub> there. That enters the
;; Monitor in emulation mode, and takes the Control-Y command.
;; Entry:
;;   Return = goes back to the Desk Manager
;;   ShutDown = does nothing
.proc VisitMonitor
    sep #%00110000
    sei
    pea 0
    plb
    plb
    ldx #2

    ;; Saves the user's jump.
    SaveJump:
    lda UserJump,x
    pha
    dex
    bpl SaveJump
    lda #JMP_OPCODE
    sta UserJump
    lda #<MonitorStubReturn
    sta UserJump + 1
    stz UserJump + 2
    ldx #MONITOR_STUB_SIZE - 1

    ;; Saves page zero.
    SaveByte:
    lda MonitorStubCode,x
    pha
    dex
    bpl SaveByte
    phb
    phk
    plb
    ldx #MONITOR_STUB_SIZE - 1

    ;; Copies the code, with this bank at its end.
    CopyByte:
    lda a:MonitorStub,x
    sta MonitorStubCode,x
    dex
    bpl CopyByte
    plb
    phk
    pla
    sta MonitorStubBank
    lda StateRegister
    pha
    jsr CallHome
    lda #MESSAGE_WELCOME
    jsr PrintMessage
    pla
    sta StateRegister
    ; The code in page zero runs in bank $00.
    sec
    xce
    jml l:MonitorStubCode

    ;; Goes back to the Desk Manager, with what it changed put back. The Monitor's call of Control-Y left two bytes.
    Return:
    pla
    pla
    pea 0
    plb
    plb
    clc
    xce
    cli
    ldx #0

    ;; Puts page zero back.
    RestoreByte:
    pla
    sta MonitorStubCode,x

    ;; Goes to the next byte, which is the user's jump's after page zero's.
    Next:
    inx
    cpx #MONITOR_STUB_SIZE
    bcc RestoreByte
    pla
    sta UserJump - MONITOR_STUB_SIZE,x
    cpx #MONITOR_STUB_SIZE + 2
    bcc Next
    rep #%00110000

    ;; Does nothing.
    ShutDown:
    rtl
.endproc

;; The code that runs in page zero for <VisitMonitor>: enters the Monitor, and goes back to <VisitMonitor::Return>.
;; <VisitMonitor> puts this bank in its last byte.
;; Entry:
;;   Return = goes to <VisitMonitor::Return>
.proc MonitorStub
    cli
    jmp CommandLine

    ;; Goes to <VisitMonitor::Return>.
    Return:
    sei
    .byte JML_OPCODE
    .word .loword(VisitMonitor::Return)
    .byte 0
.endproc
MONITOR_STUB_SIZE = * - MonitorStub
.endif
