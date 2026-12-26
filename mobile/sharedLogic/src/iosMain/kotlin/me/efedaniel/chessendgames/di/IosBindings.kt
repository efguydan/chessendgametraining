package me.efedaniel.chessendgames.di

import dev.zacsweers.metro.AppScope
import dev.zacsweers.metro.BindingContainer
import dev.zacsweers.metro.ContributesTo
import dev.zacsweers.metro.Provides
import dev.zacsweers.metro.SingleIn
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.engine.darwin.Darwin
import platform.Foundation.NSURLRequestReturnCacheDataElseLoad

@ContributesTo(AppScope::class)
@BindingContainer
internal object IosBindings {

    /** The tablebase never changes its answer about a position, so a cached one is as good as a new one. */
    @Provides
    @SingleIn(AppScope::class)
    fun httpEngine(): HttpClientEngine = Darwin.create {
        configureRequest { setCachePolicy(NSURLRequestReturnCacheDataElseLoad) }
    }
}
