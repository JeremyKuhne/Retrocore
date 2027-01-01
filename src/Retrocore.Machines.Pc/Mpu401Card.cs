// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  Roland's MIDI interface for the PC's channel: an <see cref="Mpu401"/> at ports <c>330h</c> and <c>331h</c> on IRQ 2.
/// </summary>
/// <remarks>
///  <para>
///   The ports' use is from "Connection to the HOST" in Roland's <i>MPU-401 Technical Reference Manual</i>, version 1.5
///   (May 1985). It leaves the address and the interrupt to the computer's interface card, and no manual of that card
///   was found: these are the ones that PC software expects unless told otherwise.
///  </para>
///  <para>
///   What MIDI OUT sends goes to the <see cref="Modules"/>, and to <see cref="Device"/> while that has a file or is
///   watched. Without either it is lost, as on a cable with nothing at its end: the unit's clocks never stop.
///  </para>
/// </remarks>
public sealed class Mpu401Card : IPcCard
{
    /// <summary>
    ///  The first of the card's two ports.
    /// </summary>
    public const int FirstPort = 0x330;

    /// <summary>
    ///  The channel's interrupt line that the card uses.
    /// </summary>
    public const int InterruptLine = 2;

    /// <summary>
    ///  Creates the card.
    /// </summary>
    /// <param name="clock">The clock that <see cref="Advance"/> counts.</param>
    public Mpu401Card(ClockRate clock)
    {
        Device = new(
            "midi",
            DeviceKind.SerialPort,
            new()
            {
                Name = "MIDI OUT",
                Description = "MIDI OUT of a Roland MPU-401",
                Controller = "MPU-401 at port 330h",
                SaveFormats = ["bin"],
                Operations = MediaOperations.Record | MediaOperations.Eject
            });

        Unit = new(clock) { Transmitted = Record };
    }

    /// <summary>
    ///  Gets the MPU-401.
    /// </summary>
    public Mpu401 Unit { get; }

    /// <summary>
    ///  Gets MIDI OUT's output, which the host sends to a file.
    /// </summary>
    public OutputDevice Device { get; }

    /// <summary>
    ///  Gets the sound modules that play what the unit sends: an LAPC-I's own, and one on MIDI OUT.
    /// </summary>
    public IReadOnlyList<MidiModule> Modules { get; private set; } = [];

    /// <summary>
    ///  Connects a sound module. The machine's sound has it from when a sink is attached next.
    /// </summary>
    /// <param name="module">The module.</param>
    public void Connect(MidiModule module) => Modules = [.. Modules, module];

    /// <summary>
    ///  Puts the sound of the modules into what a sink gets.
    /// </summary>
    /// <param name="sink">The sink, or null for none.</param>
    /// <returns>The sink for the computer's sound, or null for none.</returns>
    public IAudioSink? Join(IAudioSink? sink)
    {
        foreach (MidiModule module in Modules) { sink = module.Join(sink); }
        return sink;
    }

    /// <summary>
    ///  Gets or sets what to do after a reset, which ends what the unit was sending in the middle.
    /// </summary>
    public Action? WasReset { get; set; }

    /// <summary>
    ///  Gets or sets what to do when the computer gives the unit a command, which a program does before it plays.
    /// </summary>
    public Action? WasCommanded { get; set; }

    /// <inheritdoc/>
    public bool IsReady => true;

    /// <inheritdoc/>
    public int InterruptRequests => Unit.Interrupt ? 1 << InterruptLine : 0;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) => PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
    }

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3FE) == FirstPort;

    /// <inheritdoc/>
    public byte ReadPort(int port) => (port & 1) == 0 ? Unit.ReadData() : Unit.Status;

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        if ((port & 1) == 0) { Unit.WriteData(value); }
        else
        {
            Unit.WriteCommand(value);
            WasCommanded?.Invoke();
        }
    }

    private void Record(byte value)
    {
        foreach (MidiModule module in Modules) { module.Receive(value); }
        if (Device.Media is not null || Device.Watched) { Device.Send(value); }
    }

    /// <inheritdoc/>
    public void Clock() => Advance(1);

    /// <summary>
    ///  Runs the card's clock.
    /// </summary>
    /// <param name="ticks">The ticks of the clock that the card was made for.</param>
    public void Advance(int ticks) => Unit.Advance(ticks);

    /// <inheritdoc/>
    public void Reset()
    {
        Unit.Reset();
        foreach (MidiModule module in Modules) { module.Reset(); }
        WasReset?.Invoke();
    }
}
