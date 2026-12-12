#!/bin/zsh
# Builds tonproxy as a static c-archive for iPhone, the arm64 simulator and Mac Catalyst (same flags as tonutils-proxy's Makefile).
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
# Mac Catalyst (Xcode's PLATFORM_NAME is macosx): GOOS=darwin + tag ios + macabi target, as gomobile does (runtime/cgo needs the ios tag for its arm64 Mach exception port); arm64 + x86_64 fat.
# asyncpreemptoff: on the Mac, Go's preemption signal (SIGURG) reached a thread without a signal stack and aborted the app ("non-Go code disabled sigaltstack").
root=$(xcrun --sdk macosx --show-sdk-path)
mkdir -p ../lib/macosx
for arch in arm64 x86_64; do
  goarch=$arch; [[ $arch == x86_64 ]] && goarch=amd64
  flags="-isysroot $root -target $arch-apple-ios17.0-macabi"
  GOOS=darwin GOARCH=$goarch CGO_ENABLED=1 CC="$(xcrun --sdk macosx --find clang)" \
  CGO_CFLAGS="$flags" CGO_LDFLAGS="$flags" \
  nice -n 10 go build -tags ios -buildmode=c-archive -trimpath -ldflags="-w -s -X=runtime.godebugDefault=asyncpreemptoff=1" -o ../lib/macosx/libvbproxy-$arch.a .
done
lipo -create ../lib/macosx/libvbproxy-arm64.a ../lib/macosx/libvbproxy-x86_64.a -output ../lib/macosx/libvbproxy.a
mv ../lib/macosx/libvbproxy-arm64.h ../lib/macosx/libvbproxy.h
rm ../lib/macosx/libvbproxy-*.a ../lib/macosx/libvbproxy-*.h
# Self-check: the Mac slice must carry the asyncpreemptoff default, or the app aborts at launch.
grep -aq 'asyncpreemptoff=1' ../lib/macosx/libvbproxy.a || { echo "lib/macosx missing asyncpreemptoff=1" >&2; exit 1; }
