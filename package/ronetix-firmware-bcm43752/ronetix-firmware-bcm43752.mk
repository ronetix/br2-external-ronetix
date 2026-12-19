################################################################################
#
# ronetix-firmware-bcm43752
#
################################################################################

RONETIX_FIRMWARE_BCM43752_VERSION = cfd8430c06a752473e67d80cd000d68c6e585487
RONETIX_FIRMWARE_BCM43752_SITE = $(call github,ronetix,linux-firmware,$(RONETIX_FIRMWARE_BCM43752_VERSION))
RONETIX_FIRMWARE_BCM43752_LICENSE = PROPRIETARY
RONETIX_FIRMWARE_BCM43752_REDISTRIBUTE = NO

RONETIX_FIRMWARE_BCM43752_DIR_TARGET = $(TARGET_DIR)/lib/firmware/brcm

# brcmfmac first tries the name with the root compatible of the device tree
define RONETIX_FIRMWARE_BCM43752_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0644 $(@D)/brcm/fw_bcm43752a2_ag.bin \
		$(RONETIX_FIRMWARE_BCM43752_DIR_TARGET)/brcmfmac43752-sdio.bin
	$(INSTALL) -D -m 0644 $(@D)/brcm/nvram_ap6275sdsr.txt \
		$(RONETIX_FIRMWARE_BCM43752_DIR_TARGET)/brcmfmac43752-sdio.txt
	$(INSTALL) -D -m 0644 $(@D)/brcm/clm_bcm43752a2_ag.blob \
		$(RONETIX_FIRMWARE_BCM43752_DIR_TARGET)/brcmfmac43752-sdio.clm_blob
	$(INSTALL) -D -m 0644 $(@D)/brcm/BCM4362A2_001.003.006.1012.1017.hcd \
		$(RONETIX_FIRMWARE_BCM43752_DIR_TARGET)/BCM4362A2.hcd
	$(foreach ext,bin txt clm_blob,\
		ln -sf brcmfmac43752-sdio.$(ext) \
			"$(RONETIX_FIRMWARE_BCM43752_DIR_TARGET)/brcmfmac43752-sdio.fsl,imx93-smarc.$(ext)"
	)
endef

$(eval $(generic-package))
