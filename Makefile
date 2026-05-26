PREFIX ?= /usr
DESTDIR ?=
PLUGIN_ID = com.github.ra-yavuz.portunus-ovpn
PLASMOIDDIR = $(DESTDIR)$(PREFIX)/share/plasma/plasmoids/$(PLUGIN_ID)
DOCDIR = $(DESTDIR)$(PREFIX)/share/doc/portunus-ovpn
USER_PLASMOIDDIR = $(HOME)/.local/share/plasma/plasmoids/$(PLUGIN_ID)

.PHONY: all install uninstall dev dev-uninstall run lint deb clean

all:
	@echo "portunus-ovpn is a pure-QML Plasma 6 plasmoid; nothing to compile."
	@echo "Targets: install (system), dev (user, for testing), run, uninstall, deb, lint"

# System-wide install (used by packaging).
install:
	install -d $(PLASMOIDDIR) $(DOCDIR)
	cp -r plasmoid/* $(PLASMOIDDIR)/
	install -m 0644 README.md $(DOCDIR)/README.md
	install -m 0644 LICENSE   $(DOCDIR)/LICENSE

uninstall:
	rm -rf $(PLASMOIDDIR) $(DOCDIR)

# Per-user install via kpackagetool6 (for development/testing).
dev:
	@if kpackagetool6 -t Plasma/Applet -l 2>/dev/null | grep -qx $(PLUGIN_ID); then \
		kpackagetool6 -t Plasma/Applet -u plasmoid; \
	else \
		kpackagetool6 -t Plasma/Applet -i plasmoid; \
	fi

dev-uninstall:
	kpackagetool6 -t Plasma/Applet -r $(PLUGIN_ID) || true
	rm -rf $(USER_PLASMOIDDIR)

# Launch the widget standalone for development.
run: dev
	plasmawindowed $(PLUGIN_ID)

lint:
	@command -v shellcheck >/dev/null 2>&1 && shellcheck scripts/*.sh debian/postinst debian/postrm 2>/dev/null || true
	@command -v qmllint >/dev/null 2>&1 && qmllint plasmoid/contents/ui/*.qml || \
		echo "qmllint not found; skipping QML lint"

deb:
	bash scripts/build-deb.sh

clean:
	rm -rf dist
