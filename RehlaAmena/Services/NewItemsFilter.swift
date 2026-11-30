// يرجّع العناصر الأحدث من آخر وقت شفناه فقط — تستخدمه خدمة الأحداث وخدمة الغياب (بدل ما نكرر نفس المنطق)
struct NewItemsFilter {
    private let cursorStore: EventCursorStoring        // يحفظ آخر timestamp

    init(cursorStore: EventCursorStoring) {
        self.cursorStore = cursorStore
    }

    // items لازم تكون مرتبة من الأقدم للأحدث
    func newItems<Item>(from items: [Item], timestamp: (Item) -> Double) -> [Item] {
        guard let lastSeen = cursorStore.lastSeenTimestamp else {
            markAsSeen(items, timestamp: timestamp)    // أول تشغيل: القديم ما يطلع كتنبيهات
            return []
        }
        let newItems = items.filter { timestamp($0) > lastSeen }   // الأحدث من آخر عنصر شفناه
        markAsSeen(newItems, timestamp: timestamp)     // نحدّث المؤشر
        return newItems
    }

    // نحفظ أحدث timestamp (ولو القائمة فاضية في أول تشغيل نبدأ من الصفر)
    private func markAsSeen<Item>(_ items: [Item], timestamp: (Item) -> Double) {
        if let newest = items.last.map(timestamp) {
            cursorStore.lastSeenTimestamp = newest
        } else if cursorStore.lastSeenTimestamp == nil {
            cursorStore.lastSeenTimestamp = 0          // ما فيه شي أصلًا: أي عنصر جاي يعتبر جديد
        }
    }
}
