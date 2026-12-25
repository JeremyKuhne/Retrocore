// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  What a BASIC expression evaluates to.
/// </summary>
/// <param name="Value">The value.</param>
/// <param name="Double">
///  Whether it is double precision, which PRINT writes with 16 digits on Level II and MBASIC and 14 on the Model 100
///  and MSX.
/// </param>
/// <param name="Integer">
///  Whether it is an integer, which the Model 100's and MSX BASIC's arithmetic keeps for + - and *.
/// </param>
public readonly record struct BasicResult(BasicValue Value, bool Double = false, bool Integer = false);
