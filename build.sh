#!/bin/bash
set -e

# 1. Install Flutter SDK if it doesn't exist
FLUTTER_SDK_PATH="$HOME/flutter"
if [ ! -d "$FLUTTER_SDK_PATH" ]; then
  echo "Downloading Flutter SDK..."
  git clone --branch stable https://github.com/flutter/flutter.git $FLUTTER_SDK_PATH
fi

# 2. Add Flutter to PATH
export PATH="$FLUTTER_SDK_PATH/bin:$PATH"

# 3. Verify and enable web support
flutter --version
flutter config --enable-web

# 4. Get dependencies and build
flutter pub get
flutter build web --release