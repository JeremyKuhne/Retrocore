// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  Leaves an instruction whose bus cycle failed. The processor catches every one it throws and runs the 68030's
///  exception for it; what failed is in the processor.
/// </summary>
internal sealed class M68030BusFault : Exception;
