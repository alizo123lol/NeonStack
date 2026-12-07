.PHONY: generate build clean

generate:
	xcodegen generate

build:
	xcodebuild -project H5Shell.xcodeproj -scheme H5Shell \
		-sdk iphoneos -configuration Debug CODE_SIGNING_ALLOWED=NO build

clean:
	rm -rf H5Shell.xcodeproj build DerivedData
