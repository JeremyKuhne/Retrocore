# SID traces

Each `.trace` file here is a run of the 6581's voice 3 on
[perfect6581](https://github.com/libsidplayfp/perfect6581) (MIT), Leandro Nini's simulation of the chip's netlist
on the perfect6502 engine, which `SidTraceTests` runs again on Retrocore's `Sid`, read for read.

perfect6581 simulates the chip's digital parts, and of the voices only voice 3: voice 2's bit 23, which feeds voice
3's sync and ring, is tied to ground. So the traces cover voice 3's oscillator, waveforms, noise, TEST and envelope,
and its ring only with a source whose bit 23 is clear; sync, the filter and the analog output are not in them. Its
combined waveforms read 0 throughout, where measured 6581s do not, so no trace uses them.

## The format

```text
# text        a comment
w AA VV       write register AA with VV, one cycle
s N           N cycles with no access
r AA N        read register AA in each of N cycles
= VV VV*N ... the values those reads gave, run-length coded
```

Each cycle is one access, then the chip's clock, as the 64's processor drives it. The netlist starts from its own
power-up state rather than one a reset defines (its envelope at `$9F`), so the envelope traces first release it to
0. Its reset leaves the noise register and the rate counter where Retrocore's does.

## Making them

`SidTrace.c` reads a trace's commands and writes the trace with perfect6581's values. Made with perfect6581 at
`357ca30b73bebdef24b21b9a428fa92ac4bac2d2`:

```sh
git clone https://github.com/libsidplayfp/perfect6581.git
cc -std=c99 -O2 -DNDEBUG -Iperfect6581 SidTrace.c perfect6581/perfect6581.c perfect6581/netlist_sim.c -o SidTrace
./SidTrace < Noise.trace > Noise.new && mv Noise.new Noise.trace
```

It runs about 60,000 cycles a second.
