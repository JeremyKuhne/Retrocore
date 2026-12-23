// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A file as it is found on a Model 100's tape.
/// </summary>
/// <param name="File">The file. The bytes of one whose data does not read are its header's ten after the name.</param>
/// <param name="IsWhole">Whether its data reads.</param>
/// <param name="Start">
///  The 80C85's cycles from the tape's start to the header's leader, with the motor's wait before it.
/// </param>
/// <param name="HeaderEnd">The cycles to the end of the header and the zeros after it.</param>
internal sealed record Trs80Model100Recording(Trs80Model100TapeFile File, bool IsWhole, long Start, long HeaderEnd);
