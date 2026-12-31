// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Sol;

/// <summary>
///  The Sol's onboard parallel data interface (<c>J2</c> PDI): 8-bit latched output (<c>U95</c>/<c>U96</c>) and
///  input (<c>PID0–7</c> through the <c>U78</c>/<c>U79</c> <c>74LS253</c> multiplexers with <c>U72</c>
///  <c>74LS109</c> as the <c>PDR*</c>/<c>PIAK</c> handshake flip-flop) at port <c>$FD</c>, with active-low
///  <c>PDR</c>/<c>PXDR</c> status and <c>PIE</c>/<c>PUS</c> control at port <c>$FA</c> (<em>Sol Systems Manual</em>,
///  730000, 4th printing, Feb 1978, §7.9.3 p. VII-31, §8.5.3 pp. VIII-18..19; schematic <c>102002</c>, Sheets 2–3,
///  pp. X-15..16).
/// </summary>
public sealed class SolParallel
{
    // OUT $FA control bit masks for parallel input enable (PIE) and parallel unit select (PUS).
    private const byte InputEnableMask = 0x08;
    private const byte UnitSelectMask = 0x10;

    private bool _connected = true;

    /// <summary>
    ///  Gets the Centronics-style printer cable attached to <c>J2</c>.
    /// </summary>
    public ParallelPort Cable { get; } = new(SolTiming.ClockHertz, "the parallel port, ports $FA and $FD");

    /// <summary>
    ///  Gets the host-facing printer output device.
    /// </summary>
    public OutputDevice Device => Cable.Device;

    /// <summary>
    ///  Gets or sets whether a peripheral is plugged into <c>J2</c>. When <see langword="false"/>,
    ///  <see cref="OutputReady"/> is <see langword="false"/> (<c>PXDR</c> floats high <c>1</c>),
    ///  <see cref="InputReady"/> is cleared (<c>PDR</c> floats high <c>1</c>),
    ///  <see cref="ReadData"/> and <see cref="PeekData"/> return <c>$FF</c>, and writes latch <see cref="Output"/>
    ///  without strobing <see cref="Cable"/>.
    /// </summary>
    public bool Connected
    {
        get => _connected;
        set
        {
            _connected = value;
            if (!value)
            {
                InputReady = false;
            }
        }
    }

    /// <summary>
    ///  Gets the last byte latched at <c>U95</c>/<c>U96</c> (<c>OUT $FD</c>).
    /// </summary>
    public byte Output { get; private set; }

    /// <summary>
    ///  Gets the last byte supplied by an external parallel source on <c>PID0–7</c> (<c>U78</c>/<c>U79</c>).
    /// </summary>
    public byte Input { get; private set; } = 0xFF;

    /// <summary>
    ///  Gets whether an unread parallel input byte is waiting (<c>IN $FA</c> bit 1 <c>PDR</c>, active-low).
    /// </summary>
    public bool InputReady { get; private set; }

    /// <summary>
    ///  Gets whether the attached parallel output device can accept a byte (<c>IN $FA</c> bit 2 <c>PXDR</c>,
    ///  active-low: <c>0</c> when ready, <c>1</c> when busy or unplugged).
    /// </summary>
    public bool OutputReady =>
        Connected && (Cable.Lines & (PrinterLines.Busy | PrinterLines.Selected)) == PrinterLines.Selected;

    /// <summary>
    ///  Gets whether <c>OUT $FA</c> bit 3 asserts parallel input enable (<c>PIE</c>).
    /// </summary>
    public bool InputEnable { get; private set; }

    /// <summary>
    ///  Gets whether <c>OUT $FA</c> bit 4 asserts parallel unit select (<c>PUS</c>).
    /// </summary>
    public bool UnitSelect { get; private set; }

    /// <summary>
    ///  Gets whether the attached parallel cable requires per-cycle clocking (<c>docs/OnDemandDevices.md</c>).
    /// </summary>
    internal bool IsActive => Connected && !Cable.IsIdle;

    /// <summary>
    ///  Presents an incoming byte on <c>PID0–7</c> and clocks the <c>U72</c> (<c>74LS109</c>) <c>PDR*</c> handshake
    ///  flip-flop when <see cref="Connected"/> is <see langword="true"/>.
    /// </summary>
    /// <param name="value">The incoming data byte.</param>
    public void LatchInput(byte value)
    {
        Input = value;
        if (Connected)
        {
            InputReady = true;
        }
    }

    /// <summary>
    ///  Reads the parallel input latch (<c>IN $FD</c>), clearing <see cref="InputReady"/> when connected.
    /// </summary>
    /// <returns>The latched byte when connected, or <c>$FF</c> when unplugged.</returns>
    public byte ReadData()
    {
        if (!Connected)
        {
            return 0xFF;
        }

        InputReady = false;
        return Input;
    }

    /// <summary>
    ///  Returns the parallel input latch without clearing <see cref="InputReady"/>.
    /// </summary>
    /// <returns>The latched byte when connected, or <c>$FF</c> when unplugged.</returns>
    public byte PeekData() => Connected ? Input : (byte)0xFF;

    /// <summary>
    ///  Latches an outgoing byte into <c>U95</c>/<c>U96</c> (<c>OUT $FD</c>) and strobes <see cref="Cable"/> if
    ///  connected.
    /// </summary>
    /// <param name="value">The byte to output.</param>
    public void WriteData(byte value)
    {
        Output = value;
        if (Connected)
        {
            Cable.Strobe(value);
        }
    }

    /// <summary>
    ///  Updates <see cref="InputEnable"/> and <see cref="UnitSelect"/> from port <c>$FA</c>.
    /// </summary>
    /// <param name="value">The control byte written to port <c>$FA</c>.</param>
    internal void WriteControl(byte value)
    {
        InputEnable = (value & InputEnableMask) != 0;
        UnitSelect = (value & UnitSelectMask) != 0;
    }

    /// <summary>
    ///  Advances the attached printer cable by one CPU clock state.
    /// </summary>
    internal void Tick() => Cable.Advance(1);

    /// <summary>
    ///  Clears onboard parallel latches on <c>POC*</c>.
    /// </summary>
    internal void Reset()
    {
        Output = 0;
        InputReady = false;
        InputEnable = false;
        UnitSelect = false;
    }
}
