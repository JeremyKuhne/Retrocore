// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Zx81;

/// <summary>
///  The ZX80's or ZX81's cassette recorder as a device: a <c>.tzx</c> tape or a program's file played or recorded, or a
///  <c>.wav</c> recording played.
/// </summary>
public sealed class Zx81CassetteDrive : SpectrumTapeDrive
{
    /// <summary>
    ///  Builds the device over a cassette recorder.
    /// </summary>
    /// <param name="cassette">The recorder.</param>
    /// <param name="hasZx80Rom">Whether the ROM is the ZX80's, whose programs have files of their own.</param>
    internal Zx81CassetteDrive(Zx81Cassette cassette, bool hasZx80Rom) : base(
        cassette,
        new()
        {
            Name = "Cassette",
            Description = "Cassette recorder, which starts when a program listens",
            Controller = "the video signal, which is written to the tape too, and bit 7 of port $FE, which reads it",
            Formats = hasZx80Rom ? ["o", "tzx", "wav"] : ["p", "p81", "tzx", "wav"],
            SaveFormats = hasZx80Rom ? ["tzx", "o"] : ["tzx", "p", "p81"],
            Blanks = [hasZx80Rom ? BlankMedium.RecordingTape("tzx", "o") : BlankMedium.RecordingTape("tzx", "p", "p81")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        },
        SpectrumTapeCodec.Tzx)
    {
    }
}
