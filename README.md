# ChamberlainMinstrel

A WoW retail addon (Interface 120007 / Midnight).

## Slash commands

- `/cm version` prints the addon version

## Development

Copy `.env.example` to `.env` and fill in your CurseForge token before releasing.

```
make lint          run luacheck
make format        format all Lua files with stylua
make check         format validation without writing (CI)
make package       build ChamberlainMinstrel-x.y.z.zip
make package-min   build minified zip (comments stripped)
make release       upload to CurseForge (requires CURSEFORGE_TOKEN in .env)
make clean         remove built zips
```

Set `CURSE_PROJECT` in the Makefile to your CurseForge project ID once you have one.
