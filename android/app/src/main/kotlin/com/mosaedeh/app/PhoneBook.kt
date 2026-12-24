package com.mosaedeh.app

import android.content.ContentProviderOperation
import android.content.ContentResolver
import android.net.Uri
import android.provider.ContactsContract
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.ContactsContract.CommonDataKinds.StructuredName
import android.provider.ContactsContract.Data
import android.provider.ContactsContract.PhoneLookup
import android.provider.ContactsContract.RawContacts

/** Adds and removes the contacts that this app created, and only those. */
class PhoneBook(private val resolver: ContentResolver) {

    /** For each number: "added", or "own" when the user already has it saved. */
    fun save(items: List<Map<String, Any?>>): Map<String, String> {
        val result = HashMap<String, String>()
        val fresh = items.filter {
            val phone = it["phone"] as String
            val own = known(phone)
            if (own) result[phone] = "own"
            !own
        }
        for (part in fresh.chunked(60)) {
            val ops = ArrayList<ContentProviderOperation>()
            for (item in part) {
                val at = ops.size
                // No account: Android then uses the user's default place for contacts.
                ops += ContentProviderOperation.newInsert(RawContacts.CONTENT_URI)
                    .withValue(RawContacts.AGGREGATION_MODE, RawContacts.AGGREGATION_MODE_DEFAULT)
                    .withYieldAllowed(true).build()
                ops += ContentProviderOperation.newInsert(Data.CONTENT_URI)
                    .withValueBackReference(Data.RAW_CONTACT_ID, at)
                    .withValue(Data.MIMETYPE, StructuredName.CONTENT_ITEM_TYPE)
                    .withValue(StructuredName.DISPLAY_NAME, item["name"])
                    .withValue(StructuredName.GIVEN_NAME, item["name"]).build()
                ops += ContentProviderOperation.newInsert(Data.CONTENT_URI)
                    .withValueBackReference(Data.RAW_CONTACT_ID, at)
                    .withValue(Data.MIMETYPE, Phone.CONTENT_ITEM_TYPE)
                    .withValue(Phone.NUMBER, item["phone"])
                    .withValue(Phone.TYPE, Phone.TYPE_MOBILE).build()
            }
            resolver.applyBatch(ContactsContract.AUTHORITY, ops)
            part.forEach { result[it["phone"] as String] = "added" }
        }
        return result
    }

    /**
     * For each number: "removed", or "gone" when no contact has both the exact
     * name and the number that this app wrote. One that the user renamed or
     * wrote is theirs, and stays.
     */
    fun remove(items: List<Map<String, Any?>>): Map<String, String> = items.associate { item ->
        val phone = item["phone"] as String
        val ids = named(item["name"] as String).filter { hasPhone(it, phone) }
        for (id in ids) {
            resolver.delete(RawContacts.CONTENT_URI, "${RawContacts._ID} = ?", arrayOf("$id"))
        }
        phone to if (ids.isEmpty()) "gone" else "removed"
    }

    /** The numbers whose contact is no longer there as this app wrote it. */
    fun gone(items: List<Map<String, Any?>>): List<String> = items.filter { item ->
        named(item["name"] as String).none { hasPhone(it, item["phone"] as String) }
    }.map { it["phone"] as String }

    private fun known(phone: String): Boolean {
        val uri = Uri.withAppendedPath(PhoneLookup.CONTENT_FILTER_URI, Uri.encode(phone))
        return resolver.query(uri, arrayOf(PhoneLookup.NUMBER), null, null, null)
            ?.use { c ->
                // The lookup is loose. A number kept without its country must still end this one.
                generateSequence { if (c.moveToNext()) c.getString(0).orEmpty() else null }.any {
                    if (isInternational(it)) digits(it) == digits(phone)
                    else digits(phone).endsWith(digits(it).trimStart('0'))
                }
            } ?: false
    }

    private fun named(name: String): Set<Long> = resolver.query(
        Data.CONTENT_URI, arrayOf(Data.RAW_CONTACT_ID),
        "${Data.MIMETYPE} = ? AND (${StructuredName.DISPLAY_NAME} = ? OR ${StructuredName.GIVEN_NAME} = ?)",
        arrayOf(StructuredName.CONTENT_ITEM_TYPE, name, name), null
    )?.use { c ->
        generateSequence { if (c.moveToNext()) c.getLong(0) else null }.toSet()
    } ?: emptySet()

    private fun hasPhone(rawId: Long, phone: String): Boolean = resolver.query(
        Data.CONTENT_URI, arrayOf(Phone.NUMBER),
        "${Data.RAW_CONTACT_ID} = ? AND ${Data.MIMETYPE} = ?",
        arrayOf("$rawId", Phone.CONTENT_ITEM_TYPE), null
    )?.use { c ->
        generateSequence { if (c.moveToNext()) c.getString(0).orEmpty() else null }
            .any { digits(it) == digits(phone) }
    } ?: false

    private fun isInternational(s: String) = s.trim().let { it.startsWith("+") || it.startsWith("00") }
    private fun digits(s: String) = s.filter(Char::isDigit).removePrefix("00")
}
