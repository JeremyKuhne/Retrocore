; retrocore: style=strict
;; The Apple IIgs's Window Manager, ROM 03 ($0000-$5549 of bank $FD)
;;
;; Tool set 14, which has the windows on the desktop, assembles byte-identically from these files, in address order:
;;
;; - Apple2gsWindowManager/WindowStart.asm, $0000-$0411: <WindowFunctions>, <WindStartUp> and the other calls for the
;;   tool set itself.
;; - Apple2gsWindowManager/WindowUpdates.asm, $0412-$075A: <BeginUpdate>, <InvalRgn>, <StartFrameDrawing> and the
;;   drawing of what windows uncover.
;; - Apple2gsWindowManager/DesktopDrawing.asm, $075B-$0A03: <DesktopCommand> and the drawing of the desktop.
;; - Apple2gsWindowManager/WindowDragging.asm, $0A04-$0F86: <DragWindow>, <MoveWindow> and <DragRect>.
;; - Apple2gsWindowManager/WindowValues.asm, $0F87-$1200: <SetWRefCon>, <SetWTitle>, <GetScroll> and the other calls
;;   that set and give a window's values.
;; - Apple2gsWindowManager/NewWindows.asm, $1201-$13FE: <NewWindow>.
;; - Apple2gsWindowManager/WindowClosing.asm, $13FF-$1649: <CloseWindow>.
;; - Apple2gsWindowManager/WindowSizes.asm, $164A-$1955: <SizeWindow>, <GrowWindow> and <ZoomWindow>.
;; - Apple2gsWindowManager/FindWindows.asm, $1956-$1ACF: <FindWindow>, <TrackGoAway> and <TrackZoom>.
;; - Apple2gsWindowManager/WindowOrder.asm, $1AD0-$1FA7: <SelectWindow>, <SendBehind>, <ShowHide> and the other calls
;;   that change the order.
;; - Apple2gsWindowManager/WindowPorts.asm, $1FA8-$2118: The calls of definition procedures, the ports, and the window
;;   list.
;; - Apple2gsWindowManager/WindowPointers.asm, $2119-$235B: The routines that push pointers and handles, and the fonts
;;   of icons.
;; - Apple2gsWindowManager/WindowTemplates.asm, $235C-$2683: <NewWindow2>, which makes a window from a template.
;; - Apple2gsWindowManager/Tasks.asm, $2684-$2D7F: <TaskMaster>, <TaskMasterContent> and <TaskMasterKey>.
;; - Apple2gsWindowManager/Alerts.asm, $2D80-$3941: <AlertWindow>, <ErrorWindow> and their icons.
;; - Apple2gsWindowManager/TextCompiling.asm, $3942-$3ADB: <CompileText>.
;; - Apple2gsWindowManager/FrameControls.asm, $3ADC-$4351: <TitleBarDefinition> and <InfoBarDefinition>, the controls
;;   of a window's frame.
;; - Apple2gsWindowManager/WindowFrames.asm, $4352-$486F: <WindowDefinition>, the definition procedure of windows.
;; - Apple2gsWindowManager/FrameCalls.asm, $4870-$4ED4: The calls of <WindowDefinition> that set and give a window's
;;   values, scroll and zoom.
;; - Apple2gsWindowManager/FrameTasks.asm, $4ED5-$5210: What <WindowDefinition> does for <TaskMaster>.
;; - Apple2gsWindowManager/AlertFrames.asm, $5211-$5549: <AlertDefinition>, the definition procedure of alerts, and
;;   routines that both use.
;;
;; The *Toolbox Reference* has the calls, in volume 2's chapter 25 and volume 3's chapter 52. ROM 01 doesn't have this
;; tool set: a program on it loads the set from its system disk.
;;
;; A window's record starts 4 bytes before its port, and programs have the pointer to the port. The window's
;; definition procedure, usually <WindowDefinition>, draws the frame, finds the window's regions and answers the other
;; messages, such as <WINDOW_MESSAGE_CALL> for the values that it keeps in the record. The title bar, the information
;; bar, the scroll bars and the size box are controls of the frame.
;;
;; The tool set has its variables in the direct page that <WindStartUp> gets from the Event Manager. What it needs
;; less often is in a block of its own.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; Maintained by hand. Apple2gsToolSetSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 3
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 3, "ROM_VERSION is 3."
.cpu W65C816

; The calls run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsWindowManager/Equates.asm"

.org $0000

.include "Apple2gsWindowManager/WindowStart.asm"
.include "Apple2gsWindowManager/WindowUpdates.asm"
.include "Apple2gsWindowManager/DesktopDrawing.asm"
.include "Apple2gsWindowManager/WindowDragging.asm"
.include "Apple2gsWindowManager/WindowValues.asm"
.include "Apple2gsWindowManager/NewWindows.asm"
.include "Apple2gsWindowManager/WindowClosing.asm"
.include "Apple2gsWindowManager/WindowSizes.asm"
.include "Apple2gsWindowManager/FindWindows.asm"
.include "Apple2gsWindowManager/WindowOrder.asm"
.include "Apple2gsWindowManager/WindowPorts.asm"
.include "Apple2gsWindowManager/WindowPointers.asm"
.include "Apple2gsWindowManager/WindowTemplates.asm"
.include "Apple2gsWindowManager/Tasks.asm"
.include "Apple2gsWindowManager/Alerts.asm"
.include "Apple2gsWindowManager/TextCompiling.asm"
.include "Apple2gsWindowManager/FrameControls.asm"
.include "Apple2gsWindowManager/WindowFrames.asm"
.include "Apple2gsWindowManager/FrameCalls.asm"
.include "Apple2gsWindowManager/FrameTasks.asm"
.include "Apple2gsWindowManager/AlertFrames.asm"
