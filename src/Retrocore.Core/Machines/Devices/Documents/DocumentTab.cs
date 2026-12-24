// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A place that a tab goes to.
/// </summary>
/// <param name="Column">The place, in the paper's columns from the sheet's left edge.</param>
/// <param name="IsRight">Whether the text after the tab ends there, and doesn't start there.</param>
internal readonly record struct DocumentTab(int Column, bool IsRight);
