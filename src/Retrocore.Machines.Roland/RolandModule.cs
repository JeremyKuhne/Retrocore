// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Mcs96;

namespace Retrocore.Machines.Roland;

/// <summary>
///  A Roland MT-32 or CM-32L, a sound module that plays what comes in at its MIDI IN: an <see cref="Intel8098{TBus}"/> runs
///  Roland's own firmware, which plays on the <see cref="La32"/> and the <see cref="RolandReverb"/>.
/// </summary>
/// <remarks>
///  <para>
///   From Roland's <i>MT-32 Service Notes</i> (third edition, 1988), whose schematic gives the chips and their
///   connections. Which address the gate array gives each of them is from the firmware.
///  </para>
///  <para>
///   The processor's crystal is 12 MHz and its states take three periods of it, so a sample takes 125 states.
///  </para>
/// </remarks>
public sealed class RolandModule
{
    /// <summary>
    ///  The samples made in a second.
    /// </summary>
    public const int SampleRate = La32.SampleRate;

    /// <summary>
    ///  The length of the firmware's ROM.
    /// </summary>
    public const int FirmwareLength = 0x10000;

    /// <summary>
    ///  The characters on the display.
    /// </summary>
    public const int DisplayLength = 20;

    /// <summary>
    ///  The processor's states in a sample's time.
    /// </summary>
    internal const int StatesPerSample = 4_000_000 / SampleRate;

    // How loud the reverb is beside the sound that goes into it.
    private const float ReverbGain = 0.68f;

    private readonly Intel8098<RolandBoard> _processor;
    private readonly Queue<byte> _arriving = new();
    private long _due;

    /// <summary>
    ///  Creates the module and turns it on.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="firmware">The firmware's ROM.</param>
    /// <param name="sounds">The sound ROM.</param>
    public RolandModule(RolandModel model, ReadOnlySpan<byte> firmware, ReadOnlySpan<byte> sounds)
    {
        if (firmware.Length != FirmwareLength)
        {
            throw new ArgumentException("The module's firmware is a ROM of 64 KB.", nameof(firmware));
        }

        if (sounds.Length != SoundLength(model))
        {
            throw new ArgumentException($"The module's sound ROM has {SoundLength(model) / 1024} KB.", nameof(sounds));
        }

        Model = model;

        _processor = new(new RolandBoard(model, firmware.ToArray(), new La32(sounds)));
        Reset();
    }

    /// <summary>
    ///  Gets the model.
    /// </summary>
    public RolandModel Model { get; }

    /// <summary>
    ///  Gets the sound chip.
    /// </summary>
    public La32 Chip => _processor.Bus.Chip;

    /// <summary>
    ///  Gets the left level of the last sample, which loud music can take a little past -1 to 1.
    /// </summary>
    public float Left { get; private set; }

    /// <summary>
    ///  Gets the right level of the last sample, like <see cref="Left"/>.
    /// </summary>
    public float Right { get; private set; }

    /// <summary>
    ///  Gets the text on the display.
    /// </summary>
    public string Display => _processor.Bus.Display;

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    internal Intel8098<RolandBoard> Processor => _processor;

    /// <summary>
    ///  Gets the length of a model's sound ROM.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The bytes.</returns>
    public static int SoundLength(RolandModel model) => model == RolandModel.Cm32L ? 0x100000 : 0x80000;

    /// <summary>
    ///  Starts the module again, with its memory cleared. The processor's registers stay, as when its RESET pin does it.
    /// </summary>
    public void Reset()
    {
        _processor.Bus.Reset();
        _processor.Reset();
        _arriving.Clear();
        _due = (long)_processor.States;
        Left = Right = 0;
    }

    /// <summary>
    ///  Takes a byte at the MIDI IN. The bytes arrive one after another, 3,125 a second, and the rest wait.
    /// </summary>
    /// <param name="value">The byte.</param>
    public void Receive(byte value) => _arriving.Enqueue(value);

    /// <summary>
    ///  Runs the module for the time of a sample, and makes it.
    /// </summary>
    public void Sample()
    {
        ref RolandBoard board = ref _processor.Bus;
        _due += StatesPerSample;
        board.SampleStart = _processor.States;
        while ((long)_processor.States < _due)
        {
            if (_processor.CanReceive && _arriving.TryDequeue(out byte value)) { _processor.Receive(value); }
            board.States = _processor.States;
            _processor.SetExternalInterrupt(board.Chip.InterruptRequested && !board.CauseRead);
            board.CauseRead = false;
            _processor.Step();
        }

        La32 chip = board.Chip;
        chip.Sample();
        board.Reverb.Sample(chip.ReverbLeft + chip.ReverbRight);
        Left = chip.DryLeft + chip.ReverbLeft + (ReverbGain * board.Reverb.Left);
        Right = chip.DryRight + chip.ReverbRight + (ReverbGain * board.Reverb.Right);
    }
}
