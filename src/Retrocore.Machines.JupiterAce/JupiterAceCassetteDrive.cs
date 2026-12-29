// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  The Jupiter Ace's cassette recorder as a device: a <c>.tap</c> or <c>.tzx</c> tape played or recorded, or a
///  <c>.wav</c> recording played.
/// </summary>
/// <remarks>
///  <para>
///   The ROM's signal is the Spectrum's, so the recorder is the Spectrum's too. Its <c>.tap</c> files aren't
///   (<see cref="SpectrumTapeCodec.AceTap"/>).
///  </para>
/// </remarks>
public sealed class JupiterAceCassetteDrive : SpectrumTapeDrive
{
    /// <summary>
    ///  Builds the device over a cassette recorder.
    /// </summary>
    /// <param name="cassette">The recorder.</param>
    internal JupiterAceCassetteDrive(SpectrumCassette cassette) : base(
        cassette,
        new()
        {
            Name = "Cassette",
            Description = "Cassette recorder, which starts when a program listens",
            Controller = "bit 3 of port $FE, which writes the tape, and bit 5, which reads it",
            Formats = ["tap", "tzx", "wav"],
            SaveFormats = ["tap", "tzx"],
            Blanks = [BlankMedium.RecordingTape("tap", "tzx")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        },
        SpectrumTapeCodec.AceTap)
    {
    }
}
