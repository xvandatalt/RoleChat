TARGET := iphone:clang:latest:14.0
ARCHS = arm64
FINALPACKAGE = 1

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = RoleChat

RoleChat_FILES = \
	src/main.m \
	src/AppDelegate.m \
	src/Models/RPModels.m \
	src/Core/RPKeychainHelper.m \
	src/Core/RPStorageManager.m \
	src/Core/RPAppLockManager.m \
	src/Core/RPGenerationManager.m \
	src/Network/RPAPIClient.m \
	src/UI/RPLockScreenViewController.m \
	src/UI/RPErrorDetailViewController.m \
	src/UI/RPMarkdownFormatter.m \
	src/UI/RPMessageEditorViewController.m \
	src/UI/RPMessageCell.m \
	src/UI/RPChatSettingsViewController.m \
	src/UI/RPChatViewController.m \
	src/UI/RPProviderEditorViewController.m \
	src/UI/RPProvidersViewController.m \
	src/UI/RPSettingsViewController.m \
	src/UI/RPChatListViewController.m

RoleChat_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore LocalAuthentication Security Network PhotosUI UniformTypeIdentifiers AVFoundation UserNotifications
RoleChat_CFLAGS = -O2
RoleChat_OBJCFLAGS = -fobjc-arc -Wall -Wextra -Wno-unused-parameter
RoleChat_CODESIGN_FLAGS = -Sentitlements.plist
RoleChat_INSTALL_PATH = /Applications

include $(THEOS_MAKE_PATH)/application.mk

tipa: stage
	@rm -rf build
	@mkdir -p build/Payload
	@cp -R "$(THEOS_STAGING_DIR)/Applications/$(APPLICATION_NAME).app" build/Payload/
	@cd build && zip -qr "RoleChat.ipa" Payload
	@cp "build/RoleChat.ipa" "build/RoleChat.tipa"
	@echo "Built build/RoleChat.ipa and build/RoleChat.tipa"
