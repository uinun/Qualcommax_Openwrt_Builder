#!/bin/bash
set -e

TARGET_DIR="${GITHUB_WORKSPACE}/${OPENWRT_DIR}/target/linux/qualcommax"
[ ! -d "$TARGET_DIR" ] && TARGET_DIR="target/linux/qualcommax"
TARGET_MAKEFILE="${TARGET_DIR}/Makefile"

# 1. 在 BuildTarget 宏展开之前插入 FEATURES += pwm
if [ -f "$TARGET_MAKEFILE" ]; then
    if ! grep -qE "FEATURES.*pwm" "$TARGET_MAKEFILE"; then
        echo "[INFO] Inserting FEATURES += pwm before BuildTarget in $TARGET_MAKEFILE"
        sed -i '/BuildTarget/i FEATURES += pwm' "$TARGET_MAKEFILE"
    fi
else
    echo "[ERROR] $TARGET_MAKEFILE not found!"
    exit 1
fi

# 2. 清理软件包索引缓存
rm -rf "${GITHUB_WORKSPACE}/${OPENWRT_DIR}/tmp" tmp/

# 3. 扫描并向所有 config-default 和 config-7.* 注入 PWM 及 Fan 配置
CONF_FILES=$(find "$TARGET_DIR" -maxdepth 2 -type f \( -name "config-default" -o -name "config-7.*" \))
if [ -z "$CONF_FILES" ]; then
    echo "[ERROR] No kernel config files found under $TARGET_DIR!"
    exit 1
fi

for TARGET_CONF in $CONF_FILES; do
    echo "[INFO] Injecting PWM and Fan configs into $TARGET_CONF"
    sed -i -E '/CONFIG_(PWM|PWM_SYSFS|PWM_GPIO|HWMON|SENSORS_PWM_FAN|THERMAL_HWMON|LTC2378|PWM_CLK|REGULATOR_PWM)/d' "$TARGET_CONF"
    cat << 'EOF' >> "$TARGET_CONF"
CONFIG_PWM=y
CONFIG_PWM_SYSFS=y
CONFIG_PWM_GPIO=y
CONFIG_HWMON=y
CONFIG_SENSORS_PWM_FAN=y
CONFIG_THERMAL_HWMON=y
# CONFIG_LEDS_QCOM_LPG is not set
# CONFIG_PWM_IPQ is not set
# CONFIG_PWM_CLK is not set
# CONFIG_REGULATOR_PWM is not set
# CONFIG_LTC2378 is not set
EOF
done

# 4. 兜底防护：允许新内核符号自动取默认值
KERNEL_MK="${GITHUB_WORKSPACE}/${OPENWRT_DIR}/include/kernel-defaults.mk"
[ ! -f "$KERNEL_MK" ] && KERNEL_MK="include/kernel-defaults.mk"
if [ -f "$KERNEL_MK" ]; then
    sed -i 's/syncconfig/olddefconfig/g' "$KERNEL_MK" 2>/dev/null || true
fi