#!/bin/sh
# Печатает самый горячий чип: "<°C> <CPU|GPU>"
{
    for h in /sys/class/hwmon/hwmon*; do
        case "$(cat "$h/name")" in
            coretemp|k10temp|zenpower|cpu_thermal) kind=CPU ;;
            amdgpu) kind=GPU ;;
            *) continue ;;
        esac
        t=$(cat "$h/temp1_input") && echo "$((t / 1000)) $kind"
    done
    # NVIDIA опрашиваем, только если карта не спит, чтобы не будить её
    if command -v nvidia-smi >/dev/null && grep -qs '^active' /sys/bus/pci/drivers/nvidia/*/power/runtime_status; then
        nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits | sed 's/$/ GPU/'
    fi
} 2>/dev/null | sort -rn | head -n1
