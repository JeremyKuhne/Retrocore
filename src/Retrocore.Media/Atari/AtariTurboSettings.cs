// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Atari;

/// <summary>
///  How the turbo blocks after a <c>.cas</c> file's <c>pwms</c> chunk hold their pulses.
/// </summary>
/// <param name="Rate">The rate, in hertz, lengths count.</param>
/// <param name="FallsFirst">Whether a pulse's falling half comes before its rising one.</param>
/// <param name="HighBitFirst">Whether a byte's high bit comes first.</param>
public readonly record struct AtariTurboSettings(int Rate, bool FallsFirst, bool HighBitFirst);
