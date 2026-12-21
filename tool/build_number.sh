#!/usr/bin/env bash
# Prints the build number: 10-minute steps since 2026-10-12 00:00 UTC.
# Android builds compute the same value in app/android/app/build.gradle.kts
# when no --build-number is given; pass this one to keep artifact names and
# the app in agreement (CI does).
echo $(( ($(date -u +%s) / 60 - 29862720) / 10 ))
