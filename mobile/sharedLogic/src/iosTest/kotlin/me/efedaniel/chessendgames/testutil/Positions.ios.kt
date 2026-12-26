package me.efedaniel.chessendgames.testutil

import platform.Foundation.NSProcessInfo

internal actual fun environmentVariable(name: String): String? =
    NSProcessInfo.processInfo.environment[name] as String?
