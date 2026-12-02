_: {
  # RDNA3 ignores the hwmon pwm1 interface; its fans are only settable through
  # the overdrive fan curve. This is the kernel's default mask plus the
  # overdrive bit (0x4000).
  hardware.amdgpu.overdrive = {
    enable = true;
    ppfeaturemask = "0xfff7ffff";
  };

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="drm", ENV{DEVTYPE}=="drm_minor", KERNEL=="card*", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x744c", TAG+="systemd", ENV{SYSTEMD_WANTS}+="gpu-fans-max@%k.service"
  '';

  systemd.services."gpu-fans-max@" = {
    description = "Run the fans of GPU %i at full speed";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    scriptArgs = "%i";
    script = ''
      fan=/sys/class/drm/$1/device/gpu_od/fan_ctrl
      curve=$(cat "$fan/fan_curve")
      read -r tmin tmax < <(sed -nE 's/^FAN_CURVE\(hotspot temp\): ([0-9]+)C ([0-9]+)C$/\1 \2/p' <<<"$curve")
      pmax=$(sed -nE 's/^FAN_CURVE\(fan speed\): [0-9]+% ([0-9]+)%$/\1/p' <<<"$curve")
      points=$(grep -cE '^[0-9]+: ' <<<"$curve")
      [ -n "$pmax" ] && [ "$points" -gt 1 ]

      for ((i = 0; i < points; i++)); do
        echo "$i $((tmin + i * (tmax - tmin) / (points - 1))) $pmax" >"$fan/fan_curve"
      done
      echo c >"$fan/fan_curve"

      if [ -e "$fan/fan_zero_rpm_enable" ]; then
        echo 0 >"$fan/fan_zero_rpm_enable"
        echo c >"$fan/fan_zero_rpm_enable"
      fi
    '';
  };
}
