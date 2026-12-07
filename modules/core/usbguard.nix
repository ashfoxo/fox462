{
  # Block new USB devices until approved (stops rogue keyboards, storage and
  # other USB attacks on a powered-on machine).
  #
  # Devices already plugged in when the daemon starts are kept, so a boot never
  # locks out the keyboard or a USB root disk. Allow a new one for
  # this session with `sudo usbguard list-devices` then
  # `sudo usbguard allow-device <id>`. To keep it across reboots, add its line
  # from `usbguard generate-policy` below, minus via-port and parent-hash so
  # it works in any port.
  #
  # hash is a fingerprint of the device's descriptors, not a secret: a
  # programmable device can copy it, and devices without a serial match every
  # unit of the same model. What it does pin is the interface list, so a fake
  # "YubiKey" or "T7" can't also be a keyboard.
  services.usbguard = {
    enable = true;
    implicitPolicyTarget = "block";
    presentDevicePolicy = "keep";
    presentControllerPolicy = "keep";
    rules = ''
      # Built in
      allow id 1d6b:0002 serial "0000:00:14.0" name "xHCI Host Controller" hash "jEP/6WzviqdJ5VSeTUY8PatCNBKeaREvo2OqdplND/o=" with-interface 09:00:00
      allow id 1d6b:0003 serial "0000:00:14.0" name "xHCI Host Controller" hash "E8Zs26CP5+JQoiPVmDSuTb4j11VatW+WHlWxiX8+qJc=" with-interface 09:00:00
      allow id 0c45:6a09 serial "" name "Integrated_Webcam_HD" hash "VX1bQxS9SF2Lv0EfFrCnBzQGfjfYagybcRg1v4AP29U=" with-interface { 0e:01:00 0e:02:00 0e:02:00 0e:02:00 0e:02:00 0e:02:00 0e:02:00 0e:02:00 }
      allow id 8087:0026 serial "" name "" hash "Z5csNGxiUukPPZwSHPyUqpVCNagsfOSSNL2CfXhw4IY=" with-interface { e0:01:01 e0:01:01 e0:01:01 e0:01:01 e0:01:01 e0:01:01 e0:01:01 e0:01:01 }

      # Security Key C NFC, firmware 5.7.1 (both keys; FIDO only, no serial
      # over USB, so any key of this model and firmware matches)
      allow id 1050:0402 serial "" name "YubiKey FIDO" hash "UMsy7mj8IUBMmPL/oDO7vLJgKcUQiHlyZnqiOZPbKlA=" with-interface 03:00:00

      # Input
      allow id 1ea7:0064 serial "" name "2.4G Mouse" hash "nCMm/ymO0jVjDVqJjR6/qW7O6K8P8T8DftAjC0+we0s=" with-interface 03:01:02
      allow id 413c:2105 serial "" name "Dell USB Keyboard" hash "wqROqDHTqC75UkiKSyBDwVpJWESb5wGrSNY6N0VRTSs=" with-interface 03:01:01

      # Cameras
      # Canon EOS R8 in UVC webcam mode (video + its mic input). The serial pins this body.
      allow id 04a9:3113 serial "A00000000000000000000001C4027B00" name "Canon Digital Camera" hash "lf++8ztLfeaF7166XGxi++3FZyivcSTyfQawgfzOA2I=" with-interface { 0e:01:00 0e:02:00 01:01:00 01:02:00 01:02:00 }

      # Storage
      # No hash: it differs between USB 2 and USB 3 ports. The serial pins it.
      allow id 04e8:61fb serial "S6NRNS0XA18467X" name "PSSD T7 Shield" with-interface { 08:06:50 08:06:62 }

      # Radio: Xiegu X6100. Its internal hub (no serial; hash pins it) fans
      # out to the two serial ports and the sound card below.
      allow id 05e3:0608 serial "" name "USB2.0 Hub" hash "Xx4NMpaW1qI7RdzCbvAFz0fkV85X3YiKSWc2anf6A7w=" with-interface 09:00:00
      # The two serial ports; SERIAL-B at 19200 baud is the CAT control one.
      # The serial number pins this radio.
      allow id 1a86:55d2 serial "535C005986" name "USB Dual_Serial" hash "ePYOl8B5qtaQv4l6CdLBLLfPyiXCUcKdVrSGHwh4290=" with-interface { 02:02:01 0a:00:00 02:02:01 0a:00:00 }
      # The sound card for the digital modes. No serial; the hash and the
      # audio/HID interface list pin it.
      allow id 0d8c:0012 serial "" name "USB Audio Device" hash "Wi/fR1vJuq3PcLkMY4ICEDtjUIJ4SjoO3LkFP3DrTlU=" with-interface { 01:01:00 01:02:00 01:02:00 01:02:00 01:02:00 03:00:00 }
    '';
  };
}
