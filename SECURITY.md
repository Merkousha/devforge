# Security Policy

Report vulnerabilities privately through GitHub's private vulnerability reporting;
do not open a public issue containing exploit detail, credentials, or user data.
Supported releases receive fixes on the latest minor line.

Security-testing modules are restricted to systems owned by the operator, explicitly
authorized engagements, labs, CTFs, and defensive research. Installing this project
does not grant permission to test any third-party system. The project never runs a
scan automatically and ships no destructive scan defaults.

Docker group membership is root-equivalent. Non-root Wireshark capture grants access
to network traffic. Both require explicit confirmation. Never paste tokens, VPN
subscriptions, private keys, or browser data into an issue or generated report.
