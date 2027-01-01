; rom: $1000-$3BFF sha256=1896b05f5da643b4a8665d7c1accc3d4ee534c2497f3407e521c67b48d187ddb
; bank: $FF
; data: $1000-$1C05
; data: $1C0A-$3BFF
;; The names of the Apple IIgs's Samples, ROM 03, $1000-$3BFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The entry of bank $FE that makes the AppleTalk network's memory ready at power-up.
PrepareNetwork = $FE000C

;; The first samples: $0C pages.
CreditsSound1 = $FF1000

;; Goes to <PrepareNetwork>. It is where ROM 01 has the far entry to the same work, which nothing in the ROMs calls.
PrepareNetworkEntry = $FF1C06

;; The samples that follow <CreditsSound1>: $1F pages. The last 64 bytes are not sound: a 0 stops the sound chip.
CreditsSound2 = $FF1D00

