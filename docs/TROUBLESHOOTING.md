# Troubleshooting

Run `bin/developer-bootstrap doctor` first. Then inspect
`~/.local/state/developer-bootstrap/bootstrap.log`, which contains commands and errors
but should not contain secrets.

- **Unsupported OS:** use Ubuntu 24.04/26.04 amd64 or stop before package changes.
- **APT failure:** run `sudo dpkg --configure -a` if doctor reports partial packages,
  repair the repository issue, then rerun with `--resume`.
- **Command missing after mise:** start a new shell or evaluate `mise activate zsh`.
- **Docker permission denied:** log out/in after consciously joining the docker group,
  or use `sudo`; remember that group membership is root-equivalent.
- **GNOME skipped:** rerun only that module in a logged-in GNOME session.
- **Configuration unchanged:** review the generated `*.developer-bootstrap.new` file.
- **Plugin refused:** verify its source under an XDG plugin directory, add its exact
  ID to `plugins.enabled`, and approve the first-use trust prompt. Non-interactive runs
  require trust to have been recorded previously.
- **Preferred source unavailable:** inspect `developer-bootstrap sources`, then change
  the APT/Flatpak/Snap preference or remove the corresponding disable flag.
- **NVIDIA:** inspect the doctor GPU/PRIME/Secure Boot output and use Ubuntu Additional
  Drivers. This project does not install or switch drivers.

Do not delete state while troubleshooting: it is the source for resume and uninstall.
