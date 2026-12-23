; retrocore: style=strict
;; The Apple IIgs's Menu Manager, ROM 03 ($554A-$901F of bank $FD)
;;
;; Tool set 15, which has the menu bar at the top of the screen, the menus in windows and the pop-up menus, assembles
;; byte-identically from these files, in address order:
;;
;; - Apple2gsMenuManager/MenuStart.asm, $554A-$59AA: <MenuFunctions>, <MenuStartUp> and the other calls for the tool
;;   set itself.
;; - Apple2gsMenuManager/NewMenus.asm, $59AB-$602E: <NewMenu>, <NewMenu2>, <NewMenuBar> and <NewMenuBar2>.
;; - Apple2gsMenuManager/MenuBars.asm, $602F-$6234: <DrawMenuBar>, <HideMenuBar> and <HiliteMenu>.
;; - Apple2gsMenuManager/MenuPointers.asm, $6235-$63D9: Finding and locking the menus of a menu bar, its port and its
;;   colors.
;; - Apple2gsMenuManager/MenuTracking.asm, $63DA-$68BE: Following the mouse in the menus, and scrolling them.
;; - Apple2gsMenuManager/PopUpMenus.asm, $68BF-$6BBE: <PopUpMenuSelect>, and keeping a menu on the screen.
;; - Apple2gsMenuManager/MenuSelecting.asm, $6BBF-$6CEB: <MenuSelect>, <MenuKey> and <MenuRefresh>.
;; - Apple2gsMenuManager/MenuOpening.asm, $6CEC-$6FC4: <OpenMenu> and <CloseMenu>.
;; - Apple2gsMenuManager/MenuMessages.asm, $6FC5-$7467: <SendMenuMessage> and the standard definition procedure of
;;   menus.
;; - Apple2gsMenuManager/MenuLists.asm, $7468-$7766: <FixMenuBar>, <CalcMenuSize>, and the calls that insert and
;;   delete menus and items.
;; - Apple2gsMenuManager/MenuValues.asm, $7767-$79F8: <GetMenuBar>, <SetMenuFlag>, <SetMenuTitle> and the other calls
;;   for the values of menu bars and menus.
;; - Apple2gsMenuManager/ItemValues.asm, $79F9-$7C76: <SetMItem>, <SetMItemFlag>, <SetMItemMark> and the other calls
;;   for the values of items.
;; - Apple2gsMenuManager/MenuImages.asm, $7C77-$816D: The pictures of menus, which <ExchangeScreen> swaps with the
;;   screen, the port, and the logo.
;; - Apple2gsMenuManager/MenuTables.asm, $816E-$8546: The logo, the arrows, the patterns and the values that
;;   <MenuStartUp> starts with.
;; - Apple2gsMenuManager/PopUpControls.asm, $8547-$8F63: <PopUpDefinition>, the definition procedure of the controls
;;   that are a pop-up menu.
;; - Apple2gsMenuManager/MenuCallEnds.asm, $8F64-$901F: <BeginMenuCall>, <EndWithNone> and the routines that the
;;   Window Manager shares.
;;
;; The *Toolbox Reference* has the calls, in volume 1's chapter 13 and volume 3's chapter 37. ROM 01 doesn't have this
;; tool set: a program on it loads the set from its system disk.
;;
;; A menu bar is the record of a control whose end is a list of the handles of its menus, and a menu's record has the
;; items at its end. A menu's definition procedure draws it and finds the item that the mouse is on: <SendMenuMessage>
;; goes to the program's own procedure, or to the routines here.
;;
;; A menu is drawn over what is on the screen, whose pixels are kept in a block. As the menu goes away, its own pixels
;; take their place there, so that the menu needn't be drawn when it comes back.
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

.include "Apple2gsMenuManager/Equates.asm"

.org $554A

.include "Apple2gsMenuManager/MenuStart.asm"
.include "Apple2gsMenuManager/NewMenus.asm"
.include "Apple2gsMenuManager/MenuBars.asm"
.include "Apple2gsMenuManager/MenuPointers.asm"
.include "Apple2gsMenuManager/MenuTracking.asm"
.include "Apple2gsMenuManager/PopUpMenus.asm"
.include "Apple2gsMenuManager/MenuSelecting.asm"
.include "Apple2gsMenuManager/MenuOpening.asm"
.include "Apple2gsMenuManager/MenuMessages.asm"
.include "Apple2gsMenuManager/MenuLists.asm"
.include "Apple2gsMenuManager/MenuValues.asm"
.include "Apple2gsMenuManager/ItemValues.asm"
.include "Apple2gsMenuManager/MenuImages.asm"
.include "Apple2gsMenuManager/MenuTables.asm"
.include "Apple2gsMenuManager/PopUpControls.asm"
.include "Apple2gsMenuManager/MenuCallEnds.asm"
