#!/bin/zsh
# Builds tonproxy as a static c-archive for iPhone and the arm64 simulator (same flags as tonutils-proxy's Makefile).
set -e
export PATH=~/sdk/go/bin:$PATH
cd ${0:A:h}/tonproxy
for sdk in iphoneos iphonesimulator; do
  min=-mios-version-min=17.0; [[ $sdk == iphonesimulator ]] && min=-mios-simulator-version-min=17.0
  root=$(xcrun --sdk $sdk --show-sdk-path)
  mkdir -p ../lib/$sdk
  GOOS=ios GOARCH=arm64 CGO_ENABLED=1 CC="$(xcrun --sdk $sdk --find clang)" \
  CGO_CFLAGS="-isysroot $root -arch arm64 $min" CGO_LDFLAGS="-isysroot $root -arch arm64 $min" \
  nice -n 10 go build -buildmode=c-archive -trimpath -ldflags="-w -s" -o ../lib/$sdk/libvbproxy.a .
done
