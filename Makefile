ARCHS = arm64
TARGET := iphone:clang:latest:14.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BrhoAnalyticsTweak

BrhoAnalyticsTweak_FILES = Tweak.xm BrhoBannerView.m BrhoAnalyticsTracker.m
BrhoAnalyticsTweak_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-unused-variable
BrhoAnalyticsTweak_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
