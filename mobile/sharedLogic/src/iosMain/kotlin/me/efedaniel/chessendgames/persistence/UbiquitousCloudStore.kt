package me.efedaniel.chessendgames.persistence

import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.callbackFlow
import me.efedaniel.chessendgames.data.local.CloudStore
import platform.Foundation.NSNotificationCenter
import platform.Foundation.NSUbiquitousKeyValueStore
import platform.Foundation.NSUbiquitousKeyValueStoreDidChangeExternallyNotification

/** One value in the player's iCloud key-value store. Without iCloud, nothing reaches other devices. */
internal class UbiquitousCloudStore(private val key: String) : CloudStore {
    private val store = NSUbiquitousKeyValueStore.defaultStore

    override fun read(): String? = store.stringForKey(key)

    override fun write(value: String) {
        store.setString(value, forKey = key)
    }

    override val externalChanges: Flow<Unit> = callbackFlow {
        val observer = NSNotificationCenter.defaultCenter.addObserverForName(
            NSUbiquitousKeyValueStoreDidChangeExternallyNotification, `object` = store, queue = null,
        ) { trySend(Unit) }
        // Fetches what arrived while the app was not running.
        store.synchronize()
        awaitClose { NSNotificationCenter.defaultCenter.removeObserver(observer) }
    }.buffer(Channel.CONFLATED)
}
