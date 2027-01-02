#!/usr/bin/env bash
# resource-details.sh — one sample for the CPU and memory tooltips (BAR-6,
# D-358), read by ResourceTooltip.qml only while that tooltip is open.
#
# Output, tab separated; a value that this machine does not have is left out:
#   temp  <millidegrees C>      CPU package
#   fan   <rpm>                 fastest fan
#   freq  <average kHz>  <highest possible kHz>
#   swap  <total kB>  <free kB>
#   cpu   <ticks of all CPUs since startup, idle included>
#   proc  <pid>  <ticks>  <own memory in kB>  <process name>  <program path>
# Own memory is resident minus shared pages (no files, no shared memory), so
# the sum over the processes of an app counts nothing twice. The path is empty
# for processes of other users. Stored non-executable and run via bash (D-13).

set -uo pipefail

for hwmon in /sys/class/hwmon/hwmon*; do
    read -r name 2>/dev/null <"${hwmon}/name" || continue
    case "${name}" in
        coretemp | k10temp | zenpower)
            read -r temp 2>/dev/null <"${hwmon}/temp1_input" &&
                printf 'temp\t%s\n' "${temp}"
            ;;
    esac
done

fastest=-1
for input in /sys/class/hwmon/hwmon*/fan*_input; do
    read -r rpm 2>/dev/null <"${input}" || continue
    ((rpm > fastest)) && fastest="${rpm}"
done
((fastest >= 0)) && printf 'fan\t%s\n' "${fastest}"

sum=0
count=0
highest=0
for cpufreq in /sys/devices/system/cpu/cpu[0-9]*/cpufreq; do
    read -r current 2>/dev/null <"${cpufreq}/scaling_cur_freq" || continue
    read -r limit 2>/dev/null <"${cpufreq}/cpuinfo_max_freq" || limit=0
    sum=$((sum + current))
    count=$((count + 1))
    ((limit > highest)) && highest="${limit}"
done
((count > 0)) && printf 'freq\t%s\t%s\n' "$((sum / count))" "${highest}"

# Processes may end while they are read; those are skipped.
find /proc -maxdepth 2 -path '/proc/[0-9]*' -name exe -printf '%h\t%l\n' 2>/dev/null |
    LC_ALL=C awk -F '\t' -v page_kb="$(($(getconf PAGESIZE) / 1024))" '
        BEGIN {
            while ((getline line < "/proc/meminfo") > 0) {
                split(line, f, /[ ]+/)
                if (f[1] == "SwapTotal:") total = f[2]
                if (f[1] == "SwapFree:") free = f[2]
            }
            printf "swap\t%d\t%d\n", total, free
            getline line < "/proc/stat"
            n = split(line, f, /[ ]+/)
            # guest time (fields 10 and 11) is already part of user time
            for (i = 2; i <= n && i <= 9; i++) ticks += f[i]
            printf "cpu\t%d\n", ticks
        }
        {
            file = $1 "/stat"
            ok = (getline line < file) > 0
            close(file)
            if (!ok) next
            file = $1 "/statm"
            ok = (getline mem < file) > 0
            close(file)
            if (!ok) next
            # "pid (name) state ppid ...": the name may contain spaces and ")"
            open = index(line, "(")
            end = match(line, /\)[^)]*$/)
            name = substr(line, open + 1, end - open - 1)
            gsub(/[\t\n]/, " ", name)
            split(substr(line, end + 2), f, " ")
            split(mem, m, " ")
            # kernel threads: kthreadd (2) and its children
            pid = substr($1, 7)
            if (pid == 2 || f[2] == 2) name = "Linux kernel"
            printf "proc\t%s\t%d\t%d\t%s\t%s\n", pid, f[12] + f[13],
                (m[2] - m[3]) * page_kb, name, $2
        }'
