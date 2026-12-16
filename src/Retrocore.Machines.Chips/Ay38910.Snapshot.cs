// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ay38910
{
    /// <summary>
    ///  A sound chip's captured state, from <see cref="CaptureState"/>: its registers, its tone, noise and envelope
    ///  generators, its ports' inputs, and its output as last worked out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It is a value only <see cref="RestoreState"/> reads.
    ///  </para>
    /// </remarks>
    public readonly struct Snapshot
    {
        /// <summary>
        ///  A copy of the sixteen registers.
        /// </summary>
        internal readonly byte[] Registers;

        /// <summary>
        ///  A copy of the three tone counters.
        /// </summary>
        internal readonly int[] ToneCounters;

        /// <summary>
        ///  A copy of the three tone outputs.
        /// </summary>
        internal readonly bool[] Tones;

        /// <summary>
        ///  The clock divider.
        /// </summary>
        internal readonly int Divider;

        /// <summary>
        ///  The noise counter.
        /// </summary>
        internal readonly int NoiseCounter;

        /// <summary>
        ///  The noise shift register.
        /// </summary>
        internal readonly uint Noise;

        /// <summary>
        ///  The envelope counter.
        /// </summary>
        internal readonly int EnvelopeCounter;

        /// <summary>
        ///  The envelope's step.
        /// </summary>
        internal readonly int EnvelopeStep;

        /// <summary>
        ///  Whether the envelope rises.
        /// </summary>
        internal readonly bool EnvelopeRising;

        /// <summary>
        ///  Whether the envelope holds.
        /// </summary>
        internal readonly bool EnvelopeHolding;

        /// <summary>
        ///  The latched register address.
        /// </summary>
        internal readonly int Address;

        /// <summary>
        ///  What drives port A when it is an input.
        /// </summary>
        internal readonly byte PortAInput;

        /// <summary>
        ///  What drives port B when it is an input.
        /// </summary>
        internal readonly byte PortBInput;

        /// <summary>
        ///  Whether the output needs working out again.
        /// </summary>
        internal readonly bool OutputDirty;

        /// <summary>
        ///  The output as last worked out.
        /// </summary>
        internal readonly float Output;

        /// <summary>
        ///  The channels whose tone reaches the output.
        /// </summary>
        internal readonly int ToneOutputMask;

        /// <summary>
        ///  The channels whose noise reaches the output.
        /// </summary>
        internal readonly int NoiseOutputMask;

        /// <summary>
        ///  Whether a channel follows the envelope.
        /// </summary>
        internal readonly bool EnvelopeAffectsOutput;

        /// <summary>
        ///  Captures a chip's state.
        /// </summary>
        /// <param name="chip">The chip.</param>
        internal Snapshot(Ay38910 chip)
        {
            Registers = [.. chip._registers];
            ToneCounters = [.. chip._toneCounters];
            Tones = [.. chip._tones];
            Divider = chip._divider;
            NoiseCounter = chip._noiseCounter;
            Noise = chip._noise;
            EnvelopeCounter = chip._envelopeCounter;
            EnvelopeStep = chip._envelopeStep;
            EnvelopeRising = chip._envelopeRising;
            EnvelopeHolding = chip._envelopeHolding;
            Address = chip._address;
            PortAInput = chip.PortAInput;
            PortBInput = chip.PortBInput;
            OutputDirty = chip._outputDirty;
            Output = chip._output;
            ToneOutputMask = chip._toneOutputMask;
            NoiseOutputMask = chip._noiseOutputMask;
            EnvelopeAffectsOutput = chip._envelopeAffectsOutput;
        }
    }
}
