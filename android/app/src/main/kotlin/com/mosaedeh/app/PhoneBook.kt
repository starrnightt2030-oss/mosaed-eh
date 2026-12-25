package com.mosaedeh.app

import android.content.ContentProviderOperation
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.net.Uri
import android.os.Build
import android.provider.ContactsContract
import android.provider.ContactsContract.CommonDataKinds.GroupMembership
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.ContactsContract.CommonDataKinds.StructuredName
import android.provider.ContactsContract.Contacts
import android.provider.ContactsContract.Data
import android.provider.ContactsContract.Groups
import android.provider.ContactsContract.PhoneLookup
import android.provider.ContactsContract.RawContacts

/**
 * Adds and removes the contacts that this app created, and only those.
 *
 * A contact belongs to an account, or to the phone itself, and contacts apps
 * often show one of these at a time. So new ones go where the user's own
 * contacts already are, and a save counts only once Android lists it.
 */
class PhoneBook(private val context: Context) {
    private val resolver: ContentResolver = context.contentResolver

    /** Where contacts are kept. An empty type is the phone itself. */
    data class Place(val type: String, val name: String)

    private val phone = Place("", "")

    /** What makers of phones call the phone itself. */
    private val phoneTypes = setOf(
        "", "vnd.sec.contact.phone", "com.android.contacts.default",
        "com.android.huawei.phone", "com.hihonor.contacts.phone",
        "com.oppo.contacts.device", "com.coloros.contacts.device",
        "com.oplus.contacts.device", "Local Phone Account",
    )
    private val accountTypes = setOf("com.google", "com.osp.app.signin")

    /**
     * The places to choose from, best first, and which of [items] are in
     * another place than [chosen], or than the best one when that is null.
     */
    fun places(items: List<Map<String, Any?>>, chosen: Place?): Map<String, Any?> {
        val ours = find(items)
        val found = ranked(ours.values.flatten().toSet())
        val target = chosen?.takeIf { it in found.keys } ?: found.keys.first()
        val at = placesOf(ours.values.flatten())
        return mapOf(
            "places" to found.map { (p, n) -> mapOf("type" to p.type, "name" to p.name, "count" to n) },
            "elsewhere" to ours.filterValues { ids -> ids.isNotEmpty() && ids.none { at[it] == target } }
                .keys.toList(),
        )
    }

    /**
     * Saves to [chosen], or to the best place. Tries the other places when
     * Android does not then list the contact. With [move], earlier copies that
     * this app wrote are replaced.
     */
    fun save(items: List<Map<String, Any?>>, chosen: Place?, move: Boolean): Map<String, Any?> {
        val status = HashMap<String, String>()
        val old = if (move) find(items) else emptyMap()
        val ranked = ranked(old.values.flatten().toSet()).keys.toList()
        val order = (listOfNotNull(chosen?.takeIf { it in ranked }) + ranked).distinct()
        var left = items.filter {
            val number = it["phone"] as String
            val own = !move && known(number)
            if (own) status[number] = "own"
            !own
        }
        var used = order.first()
        var problem: String? = null
        for (place in order) {
            if (left.isEmpty()) break
            val ids = try {
                insert(left, place)
            } catch (e: Exception) {
                problem = e.message
                continue
            }
            val shown = listed(ids.values)
            val (good, hidden) = left.partition { ids[it["phone"] as String] in shown }
            hidden.mapNotNull { ids[it["phone"] as String] }.forEach(::delete)
            if (good.isNotEmpty()) used = place
            for (item in good) {
                val number = item["phone"] as String
                status[number] = "added"
                old[number]?.forEach(::delete)
            }
            left = hidden
        }
        left.forEach { status[it["phone"] as String] = "failed" }
        return mapOf(
            "status" to status, "type" to used.type, "name" to used.name, "problem" to problem,
        )
    }

    /** One that the user renamed or wrote is theirs, and stays. */
    fun remove(items: List<Map<String, Any?>>) = find(items).values.flatten().forEach(::delete)

    /** The numbers whose contact is no longer there as this app wrote it. */
    fun gone(items: List<Map<String, Any?>>): List<String> =
        find(items).filterValues { it.isEmpty() }.keys.toList()

    /** The contact's own page, to show in the phone's contacts app. */
    fun page(number: String): Uri? = lookup(number) { c ->
        Contacts.getLookupUri(c.getLong(2), c.getString(3))
    }

    // Places

    private fun ranked(ours: Set<Long>): Map<Place, Int> {
        val found = HashMap<Place, Int>()
        read(
            RawContacts.CONTENT_URI,
            arrayOf(RawContacts._ID, RawContacts.ACCOUNT_TYPE, RawContacts.ACCOUNT_NAME),
            "${RawContacts.DELETED} = 0",
        ) { c ->
            val place = place(c.getString(1), c.getString(2))
            if (place != null) found.merge(place, if (c.getLong(0) in ours) 0 else 1, Int::plus)
        }
        // An account with no contacts yet still has its groups.
        read(Groups.CONTENT_URI, arrayOf(Groups._ID, Groups.ACCOUNT_TYPE, Groups.ACCOUNT_NAME)) { c ->
            place(c.getString(1), c.getString(2))?.let { found.putIfAbsent(it, 0) }
        }
        found.putIfAbsent(phone, 0)
        val default = systemDefault()
        if (default != null) found.putIfAbsent(default, 0)
        return found.entries.sortedWith(
            compareByDescending<Map.Entry<Place, Int>> { it.key == default }
                .thenByDescending { it.value }
                .thenByDescending { it.key.type == "com.google" }
        ).associate { it.key to it.value }
    }

    private fun place(type: String?, name: String?): Place? = when {
        type.isNullOrEmpty() || type in phoneTypes || type == localType() -> phone
        type in accountTypes && !name.isNullOrEmpty() -> Place(type, name)
        // SIM cards, and copies that chat apps keep.
        else -> null
    }

    private fun localType(): String? =
        if (Build.VERSION.SDK_INT >= 30) RawContacts.getLocalAccountType(context) else null

    /** From Android 16 the user sets one place for new contacts. */
    private fun systemDefault(): Place? {
        if (Build.VERSION.SDK_INT < 36) return null
        return runCatching {
            val d = RawContacts.DefaultAccount.getDefaultAccountForNewContacts(resolver)
            when (d.state) {
                RawContacts.DefaultAccount.DefaultAccountAndState.DEFAULT_ACCOUNT_STATE_CLOUD ->
                    d.account?.let { Place(it.type, it.name) }
                RawContacts.DefaultAccount.DefaultAccountAndState.DEFAULT_ACCOUNT_STATE_LOCAL -> phone
                else -> null
            }
        }.getOrNull()
    }

    private fun placesOf(ids: Collection<Long>): Map<Long, Place?> {
        val at = HashMap<Long, Place?>()
        for (part in ids.chunked(400)) read(
            RawContacts.CONTENT_URI,
            arrayOf(RawContacts._ID, RawContacts.ACCOUNT_TYPE, RawContacts.ACCOUNT_NAME),
            "${RawContacts._ID} IN (${part.joinToString()})",
        ) { c -> at[c.getLong(0)] = place(c.getString(1), c.getString(2)) }
        return at
    }

    // Contacts

    private fun insert(items: List<Map<String, Any?>>, place: Place): Map<String, Long> {
        val made = HashMap<String, Long>()
        val group = defaultGroup(place)
        try {
            for (part in items.chunked(60)) {
                val ops = ArrayList<ContentProviderOperation>()
                val starts = ArrayList<Int>()
                for (item in part) {
                    val at = ops.size
                    starts += at
                    ops += ContentProviderOperation.newInsert(RawContacts.CONTENT_URI)
                        .withValue(RawContacts.ACCOUNT_TYPE, place.type.ifEmpty { null })
                        .withValue(RawContacts.ACCOUNT_NAME, place.name.ifEmpty { null })
                        .withYieldAllowed(true).build()
                    fun data(kind: String) = ContentProviderOperation.newInsert(Data.CONTENT_URI)
                        .withValueBackReference(Data.RAW_CONTACT_ID, at)
                        .withValue(Data.MIMETYPE, kind)
                    ops += data(StructuredName.CONTENT_ITEM_TYPE)
                        .withValue(StructuredName.DISPLAY_NAME, item["name"])
                        .withValue(StructuredName.GIVEN_NAME, item["name"]).build()
                    ops += data(Phone.CONTENT_ITEM_TYPE)
                        .withValue(Phone.NUMBER, item["phone"])
                        .withValue(Phone.TYPE, Phone.TYPE_MOBILE).build()
                    // Outside every group, an account's contact can stay hidden.
                    if (group != null) ops += data(GroupMembership.CONTENT_ITEM_TYPE)
                        .withValue(GroupMembership.GROUP_ROW_ID, group).build()
                }
                val done = resolver.applyBatch(ContactsContract.AUTHORITY, ops)
                part.forEachIndexed { i, item ->
                    done.getOrNull(starts[i])?.uri?.let {
                        made[item["phone"] as String] = ContentUris.parseId(it)
                    }
                }
            }
        } catch (e: Exception) {
            made.values.forEach(::delete)
            throw e
        }
        return made
    }

    private fun defaultGroup(place: Place): Long? {
        if (place == phone) return null
        var id: Long? = null
        read(
            Groups.CONTENT_URI, arrayOf(Groups._ID),
            "${Groups.ACCOUNT_TYPE} = ? AND ${Groups.ACCOUNT_NAME} = ? AND ${Groups.AUTO_ADD} = 1 AND ${Groups.DELETED} = 0",
            arrayOf(place.type, place.name),
        ) { c -> if (id == null) id = c.getLong(0) }
        return id
    }

    /** Those of [ids] that Android lists among the user's visible contacts. */
    private fun listed(ids: Collection<Long>): Set<Long> {
        val shown = HashSet<Long>()
        for (part in ids.chunked(400)) read(
            Phone.CONTENT_URI, arrayOf(Phone.RAW_CONTACT_ID),
            "${Phone.RAW_CONTACT_ID} IN (${part.joinToString()}) AND ${Contacts.IN_VISIBLE_GROUP} = 1",
        ) { c -> shown += c.getLong(0) }
        return shown
    }

    private fun delete(id: Long) {
        resolver.delete(RawContacts.CONTENT_URI, "${RawContacts._ID} = ?", arrayOf("$id"))
    }

    /** For each number, the contacts with both the exact name and number that this app wrote. */
    private fun find(items: List<Map<String, Any?>>): Map<String, List<Long>> {
        val names = items.mapTo(HashSet()) { it["name"] as String }
        val named = HashMap<Long, MutableSet<String>>()
        if (names.isNotEmpty()) read(
            Data.CONTENT_URI,
            arrayOf(Data.RAW_CONTACT_ID, StructuredName.DISPLAY_NAME, StructuredName.GIVEN_NAME),
            "${Data.MIMETYPE} = ?", arrayOf(StructuredName.CONTENT_ITEM_TYPE),
        ) { c ->
            for (i in 1..2) c.getString(i)?.takeIf { it in names }
                ?.let { named.getOrPut(c.getLong(0)) { HashSet() } += it }
        }
        val ids = HashMap<Pair<String, String>, MutableSet<Long>>()
        for (part in named.keys.chunked(400)) read(
            Phone.CONTENT_URI, arrayOf(Phone.RAW_CONTACT_ID, Phone.NUMBER),
            "${Phone.RAW_CONTACT_ID} IN (${part.joinToString()})",
        ) { c ->
            for (name in named.getValue(c.getLong(0))) {
                ids.getOrPut(name to digits(c.getString(1).orEmpty())) { HashSet() } += c.getLong(0)
            }
        }
        return items.associate {
            val number = it["phone"] as String
            number to ids[(it["name"] as String) to digits(number)].orEmpty().toList()
        }
    }

    private fun known(number: String) = lookup(number) { true } ?: false

    /** The first visible contact with this number. */
    private fun <T : Any> lookup(number: String, use: (android.database.Cursor) -> T?): T? {
        var found: T? = null
        read(
            Uri.withAppendedPath(PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number)),
            arrayOf(PhoneLookup.NUMBER, PhoneLookup.IN_VISIBLE_GROUP, PhoneLookup._ID, PhoneLookup.LOOKUP_KEY),
        ) { c ->
            val n = c.getString(0).orEmpty()
            // The lookup is loose. A number kept without its country must still end this one.
            val same = if (isInternational(n)) digits(n) == digits(number)
            else digits(n).trimStart('0').let { it.isNotEmpty() && digits(number).endsWith(it) }
            if (found == null && same && c.getInt(1) == 1) found = use(c)
        }
        return found
    }

    private fun read(
        uri: Uri, columns: Array<String>, where: String? = null, args: Array<String>? = null,
        row: (android.database.Cursor) -> Unit,
    ) {
        resolver.query(uri, columns, where, args, null)?.use { while (it.moveToNext()) row(it) }
    }

    private fun isInternational(s: String) = s.trim().let { it.startsWith("+") || it.startsWith("00") }
    private fun digits(s: String) = s.filter(Char::isDigit).removePrefix("00")
}
