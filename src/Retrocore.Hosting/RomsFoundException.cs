// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Ends a launch that only asks whether a folder holds a machine's dumps, which it does (<see cref="LaunchRoms.Holds"/>).
/// </summary>
internal sealed class RomsFoundException() : Exception("The folder holds the machine's ROMs.");