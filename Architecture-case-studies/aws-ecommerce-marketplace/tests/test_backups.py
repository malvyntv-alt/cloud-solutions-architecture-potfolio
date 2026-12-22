from datetime import datetime, timezone
from unittest import TestCase

from scripts.verify_backups import assess


class VerificationTests(TestCase):
    def setUp(self):
        self.now = datetime.now(timezone.utc)
        self.point = dict(ResourceArn="db", RecoveryPointArn="copy", IsEncrypted=True,
                          Status="COMPLETED", CreationDate=self.now.isoformat())
        self.job = dict(RecoveryPointArn="copy", Status="COMPLETED",
                        CompletionDate=self.now.isoformat())

    def check(self, remote, jobs):
        return assess(["db"], [self.point], remote, jobs, self.now, True)

    def test_success(self):
        self.assertEqual(self.check([self.point], [self.job]), [])

    def test_missing_copy(self):
        self.assertTrue(self.check([], [self.job]))

    def test_invalid_points(self):
        for change in [dict(Status="FAILED"), dict(IsEncrypted=False),
                       dict(CreationDate="2001-01-01T00:00:00Z"), dict(ResourceArn="other")]:
            self.assertTrue(self.check([{**self.point, **change}], [self.job]))

    def test_unrelated_or_failed_job(self):
        for change in [dict(RecoveryPointArn="other"), dict(ValidationStatus="FAILED")]:
            self.assertTrue(self.check([self.point], [{**self.job, **change}]))
