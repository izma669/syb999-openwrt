include $(TOPDIR)/rules.mk

PKG_NAME:=snapclient
PKG_VERSION:=0.23.0
PKG_RELEASE:=1

include $(INCLUDE_DIR)/package.mk

define Package/snapclient
  SECTION:=sound
  CATEGORY:=Sound
  TITLE:=Snapcast client (prebuilt, bundled musl runtime)
  DEPENDS:=@TARGET_ar71xx +kmod-sound-ap123-ak4430
endef

define Package/snapclient/description
 Snapcast client 0.23.0 for big-endian MIPS.
 Ships its own musl runtime and codec libraries, so it runs on the uClibc 15.05 rootfs.
endef

define Build/Compile
endef

define Package/snapclient/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) ./files/snapclient $(1)/usr/bin/snapclient
	$(INSTALL_DIR) $(1)/usr/lib/snapclient
	$(INSTALL_BIN) ./files/lib/libatomic.so.1 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libasound.so.2 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libogg.so.0 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libvorbisidec.so.1 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libFLAC.so.8 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libopus.so.0 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libsoxr.so.0 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libstdc++.so.6 $(1)/usr/lib/snapclient/
	$(INSTALL_BIN) ./files/lib/libgcc_s.so.1 $(1)/usr/lib/snapclient/
	ln -sf /lib/ld-musl-mips-sf.so.1 $(1)/usr/lib/snapclient/libc.so
	$(INSTALL_DIR) $(1)/lib
	$(INSTALL_BIN) ./files/ld-musl-mips-sf.so.1 $(1)/lib/ld-musl-mips-sf.so.1
	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/snapclient.init $(1)/etc/init.d/snapclient
	$(INSTALL_BIN) ./files/soundcard-cap.sh $(1)/usr/bin/soundcard-cap.sh
	$(INSTALL_BIN) ./files/snapclient-log.sh $(1)/usr/bin/snapclient-log.sh
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./files/snapclient.config $(1)/etc/config/snapclient
endef

$(eval $(call BuildPackage,snapclient))
