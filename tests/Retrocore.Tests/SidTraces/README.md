# SID traces

Each `.trace` file here is a run of the 6581's voice 3 on
[perfect6581](https://github.com/libsidplayfp/perfect6581) (MIT), Leandro Nini's simulation of the chip's netlist
on the perfect6502 engine, which `SidTraceTests` runs again on Retrocore's `Sid`, read for read.

perfect6581 simulates the chip's digital parts, and of the voices only voice 3: voice 2's bit 23, which feeds voice
3's sync and ring, is tied to ground (`v2_bit23 = GND` in `netlist_6581.h`). So the traces cover voice 3's oscillator, waveforms, noise, TEST and envelope,
and its ring only with a source whose bit 23 is clear; sync, the filter and the analog output are not in them. Its
combined waveforms read 0 throughout, where measured 6581s do not, so no trace uses them.

It has no delays, so OSC3 reads the waveforms of the cycle itself, as on an 8580, where a real 6581 gives the triangle
and the sawtooth of the next. Its sawtooth's top bit is a cycle ahead of the others, and its pulse
low at the width itself, where real chips have it high. So `SidTraceTests` runs the traces on an 8580 and allows for
those two.

## The format

```text
# text        a comment
w AA VV       write register AA with VV, one cycle
s N           N cycles with no access
r AA N        read register AA in each of N cycles
= VV VV*N ... the values those reads gave, run-length coded
```

Each cycle is one access, then the chip's clock, as the 64's processor drives it. The generator resets the netlist,
but a reset does not set the envelope, which starts where the simulation's power-up leaves it (`$9F`), so every
envelope trace first releases it to 0. The reset leaves the noise register and the rate counter where Retrocore's
does: the noise register at all ones, shifted once as the reset ends, and the rate counter one step before its first
state, so the first cycle brings it there.

## Making them

`SidTrace.c` reads a trace's commands and writes the trace with perfect6581's values. Made with perfect6581 at
`357ca30b73bebdef24b21b9a428fa92ac4bac2d2`:

```sh
git clone https://github.com/libsidplayfp/perfect6581.git
cc -std=c99 -O2 -DNDEBUG -Iperfect6581 SidTrace.c perfect6581/perfect6581.c perfect6581/netlist_sim.c -o SidTrace
./SidTrace < Noise.trace > Noise.new && mv Noise.new Noise.trace
```

It ran about 60,000 cycles a second where these were made, so the traces take under a minute in all. A line that
is not a command fails the generator, as it fails the test.
