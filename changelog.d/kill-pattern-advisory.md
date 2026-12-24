### Changed

- **Guard.** The `high` advisory for killing processes by image name or command-line pattern (`taskkill /IM`, `pkill`, `pkill -f`, `killall`, `Stop-Process -Name`, `Get-Process <name> | Stop-Process`) now names the rule `kill-by-pattern` and says to stop only the PID you started. Detection is unchanged; PID kills (`taskkill //PID <n>`, `kill <pid>`) stay silent.
