// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.States;

/// <summary>
///  A machine's state cannot be saved, or a saved one cannot be put in this machine.
/// </summary>
/// <param name="message">Why, for the user.</param>
public sealed class SaveStateException(string message) : Exception(message);
