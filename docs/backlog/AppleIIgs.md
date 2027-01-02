# Backlog: the Apple IIgs

What is left for the Apple IIgs. [AppleIIgs.md](../AppleIIgs.md) describes the machine as it is, and
[AppleIIgsHardware.md](../AppleIIgsHardware.md) the documents it was designed from.

- **The composite output.** The machine has one beside its RGB output, and only the RGB one is modeled
  (`Apple2gsVideo`). It would add **Color composite** and **Color TV** to **Screen**, as on the
  [IIe](../Apple2.md), mostly for hi-res and double hi-res games that mix patterns of dots to blend
  into more colors. RGB already fills plain hi-res patterns.
  - Bit 7 of `$C021` makes the composite output gray. `Vgc.Monochrome` keeps the bit, and nothing shows it.
  - The IIe's modes may be able to share the Apple II's decoder (`Apple2CompositeSignal`). What the output makes of Super
    Hi-Res, colored text and the border, which start as RGB colors, has to come from the *Hardware Reference* and the
    schematics first.
  - RGB stays the default.
