// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C64;

namespace Retrocore.Hosting;

/// <summary>
///  The VIC-II's, SID's and CIAs' registers for the Variables view's Chips scope, read without side effects, as the 64
///  and the 128 have them at <c>$D000</c>, <c>$D400</c>, <c>$DC00</c> and <c>$DD00</c>.
/// </summary>
/// <remarks>
///  <para>
///   Each register is named by its address and what it holds, with the name <em>Mapping the Commodore 64</em> gives
///   it after it, and the values the chips keep that no read shows (the raster compare, the timers' latches, the
///   interrupt masks, the TOD alarm and the SID's write-only registers) come from the chips themselves.
///  </para>
/// </remarks>
/// <param name="vic">The VIC-II.</param>
/// <param name="video">The memory the VIC-II reads.</param>
/// <param name="videoBank">Gets the 16K the VIC-II reads, as CIA 2's port A chooses.</param>
/// <param name="sid">The SID.</param>
/// <param name="cpuHertz">The clock the SID counts.</param>
/// <param name="read">Reads the I/O at an address without side effects.</param>
/// <param name="bankChoice">What chooses the VIC-II's bank, for CIA 2's bank row.</param>
internal sealed class CommodoreChipViews(
    VicII vic,
    IVicIIMemory video,
    Func<int> videoBank,
    Sid sid,
    double cpuHertz,
    Func<int, byte> read,
    string bankChoice = "as port A's bits 0 and 1 choose, inverted")
{
    private byte Read(int address) => read(address);

    private static readonly string[] s_colours =
    [
        "black", "white", "red", "cyan", "purple", "green", "blue", "yellow",
        "orange", "brown", "light red", "dark grey", "grey", "light green", "light blue", "light grey"
    ];

    // The CIAs' names, CIA 1's and CIA 2's, by register.
    private static readonly string[][] s_ciaNames =
    [
        [
            "CIAPRA", "CIAPRB", "CIDDRA", "CIDDRB", "TIMALO, TIMAHI", "TIMBLO, TIMBHI", "TODTEN-TODHRS", "CIASDR",
            "CIAICR", "CIACRA", "CIACRB"
        ],
        [
            "CI2PRA", "CI2PRB", "C2DDRA", "C2DDRB", "TI2ALO, TI2AHI", "TI2BLO, TI2BHI", "TO2TEN-TO2HRS", "CI2SDR",
            "CI2ICR", "CI2CRA", "CI2CRB"
        ]
    ];

    private static string Colour(int value) => $"{value & 15} ({s_colours[value & 15]})";

    /// <summary>
    ///  Gets the VIC-II's summary: where the beam is, the mode and the bank.
    /// </summary>
    /// <returns>The text.</returns>
    internal string VicSummary()
    {
        return $"line {vic.Line}, cycle {vic.Cycle}; {VicMode()}; bank ${videoBank():X4}";
    }

    private string VicMode()
    {
        int control1 = Read(0xD011);
        bool extended = (control1 & 0x40) != 0;
        bool bitmap = (control1 & 0x20) != 0;
        bool multicolour = (Read(0xD016) & 0x10) != 0;
        return (extended, bitmap, multicolour) switch
        {
            (false, false, false) => "text",
            (false, false, true) => "multicolour text",
            (false, true, false) => "bitmap",
            (false, true, true) => "multicolour bitmap",
            (true, false, false) => "extended background colour text",
            _ => "invalid mode (black)"
        };
    }

    /// <summary>
    ///  Gets the VIC-II's registers.
    /// </summary>
    /// <returns>The registers.</returns>
    internal List<DebugChipRegister> VicRegisters()
    {
        int bank = videoBank();
        int control1 = Read(0xD011);
        int control2 = Read(0xD016);
        int memory = Read(0xD018);
        int flags = Read(0xD019);
        int mask = Read(0xD01A);
        List<DebugChipRegister> registers =
        [
            new("Mode", VicMode()),
            new(
                "$D011 Control 1 (SCROLY)",
                $"${control1:X2}: Y scroll {control1 & 7}, {((control1 & 8) != 0 ? 25 : 24)} rows, "
                    + $"display {((control1 & 0x10) != 0 ? "on" : "off")}",
                0xD011),
            new(
                "$D012 Raster (RASTER)",
                $"line {vic.Line}, cycle {vic.Cycle}; interrupt at line {vic.RasterCompare}",
                0xD012),
            new("$D013 Light pen (LPENX, LPENY)", $"X {Read(0xD013) * 2}, Y {Read(0xD014)}", 0xD013),
            new(
                "$D016 Control 2 (SCROLX)",
                $"${control2:X2}: X scroll {control2 & 7}, {((control2 & 8) != 0 ? 40 : 38)} columns",
                0xD016),
            new(
                "$D018 Memory (VMCSB)",
                $"${memory:X2}: screen ${bank + vic.ScreenAddress:X4}, characters ${bank + vic.CharacterAddress:X4}, "
                    + $"bitmap ${bank + ((memory & 8) << 10):X4}",
                0xD018),
            new("$D019 Interrupts (VICIRQ)", $"${flags:X2}: {VicInterrupts(flags)}", 0xD019),
            new("$D01A Interrupt mask (IRQMSK)", $"${mask:X2}: {VicInterrupts(mask)}", 0xD01A),
            new("$D01E Sprite collisions (SPSPCL)", $"${Read(0xD01E):X2}", 0xD01E),
            new("$D01F Sprite-data collisions (SPBGCL)", $"${Read(0xD01F):X2}", 0xD01F),
            new("$D020 Border (EXTCOL)", Colour(Read(0xD020)), 0xD020),
            new("$D021 Background 0 (BGCOL0)", Colour(Read(0xD021)), 0xD021),
            new("$D022 Background 1 (BGCOL1)", Colour(Read(0xD022)), 0xD022),
            new("$D023 Background 2 (BGCOL2)", Colour(Read(0xD023)), 0xD023),
            new("$D024 Background 3 (BGCOL3)", Colour(Read(0xD024)), 0xD024),
            new("$D025 Sprite multicolour 0 (SPMC0)", Colour(Read(0xD025)), 0xD025),
            new("$D026 Sprite multicolour 1 (SPMC1)", Colour(Read(0xD026)), 0xD026)
        ];

        int enabled = Read(0xD015);
        int high = Read(0xD010);
        int tall = Read(0xD017);
        int behind = Read(0xD01B);
        int multicolour = Read(0xD01C);
        int wide = Read(0xD01D);
        for (int sprite = 0; sprite < 8; sprite++)
        {
            int bit = 1 << sprite;
            int x = Read(0xD000 + (sprite * 2)) | ((high & bit) != 0 ? 0x100 : 0);
            int y = Read(0xD001 + (sprite * 2));
            List<string> parts =
            [
                (enabled & bit) != 0 ? "on" : "off",
                $"X {x}",
                $"Y {y}",
                $"colour {Colour(Read(0xD027 + sprite))}",

                // The sprite's pointer, in the screen's last eight bytes, times 64 is where its 63 bytes are in the
                // bank.
                $"data ${bank + (video.Fetch(vic.ScreenAddress + 0x3F8 + sprite) * 64):X4}"
            ];

            if ((multicolour & bit) != 0) { parts.Add("multicolour"); }
            if ((wide & bit) != 0) { parts.Add("double width"); }
            if ((tall & bit) != 0) { parts.Add("double height"); }
            if ((behind & bit) != 0) { parts.Add("behind the foreground"); }
            registers.Add(new(
                $"$D{sprite * 2:X3} Sprite {sprite} (SP{sprite}X, SP{sprite}Y)",
                string.Join(", ", parts),
                (ushort)(0xD000 + (sprite * 2))));
        }

        return registers;
    }

    private static string VicInterrupts(int bits)
    {
        List<string> sources = [];
        if ((bits & 1) != 0) { sources.Add("raster"); }
        if ((bits & 2) != 0) { sources.Add("sprite-data collision"); }
        if ((bits & 4) != 0) { sources.Add("sprite collision"); }
        if ((bits & 8) != 0) { sources.Add("light pen"); }
        return sources.Count == 0 ? "none" : string.Join(", ", sources);
    }

    /// <summary>
    ///  Gets the SID's summary: its model and volume, and each voice's gate.
    /// </summary>
    /// <returns>The text.</returns>
    internal string SidSummary()
    {
        string gates = string.Concat(
            Enumerable.Range(0, 3).Select(voice => (sid.Written((voice * 7) + 4) & 1) != 0 ? "G" : "-"));

        return $"{(sid.Model == SidModel.Mos8580 ? "8580" : "6581")}, volume {sid.Written(0x18) & 15}, gates {gates}";
    }

    /// <summary>
    ///  Gets the SID's registers.
    /// </summary>
    /// <returns>The registers.</returns>
    internal List<DebugChipRegister> SidRegisters()
    {
        List<DebugChipRegister> registers = [];
        for (int voice = 0; voice < 3; voice++)
        {
            int at = voice * 7;
            int frequency = sid.Written(at) | (sid.Written(at + 1) << 8);
            int pulse = sid.Written(at + 2) | ((sid.Written(at + 3) & 15) << 8);
            int control = sid.Written(at + 4);
            int attackDecay = sid.Written(at + 5);
            int sustainRelease = sid.Written(at + 6);
            double hertz = frequency * cpuHertz / (1 << 24);
            registers.Add(new(
                $"$D4{at:X2} Voice {voice + 1} (FRELO{voice + 1}-SUREL{voice + 1})",
                $"frequency ${frequency:X4} ({hertz:0.#} Hz), pulse ${pulse:X3}, {Waveforms(control)}, "
                    + $"attack {attackDecay >> 4}, decay {attackDecay & 15}, "
                    + $"sustain {sustainRelease >> 4}, release {sustainRelease & 15}",
                (ushort)(0xD400 + at)));
        }

        int cutoff = (sid.Written(0x15) & 7) | (sid.Written(0x16) << 3);
        int routing = sid.Written(0x17);
        int modeVolume = sid.Written(0x18);
        registers.Add(new("$D415 Filter cutoff (CUTLO, CUTHI)", $"${cutoff:X3}", 0xD415));
        registers.Add(new(
            "$D417 Resonance and routing (RESON)",
            $"${routing:X2}: resonance {routing >> 4}, filters {Filtered(routing)}",
            0xD417));

        registers.Add(new(
            "$D418 Mode and volume (SIGVOL)",
            $"${modeVolume:X2}: {FilterModes(modeVolume)}, volume {modeVolume & 15}",
            0xD418));

        registers.Add(new("$D419 Paddles (POTX, POTY)", $"X {Read(0xD419)}, Y {Read(0xD41A)}", 0xD419));
        registers.Add(new("$D41B Voice 3 oscillator (RANDOM)", $"${Read(0xD41B):X2}", 0xD41B));
        registers.Add(new("$D41C Voice 3 envelope (ENV3)", $"${Read(0xD41C):X2}", 0xD41C));
        return registers;
    }

    private static string Waveforms(int control)
    {
        List<string> parts = [];
        if ((control & 0x10) != 0) { parts.Add("triangle"); }
        if ((control & 0x20) != 0) { parts.Add("sawtooth"); }
        if ((control & 0x40) != 0) { parts.Add("pulse"); }
        if ((control & 0x80) != 0) { parts.Add("noise"); }
        if (parts.Count == 0) { parts.Add("no waveform"); }
        if ((control & 2) != 0) { parts.Add("sync"); }
        if ((control & 4) != 0) { parts.Add("ring"); }
        if ((control & 8) != 0) { parts.Add("test"); }
        parts.Add((control & 1) != 0 ? "gate on" : "gate off");
        return string.Join(", ", parts);
    }

    private static string Filtered(int routing)
    {
        List<string> parts = [];
        for (int voice = 0; voice < 3; voice++)
        {
            if ((routing & (1 << voice)) != 0) { parts.Add($"voice {voice + 1}"); }
        }

        if ((routing & 8) != 0) { parts.Add("external input"); }
        return parts.Count == 0 ? "nothing" : string.Join(", ", parts);
    }

    private static string FilterModes(int modeVolume)
    {
        List<string> parts = [];
        if ((modeVolume & 0x10) != 0) { parts.Add("low-pass"); }
        if ((modeVolume & 0x20) != 0) { parts.Add("band-pass"); }
        if ((modeVolume & 0x40) != 0) { parts.Add("high-pass"); }
        if ((modeVolume & 0x80) != 0) { parts.Add("voice 3 off"); }
        return parts.Count == 0 ? "no filter mode" : string.Join(", ", parts);
    }

    /// <summary>
    ///  Gets a CIA's summary: its timers and whether it interrupts.
    /// </summary>
    /// <param name="cia">The CIA.</param>
    /// <param name="at">Its address, <c>$DC00</c> for CIA 1 or <c>$DD00</c> for CIA 2.</param>
    /// <returns>The text.</returns>
    internal string CiaSummary(Cia6526 cia, int at)
    {
        string a = (Read(at + 14) & 1) != 0 ? "running" : "stopped";
        string b = (Read(at + 15) & 1) != 0 ? "running" : "stopped";
        return $"timer A {a}, timer B {b}, {(cia.InterruptRequested ? "interrupting" : "not interrupting")}";
    }

    /// <summary>
    ///  Gets a CIA's registers.
    /// </summary>
    /// <param name="cia">The CIA.</param>
    /// <param name="at">Its address, <c>$DC00</c> for CIA 1 or <c>$DD00</c> for CIA 2.</param>
    /// <returns>The registers.</returns>
    internal List<DebugChipRegister> CiaRegisters(Cia6526 cia, int at)
    {
        int controlA = Read(at + 14);
        int controlB = Read(at + 15);
        int flags = Read(at + 13);
        (byte tenths, byte seconds, byte minutes, byte hours) = cia.Alarm;
        string[] names = s_ciaNames[at == 0xDC00 ? 0 : 1];
        string mask = $"mask ${cia.InterruptMask:X2}: {CiaInterrupts(cia.InterruptMask)}";
        List<DebugChipRegister> registers =
        [
            new(
                $"${at:X4} Port A ({names[0]})",
                $"${Read(at):X2}, directions ${Read(at + 2):X2} ({names[2]})",
                (ushort)at),
            new(
                $"${at + 1:X4} Port B ({names[1]})",
                $"${Read(at + 1):X2}, directions ${Read(at + 3):X2} ({names[3]})",
                (ushort)(at + 1)),
            new(
                $"${at + 4:X4} Timer A ({names[4]})",
                $"${Read(at + 4) | (Read(at + 5) << 8):X4}, latch ${cia.TimerALatch:X4}, {Timer(controlA, b: false)}",
                (ushort)(at + 4)),
            new(
                $"${at + 6:X4} Timer B ({names[5]})",
                $"${Read(at + 6) | (Read(at + 7) << 8):X4}, latch ${cia.TimerBLatch:X4}, {Timer(controlB, b: true)}",
                (ushort)(at + 6)),
            new(
                $"${at + 8:X4} Time of day ({names[6]})",
                $"{TimeOfDay(Read(at + 11), Read(at + 10), Read(at + 9), Read(at + 8))}, "
                    + $"alarm {TimeOfDay(hours, minutes, seconds, tenths)}, {((controlA & 0x80) != 0 ? 50 : 60)} Hz",
                (ushort)(at + 8)),
            new(
                $"${at + 12:X4} Serial data ({names[7]})",
                $"${Read(at + 12):X2}, {((controlA & 0x40) != 0 ? "out" : "in")}",
                (ushort)(at + 12)),
            new(
                $"${at + 13:X4} Interrupts ({names[8]})",
                $"${flags:X2}: {CiaInterrupts(flags)}; {mask}",
                (ushort)(at + 13)),
            new($"${at + 14:X4} Control A ({names[9]})", $"${controlA:X2}", (ushort)(at + 14)),
            new($"${at + 15:X4} Control B ({names[10]})", $"${controlB:X2}", (ushort)(at + 15))
        ];

        if (at == 0xDD00)
        {
            int bank = videoBank();
            string range = $"${bank:X4}-${bank + 0x3FFF:X4}";
            registers.Insert(0, new("VIC-II bank", $"{range}, {bankChoice}"));
        }

        return registers;
    }

    private static string Timer(int control, bool b)
    {
        string input = (b ? (control >> 5) & 3 : (control >> 5) & 1) switch
        {
            0 => "counting cycles",
            1 => "counting CNT",
            2 => "counting timer A",
            _ => "counting timer A with CNT"
        };

        string running = (control & 1) != 0 ? "running" : "stopped";
        return $"{running}, {((control & 8) != 0 ? "one-shot" : "continuous")}, {input}";
    }

    private static string TimeOfDay(int hours, int minutes, int seconds, int tenths) =>
        $"{hours & 0x1F:X}:{minutes:X2}:{seconds:X2}.{tenths & 15:X} {((hours & 0x80) != 0 ? "PM" : "AM")}";

    private static string CiaInterrupts(int bits)
    {
        List<string> sources = [];
        if ((bits & 1) != 0) { sources.Add("timer A"); }
        if ((bits & 2) != 0) { sources.Add("timer B"); }
        if ((bits & 4) != 0) { sources.Add("alarm"); }
        if ((bits & 8) != 0) { sources.Add("serial"); }
        if ((bits & 16) != 0) { sources.Add("FLAG"); }
        return sources.Count == 0 ? "none" : string.Join(", ", sources);
    }
}
