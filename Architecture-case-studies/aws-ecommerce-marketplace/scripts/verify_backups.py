"""Read Terraform outputs and AWS Backup metadata. Never start a restore."""
import argparse
import json
import subprocess
from datetime import datetime, timedelta, timezone


def read(*args):
    return json.loads(subprocess.check_output(args, text=True))


def recent(timestamp, now, hours):
    if not timestamp:
        return False
    when = datetime.fromisoformat(timestamp.replace("Z", "+00:00"))
    return timedelta(0) <= now - when <= timedelta(hours=hours)


def assess(resources, local, remote, jobs, now, require_restore):
    failures = []
    for arn in resources:
        for label, points in (("local", local), ("remote", remote)):
            matching = [p for p in points if p.get("ResourceArn") == arn
                        and p.get("Status") == "COMPLETED" and p.get("IsEncrypted") is True]
            if not any(recent(p.get("CreationDate"), now, 48) for p in matching):
                failures.append(f"{arn} lacks a completed encrypted {label} point within 48 hours")
        if require_restore:
            copies = {p["RecoveryPointArn"] for p in matching}
            if not any(j.get("RecoveryPointArn") in copies and j.get("Status") == "COMPLETED"
                       and j.get("ValidationStatus") in (None, "SUCCESSFUL")
                       and recent(j.get("CompletionDate"), now, 24 * 28) for j in jobs):
                failures.append(f"{arn} lacks a successful remote restore job within 28 days")
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", choices=["dev", "prod", "dr"])
    parser.add_argument("--require-restore", action="store_true")
    args = parser.parse_args()
    config = read("terraform", f"-chdir=infrastructure/environments/{args.stage}",
                  "output", "-json", "marketplace")["backup"]
    if not config:
        raise SystemExit("Backup verification is unavailable for lightweight deployments.")
    resources = config["resources"]
    source = resources[0].split(":")[3]
    destination = config["remote_region"]
    if source == destination or len(set(resources)) != 2:
        raise SystemExit("Expected two distinct resources and separate regions.")

    def backup(region, operation, *options):
        return read("aws", "backup", operation, "--region", region, "--output", "json",
                    "--no-cli-pager", *options)

    def points(region, vault):
        return backup(region, "list-recovery-points-by-backup-vault",
                      "--backup-vault-name", vault)["RecoveryPoints"]

    jobs = backup(destination, "list-restore-jobs")["RestoreJobs"] if args.require_restore else []
    errors = assess(resources, points(source, config["local_vault"]),
                    points(destination, config["remote_vault"]), jobs,
                    datetime.now(timezone.utc), args.require_restore)
    if errors:
        raise SystemExit(chr(10).join(errors))
    print("Backup metadata checks passed. Verify restored data separately.")


if __name__ == "__main__":
    main()
