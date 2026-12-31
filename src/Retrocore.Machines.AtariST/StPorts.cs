// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Atari ST's printer, RS-232 and MIDI ports, and what is at the other end of each: files of the host's, and
///  characters it sends.
/// </summary>
/// <remarks>
///  <para>
///   The printer takes the sound chip's port B when port A's bit 5, <c>STROBE</c>, falls, and its <c>BUSY</c> is the
///   68901's bit 0 [1, section 5.3], the only line that it answers on. TOS makes port A an output before it writes it,
///   which drops the strobe for a moment at every start; a printer takes a 0 then, and prints nothing for it, so that
///   one is left out here.
///  </para>
///  <para>
///   The RS-232 port is the 68901's serial port, at the rate its timer D gives. The device there is taken as ready:
///   <c>CTS</c> and <c>DCD</c> are on, which the line receivers invert to low on the 68901's bits 2 and 1, and
///   <c>RI</c>, bit 6, is off [1, section 5.4]. MIDI is a 6850 at 31,250 baud [1, section 5.5]. The host's characters
///   go to both at the line's rate, each once the program has read the last.
///  </para>
///  <para>
///   Reference: [1] <em>Engineering Hardware Specification of the Atari ST Computer System</em> (Atari, 7 January
///   1986).
///  </para>
/// </remarks>
public sealed class StPorts
{
    private const byte Strobe = 0x20;

    // The strobe as it was last, high while port A is an input, as its pins are pulled up; and whether port A was an
    // output then.
    private bool _strobe = true;
    private bool _driven;

    /// <summary>
    ///  Creates the ports.
    /// </summary>
    /// <param name="mfp">The 68901.</param>
    /// <param name="midi">The MIDI ports' 6850.</param>
    /// <param name="boardClocksPerSecond">The board clock.</param>
    internal StPorts(Mk68901 mfp, Acia6850 midi, ulong boardClocksPerSecond)
    {
        PrinterPort = new((long)boardClocksPerSecond, "the YM2149's port B");
        SerialSender = new(mfp);
        Serial.Input = SerialSender;
        mfp.Transmitted = Serial.Send;
        MidiSender = new(midi);
        Midi.Input = MidiSender;
        midi.Transmitted = Midi.Send;
    }

    /// <summary>
    ///  Gets the printer port.
    /// </summary>
    public ParallelPort PrinterPort { get; }

    /// <summary>
    ///  Gets the printer, which the host sends to a file.
    /// </summary>
    public OutputDevice Printer => PrinterPort.Device;

    /// <summary>
    ///  Gets the RS-232 port's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Serial { get; } =
        OutputDevice.SerialPort("serial", "Serial port", "RS-232 serial port", "MK68901");

    /// <summary>
    ///  Gets the MIDI output, which the host sends to a file.
    /// </summary>
    public OutputDevice Midi { get; } =
        OutputDevice.SerialPort("midi", "MIDI ports", "MIDI OUT and IN, 31,250 baud", "MC6850");

    /// <summary>
    ///  Gets the far end of the RS-232 line, which sends the host's characters.
    /// </summary>
    public SerialSender SerialSender { get; }

    /// <summary>
    ///  Gets what is at MIDI IN, which sends the host's bytes.
    /// </summary>
    public SerialSender MidiSender { get; }

    /// <summary>
    ///  Takes the sound chip's ports: the printer takes port B's byte as port A's strobe falls.
    /// </summary>
    /// <param name="chip">The sound chip.</param>
    internal void PortsChanged(Ay38910 chip)
    {
        bool strobe = (chip.PortA & Strobe) != 0;
        if (_strobe && !strobe && _driven) { PrinterPort.Strobe(chip.PortB); }
        _strobe = strobe;
        _driven = chip.PortAIsOutput;
    }
}
