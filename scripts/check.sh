#!/usr/bin/env bash
set -e

flutter pub get
dart format lib test
flutter analyze
flutter test
