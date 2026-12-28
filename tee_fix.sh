set -x
if [ -d /tmp/tee ]; then
  mount -o rw /vendor || mount -t ext4 -o rw /dev/block/by-name/vendor /vendor || exit 0
  rm -rf /vendor/tee && cp -a /tmp/tee /vendor/tee
  chcon -hR u:object_r:vendor_file:s0 /vendor/tee
  umount /vendor
  rm -rf /tmp/tee
else
  mount -o ro /vendor || mount -t ext4 -o ro /dev/block/by-name/vendor /vendor
  grep -rqaF "$(getprop ro.boot.bootloader)" /vendor/tee && cp -a /vendor/tee /tmp/tee
  umount /vendor
fi
