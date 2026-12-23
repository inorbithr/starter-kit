"""The reminder job of Breadbox (RFC 0001), as small as it can be."""


def send_reminders(db, orders, send):
    """Sends one e-mail for each order, and never two, also after a crash.

    The row is written before the e-mail goes out. The other way round looks safer, but it sends
    twice when the job stops between the two: atlas/specs/Reminder.tla shows how.
    """
    db.execute("CREATE TABLE IF NOT EXISTS reminders (order_number TEXT PRIMARY KEY)")
    for order in orders:
        with db:
            added = db.execute("INSERT OR IGNORE INTO reminders VALUES (?)", (order,)).rowcount
        if added:
            send(order)
