// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The TI-99/4A's cassette interface: the motor controls of CS1 and CS2, the audio gate, the tape output and the
///  tape input, on the 9901's P6-P9 and P11.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the documents of <c>docs/Ti99.md</c>, numbered as there. The 9901's CRU bits 22-25 are cassette
///   control 1 and 2 (motor control), the audio gate and the tape output, and bit 27 the tape input [3 A.5] [5 p. 409].
///   On the schematic [8, sheet 3] P6 and P7 each drive an optocoupler whose transistor is the remote jack of CAS CNTRL
///   1 or 2, P9 reaches MAG OUT through a filter, and MAG IN reaches P11 through a coupling capacitor and a comparator
///   with feedback. The GPL guide [6 App. I] gives bit 24 set as the data being read heard, clear as not heard, and
///   both motors left on when no cassette I/O is going on; the console turns the audio gate and the motors on at
///   power-up [9]. Sheet 3 seems to say the opposite of the GPL guide: P8 drives the base of Q400, whose collector
///   pulls the tape audio's path to the console's sound (SNDIN) to ground, so a high P8 would mute it. This model
///   follows the guide's words; which holds on a real console is open.
///  </para>
///  <para>
///   This model's reading: a motor runs while its port is an output driven high, which lights the optocoupler; a
///   port that is an input drives nothing, so its motor is stopped. The tape output records while the port is an
///   output, at the level it drives, and low otherwise. One MAG IN line serves both recorders [8, sheet 3]; this
///   model's choice is to take CS1's playing recording while CS1's motor runs, otherwise CS2's while its motor runs,
///   otherwise high. With the audio gate set, the input is heard through the console's sound (<see cref="Heard"/>).
///   Each deck moves by the processor's clocks since the last time at the levels the ports had then, and the input is
///   set for what the processor does next.
///  </para>
///  <para>
///   The console leaves both motors on while no cassette I/O goes on [6 App. I], so a tape that played whenever its
///   motor ran would run out during the menus; on a real recorder the user presses PLAY when the cassette routine
///   asks. This model presses it for them: a tape put in to play waits, PLAY up, until the console first reads the
///   tape input (<see cref="InputBit"/>, by any instruction) with that recorder's motor running, which it takes to be
///   the cassette routine reading; that nothing else reads the bit is to be checked with the console ROMs. PLAY then
///   stays down, as a recorder's key does. A tape put in to record moves as soon as the motor runs.
///  </para>
/// </remarks>
public sealed class Ti99Cassette
{
    /// <summary>
    ///  The port of CS1's motor control (CRU bit 22).
    /// </summary>
    public const int Cs1MotorPort = 6;

    /// <summary>
    ///  The port of CS2's motor control (CRU bit 23).
    /// </summary>
    public const int Cs2MotorPort = 7;

    /// <summary>
    ///  The port of the audio gate (CRU bit 24).
    /// </summary>
    public const int AudioGatePort = 8;

    /// <summary>
    ///  The port of the tape output (CRU bit 25).
    /// </summary>
    public const int OutputPort = 9;

    /// <summary>
    ///  The port of the tape input (CRU bit 27).
    /// </summary>
    public const int InputPort = 11;

    /// <summary>
    ///  The tape input's CRU bit.
    /// </summary>
    public const int InputBit = 16 + InputPort;

    // How loud the gated input is in the console's sound, on the sound chip's scale of 0 to 1; added to the chip's
    // output, the mix can pass that scale, and the audio's clamp then limits it.
    private const float HeardLevel = 0.25f;

    private bool _cs1Motor;
    private bool _cs2Motor;
    private bool _output;

    /// <summary>
    ///  Gets the recorder on CS1.
    /// </summary>
    public Ti99TapeDeck Cs1 { get; } = new();

    /// <summary>
    ///  Gets the recorder on CS2.
    /// </summary>
    public Ti99TapeDeck Cs2 { get; } = new();

    /// <summary>
    ///  Gets whether CS1's motor runs.
    /// </summary>
    public bool Cs1Motor => _cs1Motor;

    /// <summary>
    ///  Gets whether CS2's motor runs.
    /// </summary>
    public bool Cs2Motor => _cs2Motor;

    /// <summary>
    ///  Gets whether the audio gate lets the tape input be heard.
    /// </summary>
    public bool AudioGate { get; private set; }

    /// <summary>
    ///  Gets the level the tape input gives P11.
    /// </summary>
    public bool Input { get; private set; } = true;

    /// <summary>
    ///  Gets what the console's sound hears of the tape input: nothing unless the audio gate is set and a recording
    ///  plays into it, otherwise a square wave either side of silence.
    /// </summary>
    public float Heard => AudioGate && Playing() is not null ? (Input ? HeardLevel : -HeardLevel) : 0;

    /// <summary>
    ///  Moves the tapes on by processor clocks at the ports' levels before them, then takes the ports' levels now and sets
    ///  the tape input on P11.
    /// </summary>
    /// <param name="clocks">The processor clocks since the last call.</param>
    /// <param name="psi">The 9901.</param>
    internal void Advance(long clocks, Tms9901 psi)
    {
        if (_cs1Motor) { Cs1.Advance(clocks, _output); }
        if (_cs2Motor) { Cs2.Advance(clocks, _output); }
        Sample(psi);
    }

    /// <summary>
    ///  Presses PLAY on each recorder whose tape waits for it and whose motor runs, as the console reads the tape
    ///  input, and sets P11 to what the read then sees.
    /// </summary>
    /// <param name="psi">The 9901.</param>
    internal void InputRead(Tms9901 psi)
    {
        if (_cs1Motor) { Cs1.PressPlay(); }
        if (_cs2Motor) { Cs2.PressPlay(); }
        Input = Playing()?.Input ?? true;
        psi.SetPortPin(InputPort, Input);
    }

    /// <summary>
    ///  Takes the ports' levels and sets the tape input on P11, without moving the tapes.
    /// </summary>
    /// <param name="psi">The 9901.</param>
    internal void Sample(Tms9901 psi)
    {
        _cs1Motor = Driven(psi, Cs1MotorPort);
        _cs2Motor = Driven(psi, Cs2MotorPort);
        AudioGate = Driven(psi, AudioGatePort);
        _output = Driven(psi, OutputPort);
        Input = Playing()?.Input ?? true;
        psi.SetPortPin(InputPort, Input);
    }

    // The deck whose recording reaches MAG IN.
    private Ti99TapeDeck? Playing()
    {
        if (_cs1Motor && Cs1.Mode == TapeMode.Playing && Cs1.PlayDown) { return Cs1; }
        return _cs2Motor && Cs2.Mode == TapeMode.Playing && Cs2.PlayDown ? Cs2 : null;
    }

    // Whether a port is an output driven high.
    private static bool Driven(Tms9901 psi, int port)
    {
        int bit = 1 << port;
        return (psi.OutputPorts & psi.PortOutputs & bit) != 0;
    }
}
