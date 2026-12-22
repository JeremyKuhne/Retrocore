; The SOS kernel's layout: where each module runs (ORG), how long it is (LEN), and where it sits in the SOS.KERNEL
; file (BLA). The BLA addresses count the file's first byte as $2000, the address Apple loaded the file at to build
; it; at boot the file loads at $1E00 instead, so the loader runs from the place it was loaded to.

; ---------------------------------------------------------------------------------------------------------------------
; Module origins: the address each module runs at once the loader has put it in place.
; ---------------------------------------------------------------------------------------------------------------------

.if VERSION >= 109
ORGLODR = $1E00                     ;; the loader, SOSLDR, which runs where the boot loader reads the file
ORGINIT = $28F8                     ;; INIT, the managers' initialization, inside the space the loader keeps for it
ORGGLOB = $18FC                     ;; the global page, SYSGLOB, less its 4-byte address-and-count header
ORGBFMI = $B800                     ;; the block file manager's second initialization, whose space later holds bitmaps
ORGBFM = $BC00                      ;; the block file manager
.if VERSION >= 130
ORGPATCH = $DE66                    ;; the patch area, which is empty in SOS 1.3 (it starts where OPRMSG does)
ORGOMSG = $DE66                     ;; the operator messages (asking for a volume)
ORGIPL = $DFC0                      ;; interrupts, events and the kernel's entry from BRK
.elseif VERSION >= 110
ORGPATCH = $DE63                    ;; the patch area, 8 bytes of zeros in SOS 1.1 of February 1982
ORGOMSG = $DE6B                     ;; the operator messages (asking for a volume)
ORGIPL = $DFC5                      ;; interrupts, events and the kernel's entry from BRK
.else
ORGPATCH = $DDFC                    ;; the patch area, which is empty in SOS 1.1 of September 1981
ORGOMSG = $DDFC                     ;; the operator messages (asking for a volume)
ORGIPL = $DF56                      ;; interrupts, events and the kernel's entry from BRK
.endif
.if VERSION >= 110
ORGUMGR = $E48B                     ;; the utility manager
ORGDISK3 = $E899                    ;; the built-in Disk III driver
ORGSERR = $EE04                     ;; error returns and SYSDEATH
ORGDMGR = $EED9                     ;; the device manager
.else
ORGUMGR = $E482                     ;; the utility manager
ORGDISK3 = $E890                    ;; the built-in Disk III driver
ORGSERR = $EDF0                     ;; error returns and SYSDEATH
ORGDMGR = $EEC4                     ;; the device manager
.endif
ORGSCMGR = $F05E                    ;; the system call manager
ORGFMGR = $F2F4                     ;; the file manager
ORGCFM = $F355                      ;; the character file manager
ORGBUFMG = $F552                    ;; the buffer manager
ORGMEMMG = $F86E                    ;; the memory manager
ORGEND = $FFBF                      ;; the end of the kernel, just below the I/O registers at $FFC0
.else
ORGLODR = $1E00                     ;; the loader, which runs where the boot loader reads the file
ORGGLOB = $18FC                     ;; the global page, SYSGLOB, less its 4-byte address-and-count header
ORGBFM = $C000                      ;; the block file manager
ORGBFMI = $DC00                     ;; the block file manager's second initialization, whose space later holds bitmaps
ORGIPL = $E000                      ;; interrupts, events and the kernel's entry from BRK
ORGUMGR = $E5A6                     ;; the utility manager
ORGDISK3 = $E9D2                    ;; the built-in Disk III driver
ORGSERR = $ED14                     ;; error returns and SYSDEATH
ORGSCMGR = $EDEA                    ;; the system call manager
ORGFMGR = $F06C                     ;; the file manager
ORGCFM = $F0B0                      ;; the character file manager
ORGDMGR = $F2F4                     ;; the device manager
ORGBUFMG = $F512                    ;; the buffer manager
ORGMEMMG = $F82F                    ;; the memory manager
ORGEND = $FFBA                      ;; the end of the memory manager; zeros follow it
.endif

; ---------------------------------------------------------------------------------------------------------------------
; Module lengths. Each module's source checks its own length against these with .assert.
; ---------------------------------------------------------------------------------------------------------------------

.if VERSION >= 109
LENLODR = ORGINIT-ORGLODR           ;; the loader, up to the space it keeps for INIT
.if VERSION >= 110
LENINIT = $01B2                     ;; INIT's code; the loader keeps $200 bytes for it
.else
LENINIT = $018D                     ;; INIT's code; the loader keeps $200 bytes for it
.endif
LENBFMI = ORGBFM-ORGBFMI
LENBFM = ORGPATCH-ORGBFM
LENPATCH = ORGOMSG-ORGPATCH         ;; 8 in SOS 1.1 of February 1982, and 0 in the others, which have none
LENOMSG = ORGIPL-ORGOMSG
LENIPL = ORGUMGR-ORGIPL
LENUMGR = ORGDISK3-ORGUMGR
LENDISK3 = ORGSERR-ORGDISK3
LENSERR = ORGDMGR-ORGSERR
LENDMGR = ORGSCMGR-ORGDMGR
LENSCMGR = ORGFMGR-ORGSCMGR
LENFMGR = ORGCFM-ORGFMGR
LENCFM = ORGBUFMG-ORGCFM
LENBUFMG = ORGMEMMG-ORGBUFMG
LENMEMMG = ORGEND-ORGMEMMG
.else
LENLODR = $08F8                     ;; the loader
LENBFM = ORGBFMI-ORGBFM
LENBFMI = ORGIPL-ORGBFMI
LENIPL = ORGUMGR-ORGIPL
LENUMGR = ORGDISK3-ORGUMGR
LENDISK3 = ORGSERR-ORGDISK3
LENSERR = ORGSCMGR-ORGSERR
LENSCMGR = ORGFMGR-ORGSCMGR
LENFMGR = ORGCFM-ORGFMGR
LENCFM = ORGDMGR-ORGCFM
LENDMGR = ORGBUFMG-ORGDMGR
LENBUFMG = ORGMEMMG-ORGBUFMG
LENMEMMG = ORGEND-ORGMEMMG
.endif

; ---------------------------------------------------------------------------------------------------------------------
; Module places in SOS.KERNEL, with the file's start at $2000. Modules from BFM on follow one another with no gap,
; so the kernel from $B800 to $FFBF ($C000 to $FFBA in SOS 1.0) is one block the loader moves in one piece.
; ---------------------------------------------------------------------------------------------------------------------

BLALODR = $2000                     ;; the loader: the file's first byte
.if VERSION >= 109
BLAINIT = BLALODR+LENLODR           ;; INIT, at the end of the loader
BLAGLOB = $2CF8                     ;; the global page's header, after the loader and INIT's $200-byte space
BLABFMI = $2E00                     ;; the kernel's code ($B800 up), after its header at the end of the global page
BLABFM = $3200
BLAPATCH = BLABFM+LENBFM
BLAOMSG = BLAPATCH+LENPATCH
BLAIPL = BLAOMSG+LENOMSG
BLAUMGR = BLAIPL+LENIPL
BLADISK3 = BLAUMGR+LENUMGR
BLASERR = BLADISK3+LENDISK3
BLADMGR = BLASERR+LENSERR
BLASCMGR = BLADMGR+LENDMGR
BLAFMGR = BLASCMGR+LENSCMGR
BLACFM = BLAFMGR+LENFMGR
BLABUFMG = BLACFM+LENCFM
BLAMEMMG = BLABUFMG+LENBUFMG
.else
BLAGLOB = $28F8                     ;; the global page's header, after the loader
BLABFM = $2A00                      ;; the kernel's code ($C000 up), after its header at the end of the global page
BLABFMI = BLABFM+LENBFM
BLAIPL = BLABFMI+LENBFMI
BLAUMGR = BLAIPL+LENIPL
BLADISK3 = BLAUMGR+LENUMGR
BLASERR = BLADISK3+LENDISK3
BLASCMGR = BLASERR+LENSERR
BLAFMGR = BLASCMGR+LENSCMGR
BLACFM = BLAFMGR+LENFMGR
BLADMGR = BLACFM+LENCFM
BLABUFMG = BLADMGR+LENDMGR
BLAMEMMG = BLABUFMG+LENBUFMG
BLAEND = $6A00                      ;; the file's end
.endif
