# Agent notes

Follow the [Field Guide](https://emmberkat.github.io/field-guide/). In this repo:

- **Comments only for surprises:** a workaround, a constraint the code can't show,
  something that looks wrong but isn't. One or two lines. Measurements, incidents
  and why a value was chosen go in the commit message, not the file.
- **One commit per PR.** Subject plus a short body saying why. Keep the PR body to
  a few lines.
- **Public repo:** no private project names, personal details or secrets.
- **Before pushing:** `statix check .` and `deadnix --fail .`. Prove a refactor
  changes nothing with identical `system.build.toplevel.drvPath` for every host.
