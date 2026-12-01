// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Ay38910
{
    /// <summary>
    ///  Captures the chip's state as it stands.
    /// </summary>
    /// <returns>The snapshot.</returns>
    public Snapshot CaptureState() => new(this);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    /// <exception cref="ArgumentException">The snapshot is not one <see cref="CaptureState"/> made.</exception>
    public void RestoreState(in Snapshot snapshot)
    {
        if (snapshot.Registers is null)
        {
            throw new ArgumentException("A state from CaptureState is required.", nameof(snapshot));
        }

        snapshot.Registers.CopyTo(_registers, 0);
        snapshot.ToneCounters.CopyTo(_toneCounters, 0);
        snapshot.Tones.CopyTo(_tones, 0);
        _divider = snapshot.Divider;
        _noiseCounter = snapshot.NoiseCounter;
        _noise = snapshot.Noise;
        _envelopeCounter = snapshot.EnvelopeCounter;
        _envelopeStep = snapshot.EnvelopeStep;
        _envelopeRising = snapshot.EnvelopeRising;
        _envelopeHolding = snapshot.EnvelopeHolding;
        _address = snapshot.Address;
        PortAInput = snapshot.PortAInput;
        PortBInput = snapshot.PortBInput;
        _outputDirty = snapshot.OutputDirty;
        _output = snapshot.Output;
        _toneOutputMask = snapshot.ToneOutputMask;
        _noiseOutputMask = snapshot.NoiseOutputMask;
        _envelopeAffectsOutput = snapshot.EnvelopeAffectsOutput;
    }
}
