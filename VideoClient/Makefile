.PHONY: generate build clean

generate:
	xcodegen generate

build:
	xcodebuild -project VideoClient.xcodeproj -scheme VideoClient \
		-sdk iphoneos -configuration Debug CODE_SIGNING_ALLOWED=NO build

clean:
	rm -rf VideoClient.xcodeproj build DerivedData
