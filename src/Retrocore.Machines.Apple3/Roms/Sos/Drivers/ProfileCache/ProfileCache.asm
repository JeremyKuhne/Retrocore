;; SOS .PROFILE DRIVER 1.00, BY MICROMAGIC AND QUARK
;;
;; A SOS driver for Apple's ProFile hard disk that can keep up to 32 of its blocks in memory, from a Business BASIC
;; disk. Its copyright is MicroMagic Inc.'s and Quark Inc.'s, not Apple's, but more than two thirds of its code is the
;; same as in Apple's own .PROFILE 1.30, whose source is ../Profile. Profile.asm describes how a driver talks to the
;; ProFile, and ProfileEqu.asm and ProfileCmd.asm have what the two sources share.
;;
;; The cache is the driver's own. It is off until a program sets it up:
;;
;; 1. Control $32 gives the driver the cache's memory: its address (low, high, X-byte) and its size in blocks, 32 at
;;    most. The caller finds the memory, 512 bytes for each block.
;; 2. Control $33 says how many of the blocks that are read next go into the cache (<CACHE_ADD>). Until it is used up,
;;    each block that is read from the ProFile is copied to the cache's next slot.
;; 3. From then on a block in the cache is read from memory (<READ_CACHED>). A write goes to the cache's copy
;;    and then to the ProFile. Nothing leaves the cache to make room for other blocks.
;; 4. Control $34 cuts the cache to the first blocks put in it, and 0 empties it. Status $34 gives the number of blocks
;;    in it (<CACHE_COUNT>).
;;
;; It also differs from 1.30 in these ways:
;;
;; - Request 10, which SOS doesn't have, gives back the slot's interrupt resource (<DRELEASE>).
;; - A buffer that doesn't start on a page has its first and last part of a block moved a byte at a time. 1.30 uses the
;;   ROM's pseudo-DMA loop there too, which is faster (<DATRANS>).
;; - Repeat (<DREPEAT>) doesn't check that the unit is the last one's.
;; - An error of the initialize request is given for a later initialize request too, and a slot that <SELC800> refuses
;;   ends that request before it starts (<MAIN>).
;;
;; These things go wrong:
;;
;; - When a write runs into a refused or unanswered handshake or too many parity errors, the driver calls the variable
;;   <PIPPIN_RESET> where 1.30 calls the routine <RESET_PIPPIN>. That runs a BRK, which stops SOS (<DW_ERR1>).
;; - A block read from the cache can count as 768 bytes, not 512, in the count of bytes read (<READ_CACHED>).
;; - The end of a block can go into the cache wrong, and later reads give it (<DREAD>).
;; - After a write that fails, the cache has the new data and the ProFile may not (<DWRITE>).
;; - Control $33 can accept too many blocks, and control $32 doesn't empty the cache, so the driver can take other data
;;   for cached blocks, or write past the cache's memory and its own tables (<FDCONTROL>).
;;
;; The names that 1.30 has too follow Apple's listing of that release. The others and the comments are ours.
;;
;; Maintained by hand; SOS driver tests check it assembles byte-identically to the driver on the disk.

.cpu Mos6502

    .include "../Profile/ProfileEqu.asm"

;; The manufacturer in the device information block. Apple's own are $0001-$001F.
MANUF = $23

;; The driver's release, 1.00, as SOS reports it.
RELEASE = $1000

    .include "CacheMain.asm"
    .include "CacheRw.asm"
    .include "../Profile/ProfileCmd.asm"
