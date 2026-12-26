package me.efedaniel.chessendgames.persistence

import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import platform.Foundation.NSNotificationCenter
import platform.Foundation.NSUbiquitousKeyValueStore
import platform.Foundation.NSUbiquitousKeyValueStoreDidChangeExternallyNotification
import kotlin.test.Test
import kotlin.test.assertNull

/** The tests have no iCloud account, so this covers only what happens around it. */
class UbiquitousCloudStoreTest {
    private val store = UbiquitousCloudStore(key = "test")

    @Test
    fun holdsNothingAtFirst() = assertNull(store.read())

    @Test
    fun hearsAboutOtherDevices() = runTest {
        val change = async(start = CoroutineStart.UNDISPATCHED) { store.externalChanges.first() }
        testScheduler.runCurrent()
        NSNotificationCenter.defaultCenter.postNotificationName(
            NSUbiquitousKeyValueStoreDidChangeExternallyNotification,
            `object` = NSUbiquitousKeyValueStore.defaultStore,
        )
        change.await()
    }
}
