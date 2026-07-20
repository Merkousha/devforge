# Supported Versions

| Ubuntu | Architecture | Support |
| --- | --- | --- |
| 26.04 LTS | amd64 | Primary, CI smoke target |
| 24.04 LTS | amd64 | Secondary, CI smoke target |
| Other releases | any | Rejected by preflight |

GNOME behavior is tested only where schemas exist in the active session. Docker's
official repository currently supports both targets. .NET 10 LTS comes from Ubuntu's
feed on both targets. Exact upstream asset and tool pins are reviewed during releases.
