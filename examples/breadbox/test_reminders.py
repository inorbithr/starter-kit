"""python3 -m unittest discover examples/breadbox"""

import sqlite3
import unittest

from reminders import send_reminders


class Crash(Exception):
    pass


class RemindersTest(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.mails = []

    def test_second_run_sends_nothing(self):
        send_reminders(self.db, ["1204", "1205"], self.mails.append)
        send_reminders(self.db, ["1204", "1205"], self.mails.append)
        self.assertEqual(self.mails, ["1204", "1205"])

    def test_crash_between_the_two_steps(self):
        """The four states that TLC printed for Reminder.sendfirst: begin, crash, begin again."""

        def send_and_stop(order):
            self.mails.append(order)
            raise Crash

        with self.assertRaises(Crash):
            send_reminders(self.db, ["1204"], send_and_stop)
        send_reminders(self.db, ["1204"], self.mails.append)
        self.assertEqual(self.mails, ["1204"])


if __name__ == "__main__":
    unittest.main()
