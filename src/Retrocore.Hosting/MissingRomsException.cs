// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A launch's argument exception for ROM dumps that are not there, rather than ones that cannot be read or an argument
///  that is wrong.
/// </summary>
/// <param name="message">What is missing, and how to give it.</param>
/// <param name="innerException">The exception that found it missing, or null.</param>
internal sealed class MissingRomsException(string message, Exception? innerException = null)
    : ArgumentException(message, innerException);
