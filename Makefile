-include .env
export

ADDON          := HousingRoomAmbience
VERSION        := $(shell grep "^\#\# Version:" $(ADDON).toc | awk '{print $$3}')
TOC_VERSION    := $(shell grep "^\#\# Interface:" $(ADDON).toc | tr -d '\r' | cut -d: -f2 | tr ',' ' ')
TOC_DISPLAY    := $(strip $(shell echo $(TOC_VERSION) | awk '{for (i = 1; i <= NF; i++) printf "%d.%d.%d ", $$i / 10000, $$i / 100 % 100, $$i % 100}'))
CURSE_PROJECT  := 1716892
# Packaged files are derived from the .toc, never hand-listed, so the zip can
# never drift from what the game actually loads. Pull every .lua line the .toc
# references, drop CRLF, and turn backslash paths into forward slashes (\134 is
# octal for backslash).
SRC_LUA        := $(shell grep -vE '^[[:space:]]*\#' $(ADDON).toc | grep -iE '\.lua[[:space:]]*$$' | tr -d '\r' | tr '\134' '/')
# A ..\ line is the player's own song list next door, which isn't ours to ship.
SRC_LUA        := $(filter-out ../%,$(SRC_LUA))
# the .toc doesn't list image files. Art/ is the CurseForge logo and stays out
# of the zip.
SRC_FILES      := $(SRC_LUA) $(ADDON).toc Media/Logo.png $(wildcard Media/*.svg)
# The page that makes that list and its tutorial. File names with spaces don't
# work in a make list, so the folder is copied whole.
TOOLS_DIR      := MusicTools
DIST_FILES     := $(SRC_FILES)
# Data/ stays out of lint and format, make_lists.py writes it
SRC_DIRS       := $(ADDON).lua Core UI
RELEASE_TYPE   ?= alpha
CHANGELOG      ?= See project page for changes.

.PHONY: help lint format check package package-min release clean

help:
	@echo "make lint          run luacheck"
	@echo "make format        format all Lua files with stylua"
	@echo "make check         check formatting without writing (for CI)"
	@echo "make package       build $(ADDON)-$(VERSION).zip"
	@echo "make package-min   build $(ADDON)-$(VERSION)-min.zip (comments stripped)"
	@echo "make release       upload to CurseForge (requires CURSEFORGE_TOKEN env var)"
	@echo "make clean         remove built zips"

# luacheck and stylua are 64-bit exes in System32 and GnuWin32 make is 32-bit,
# so a bare command cannot see them. Going through $(SHELL) (64-bit Git sh)
# fixes that and is a no-op on Linux.
lint:
	@"$(SHELL)" -c "luacheck $(SRC_DIRS)"

format:
	@"$(SHELL)" -c "stylua $(SRC_DIRS)"

check:
	@"$(SHELL)" -c "stylua --check $(SRC_DIRS)"

# zip on Linux (CI), Compress-Archive on Windows
package: clean
	@echo "Packaging $(ADDON) v$(VERSION)..."
	@mkdir -p dist/$(ADDON)
	@cp --parents $(SRC_FILES) dist/$(ADDON)/
	@cp -r $(TOOLS_DIR) dist/$(ADDON)/
	@if command -v zip >/dev/null 2>&1; then \
	  (cd dist && zip -qr "../$(ADDON)-$(VERSION).zip" "$(ADDON)"); \
	else \
	  pwsh -NoProfile -Command "Compress-Archive -Path 'dist/$(ADDON)' -DestinationPath '$(ADDON)-$(VERSION).zip'"; \
	fi
	@rm -rf dist
	@echo "Built $(ADDON)-$(VERSION).zip"

package-min: clean
	@echo "Packaging $(ADDON) v$(VERSION) (minified)..."
	@mkdir -p dist/$(ADDON)
	@python minify.py dist/$(ADDON) $(DIST_FILES)
	@cp -r $(TOOLS_DIR) dist/$(ADDON)/
	@pwsh -NoProfile -Command "Compress-Archive -Path 'dist/$(ADDON)' -DestinationPath '$(ADDON)-$(VERSION)-min.zip'"
	@rm -rf dist
	@echo "Built $(ADDON)-$(VERSION)-min.zip"

release: package
	@test -n "$(CURSEFORGE_TOKEN)" || { echo "Error: CURSEFORGE_TOKEN not set"; exit 1; }
	@test "$(CURSE_PROJECT)" != "0" || { echo "Error: set CURSE_PROJECT in Makefile first"; exit 1; }
	@echo "Uploading $(ADDON)-$(VERSION).zip (WoW $(TOC_DISPLAY)) to CurseForge..."
	@GAME_VER_ID=$$(curl -sf \
	  -H "X-Api-Token: $(CURSEFORGE_TOKEN)" \
	  "https://wow.curseforge.com/api/game/versions" | \
	  python -c "import json,sys; d=json.load(sys.stdin); ids=[next((x['id'] for x in d if x['name']==n),0) for n in '$(TOC_DISPLAY)'.split()]; print(','.join(map(str,ids)) if all(ids) else '')"); \
	test -n "$$GAME_VER_ID" || { echo "Error: WoW $(TOC_DISPLAY) not found in CurseForge API"; exit 1; }; \
	python -c "import json; open('.release_meta.json','w').write(json.dumps({'gameVersions':[$$GAME_VER_ID],'releaseType':'$(RELEASE_TYPE)','changelog':open('CHANGELOG.md').read(),'changelogType':'markdown'}))" && \
	curl -sf \
	  -H "X-Api-Token: $(CURSEFORGE_TOKEN)" \
	  -F "metadata=<.release_meta.json;type=application/json" \
	  -F "file=@$(ADDON)-$(VERSION).zip" \
	  "https://wow.curseforge.com/api/projects/$(CURSE_PROJECT)/upload-file" && \
	rm -f .release_meta.json && \
	echo "Released $(ADDON)-$(VERSION).zip as '$(RELEASE_TYPE)'."

debug-release: package
	@test -n "$(CURSEFORGE_TOKEN)" || { echo "Error: CURSEFORGE_TOKEN not set"; exit 1; }
	@echo "Fetching game version ID for WoW $(TOC_DISPLAY)..."
	@GAME_VER_ID=$$(curl -sf \
	  -H "X-Api-Token: $(CURSEFORGE_TOKEN)" \
	  "https://wow.curseforge.com/api/game/versions" | \
	  python -c "import json,sys; d=json.load(sys.stdin); ids=[next((x['id'] for x in d if x['name']==n),0) for n in '$(TOC_DISPLAY)'.split()]; print(','.join(map(str,ids)) if all(ids) else '')"); \
	test -n "$$GAME_VER_ID" || { echo "Error: WoW $(TOC_DISPLAY) not found"; exit 1; }; \
	echo "Game version ID: $$GAME_VER_ID"; \
	python -c "import json; open('.release_meta.json','w').write(json.dumps({'gameVersions':[$$GAME_VER_ID],'releaseType':'$(RELEASE_TYPE)','changelog':open('CHANGELOG.md').read(),'changelogType':'markdown'}))" && \
	echo "Metadata:" && cat .release_meta.json && echo "" && \
	curl -v \
	  -H "X-Api-Token: $(CURSEFORGE_TOKEN)" \
	  -F "metadata=<.release_meta.json;type=application/json" \
	  -F "file=@$(ADDON)-$(VERSION).zip" \
	  "https://wow.curseforge.com/api/projects/$(CURSE_PROJECT)/upload-file"; \
	rm -f .release_meta.json

clean:
	@rm -f $(ADDON)-*.zip
	@rm -rf dist
