#!/usr/bin/env bash
# Creates the Android/iOS folders for the Flutter app and installs packages.
set -euo pipefail
cd "$(dirname "$0")"
flutter create --org com.unlimitedsolutions --project-name unlimited_hr --platforms android,ios .
flutter pub get
echo "Done. Add the permissions listed in mobile/README.md, then run: flutter run"
