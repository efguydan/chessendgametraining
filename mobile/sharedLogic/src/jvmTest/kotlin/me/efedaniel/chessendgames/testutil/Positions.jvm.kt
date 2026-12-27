package me.efedaniel.chessendgames.testutil

internal actual fun environmentVariable(name: String): String? = System.getenv(name)
