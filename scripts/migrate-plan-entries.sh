#!/usr/bin/env bash
# One-off migration for the change that made the day a task is planned for an entry too. Delete this script,
# Sources/LuthorMigratePlanEntries, Sources/LuthorStore/PlanEntryMigration.swift and its tests once every Mac has run it.
#
# For every open task planned for a day that has no unticked entry carrying that day (and no open block there) it
# appends the entry the app now keeps in step with the plan: the first entry with no date is given the day, otherwise a
# dash is made. Nothing is rewritten: events are only appended, as this Mac, through the real reducer and commands.
#
# Usage: scripts/migrate-plan-entries.sh [--check] --device DEVICE_ID FILE_OR_FOLDER
#   FOLDER is the shared log folder (events-<device>.jsonl for each Mac); FILE is the Home Folder log, ~/.luthor/events.jsonl.
#   DEVICE_ID is this Mac's: the name between events- and .jsonl of its own file in the folder.
#   --check lists the tasks that would be given an entry and changes nothing (exit 1 if there are any).
#
# Quit Luthor first. Each log file is copied to FILE.pre-plan-entries before anything is appended (the script refuses to
# overwrite an earlier copy). Running it again writes nothing. To go back, restore the copies.
set -euo pipefail
cd "$(dirname "$0")/.."
exec swift run --quiet -c release migrate-plan-entries "$@"
